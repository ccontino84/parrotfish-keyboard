// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The line protocol between the keyboard and its helper processes: one
// message per line, fields separated by tabs, each field escaped (\\, \t,
// \n). A request is "SESSION SEQ COMMAND ARGS...", its replies "SESSION SEQ
// TYPE FIELDS...", so the keyboard can drop the replies of an old session;
// the helper's own messages have session and sequence 0 ("ready", "bye").
// The replies to a request end with a "." line, so that the keyboard can
// wait for all of them; a helper may still send replies under that request's
// sequence later (the voice helper's recording events), not waited for.
#pragma once

#include <functional>
#include <string>
#include <string_view>
#include <utility>
#include <vector>

namespace helper {

using Fields = std::vector<std::string>;

std::string escape(std::string_view text);
std::string unescape(std::string_view text);
// Unescaped fields of a line (without its newline), and back.
Fields split(std::string_view line);
std::string join(const Fields &fields);

// Lines from a file descriptor, waiting at most a given time for one.
class LineReader
{
public:
    explicit LineReader(int fd) : m_fd(fd) {}
    enum Result { Line, Timeout, Closed };
    // timeoutMs < 0: wait as long as needed.
    Result read(std::string &line, int timeoutMs);

private:
    int m_fd;
    std::string m_buffer;
};

// Writes one line (the whole of it, or nothing more once the reader is
// gone); false if it couldn't. Safe from several threads.
bool writeLine(int fd, const Fields &fields);

// The replies to one request: each line gets the request's session and
// sequence numbers in front.
class Replier
{
public:
    Replier(int fd, std::string session, std::string seq)
        : m_fd(fd), m_session(std::move(session)), m_seq(std::move(seq)) {}
    void send(const Fields &fields) const;

private:
    int m_fd;
    std::string m_session;
    std::string m_seq;
};

// A helper's main loop on stdin/stdout: "ready" first, then each request
// is passed to the handler (fields after session and sequence; empty
// requests and "quit" are taken care of). Ends on "quit", when stdin
// closes (the keyboard is gone), or after idleSeconds without a request
// (sleep included), saying "bye" first, once mayIdle says yes; returns the
// exit code. The handler returns false to end the loop.
using Handler = std::function<bool(const Fields &request, const Replier &reply)>;
int serve(const Handler &handler, int idleSeconds, const std::function<bool()> &mayIdle = {});

// A message of the helper's own (session and sequence 0).
void announce(const Fields &fields);

} // namespace helper
