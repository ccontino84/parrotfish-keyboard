// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "protocol.h"

#include <poll.h>
#include <time.h>
#include <unistd.h>

#include <algorithm>
#include <cerrno>
#include <chrono>
#include <mutex>

namespace helper {

std::string escape(std::string_view text)
{
    std::string out;
    out.reserve(text.size());
    for (const char c : text) {
        if (c == '\\')
            out += "\\\\";
        else if (c == '\t')
            out += "\\t";
        else if (c == '\n')
            out += "\\n";
        else
            out += c;
    }
    return out;
}

std::string unescape(std::string_view text)
{
    std::string out;
    out.reserve(text.size());
    for (size_t i = 0; i < text.size(); ++i) {
        if (text[i] != '\\' || i + 1 == text.size()) {
            out += text[i];
            continue;
        }
        const char next = text[++i];
        out += next == 't' ? '\t' : next == 'n' ? '\n' : next;
    }
    return out;
}

Fields split(std::string_view line)
{
    Fields fields;
    size_t start = 0;
    while (true) {
        const size_t tab = line.find('\t', start);
        fields.push_back(unescape(line.substr(start, tab == std::string_view::npos ? tab : tab - start)));
        if (tab == std::string_view::npos)
            return fields;
        start = tab + 1;
    }
}

std::string join(const Fields &fields)
{
    std::string line;
    for (size_t i = 0; i < fields.size(); ++i) {
        if (i)
            line += '\t';
        line += escape(fields[i]);
    }
    return line;
}

LineReader::Result LineReader::read(std::string &line, int timeoutMs)
{
    using Clock = std::chrono::steady_clock;
    const auto deadline = Clock::now() + std::chrono::milliseconds(timeoutMs);
    while (true) {
        const size_t newline = m_buffer.find('\n');
        if (newline != std::string::npos) {
            line = m_buffer.substr(0, newline);
            m_buffer.erase(0, newline + 1);
            return Line;
        }
        int wait = -1;
        if (timeoutMs >= 0) {
            const auto left = std::chrono::duration_cast<std::chrono::milliseconds>(deadline - Clock::now()).count();
            if (left <= 0)
                return Timeout;
            wait = static_cast<int>(left);
        }
        pollfd p = {m_fd, POLLIN, 0};
        const int ready = poll(&p, 1, wait);
        if (ready < 0 && errno == EINTR)
            continue;
        if (ready < 0)
            return Closed;
        if (ready == 0)
            return Timeout;
        char chunk[4096];
        const ssize_t n = ::read(m_fd, chunk, sizeof(chunk));
        if (n < 0 && errno == EINTR)
            continue;
        if (n <= 0)
            return Closed;
        m_buffer.append(chunk, static_cast<size_t>(n));
    }
}

bool writeLine(int fd, const Fields &fields)
{
    // Helpers may write from several threads: whole lines, one at a time.
    static std::mutex mutex;
    std::lock_guard<std::mutex> lock(mutex);
    const std::string line = join(fields) + '\n';
    size_t done = 0;
    while (done < line.size()) {
        const ssize_t n = ::write(fd, line.data() + done, line.size() - done);
        if (n < 0 && errno == EINTR)
            continue;
        if (n <= 0)
            return false;
        done += static_cast<size_t>(n);
    }
    return true;
}

void Replier::send(const Fields &fields) const
{
    Fields line = {m_session, m_seq};
    line.insert(line.end(), fields.begin(), fields.end());
    writeLine(m_fd, line);
}

void announce(const Fields &fields)
{
    Replier(STDOUT_FILENO, "0", "0").send(fields);
}

namespace {

// Seconds that also count while the phone sleeps: poll's own timeouts don't.
double sinceBoot()
{
    timespec t;
    clock_gettime(CLOCK_BOOTTIME, &t);
    return double(t.tv_sec) + double(t.tv_nsec) / 1e9;
}

} // namespace

int serve(const Handler &handler, int idleSeconds, const std::function<bool()> &mayIdle)
{
    LineReader in(STDIN_FILENO);
    announce({"ready"});
    std::string line;
    double lastRequest = sinceBoot();
    while (true) {
        // A few seconds at a time, so that it quits soon after the phone wakes.
        const double left = idleSeconds - (sinceBoot() - lastRequest);
        // Past it but not idle yet (mayIdle): asks again every second.
        const int wait = idleSeconds <= 0 ? -1 : int((left > 0 ? std::min(left, 5.0) : 1.0) * 1000);
        switch (in.read(line, wait)) {
        case LineReader::Timeout:
            if (sinceBoot() - lastRequest < idleSeconds || (mayIdle && !mayIdle()))
                continue;
            announce({"bye", "idle"});
            return 0;
        case LineReader::Closed:
            return 0;
        case LineReader::Line:
            break;
        }
        lastRequest = sinceBoot();
        Fields fields = split(line);
        if (fields.size() < 3)
            continue;
        const Replier reply(STDOUT_FILENO, fields[0], fields[1]);
        fields.erase(fields.begin(), fields.begin() + 2);
        if (fields[0] == "quit") {
            announce({"bye", "quit"});
            return 0;
        }
        const bool goOn = handler(fields, reply);
        reply.send({"."});
        if (!goOn)
            return 0;
    }
}

} // namespace helper
