// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// parrotfish-cjk DATA_DIR USER_DIR [IDLE_SECONDS [GLYPHS]]: Chinese pinyin for
// the keyboard, in a process of its own (helper-common/protocol.h). It can't
// use the network, quits after some idle minutes with no pinyin pending, and
// exits with 2 when its data can't be loaded. GLYPHS: the characters the
// fonts can draw (PinyinSession::loadDrawable).
//
// Requests and their replies (every request gets at least one):
//   config fuzzy=0|1 correction=0|1 learning=0|1 page=N   ok
//   key LETTERS | backspace          state
//   select INDEX | first | raw       [commit TEXT] state
//   page N                           candidates N COUNT WHOLE TEXT...
//   predict                          predictions TEXT...
//   reset                            state
//   reload-learning                  ok   (the learning files as they are now)
//   forget-context                   ok   (no previous words: the text changed)
// state is "state PREEDIT CURSOR COUNT WHOLE TEXT..." with the first page
// of candidates; CURSOR counts UTF-16 units. WHOLE has a 1 or 0 for each
// TEXT: 1 if it takes all the pinyin left.

#include "pinyinsession.h"
#include "protocol.h"
#include "sandbox.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <exception>
#include <memory>
#include <string>

namespace {

const int DefaultIdleSeconds = 300;
size_t pageSize = 20;

void addCandidates(helper::Fields &out, const std::vector<PinyinSession::Candidate> &candidates)
{
    std::string whole;
    for (const auto &c : candidates)
        whole += c.whole ? '1' : '0';
    out.push_back(whole);
    for (const auto &c : candidates)
        out.push_back(c.text);
}

void sendState(const PinyinSession &session, const helper::Replier &reply)
{
    int cursor = 0;
    helper::Fields out = {"state", session.preedit(&cursor), std::to_string(cursor),
                          std::to_string(session.candidateCount())};
    addCandidates(out, session.candidates(0, pageSize));
    reply.send(out);
}

void sendCommit(const std::string &text, const PinyinSession &session, const helper::Replier &reply)
{
    if (!text.empty())
        reply.send({"commit", text});
    sendState(session, reply);
}

bool flag(const std::string &setting, const char *name, bool current)
{
    const std::string prefix = std::string(name) + '=';
    if (setting.compare(0, prefix.size(), prefix) != 0)
        return current;
    return setting.substr(prefix.size()) != "0";
}

} // namespace

int main(int argc, char **argv)
{
    if (argc < 3) {
        std::fprintf(stderr, "usage: parrotfish-cjk DATA_DIR USER_DIR [IDLE_SECONDS [GLYPHS]]\n");
        return 2;
    }
    std::string error;
    if (!helper::denyNetwork(error))
        std::fprintf(stderr, "network not blocked: %s\n", error.c_str());
    const int idle = argc > 3 ? std::atoi(argv[3]) : DefaultIdleSeconds;

    std::unique_ptr<PinyinSession> session;
    try {
        session = std::make_unique<PinyinSession>(argv[1], argv[2]);
    } catch (const std::exception &e) {
        std::fprintf(stderr, "can't load the data: %s\n", e.what());
        return 2;
    }
    if (argc > 4)
        session->loadDrawable(argv[4]);
    bool fuzzy = true, correction = true, learning = true;

    return helper::serve([&](const helper::Fields &request, const helper::Replier &reply) {
        const std::string &command = request[0];
        const std::string arg = request.size() > 1 ? request[1] : std::string();
        try {
            if (command == "key") {
                session->type(arg);
                sendState(*session, reply);
            } else if (command == "backspace") {
                session->backspace();
                sendState(*session, reply);
            } else if (command == "select") {
                sendCommit(session->select(std::strtoul(arg.c_str(), nullptr, 10)), *session, reply);
            } else if (command == "first") {
                sendCommit(session->selectFirst(), *session, reply);
            } else if (command == "raw") {
                sendCommit(session->raw(), *session, reply);
            } else if (command == "page") {
                const size_t n = std::strtoul(arg.c_str(), nullptr, 10);
                helper::Fields out = {"candidates", arg, std::to_string(session->candidateCount())};
                addCandidates(out, session->candidates(n * pageSize, pageSize));
                reply.send(out);
            } else if (command == "predict") {
                helper::Fields out = {"predictions"};
                for (const std::string &w : session->predict(pageSize))
                    out.push_back(w);
                reply.send(out);
            } else if (command == "reset") {
                session->reset();
                sendState(*session, reply);
            } else if (command == "config") {
                for (size_t i = 1; i < request.size(); ++i) {
                    fuzzy = flag(request[i], "fuzzy", fuzzy);
                    correction = flag(request[i], "correction", correction);
                    learning = flag(request[i], "learning", learning);
                    if (request[i].compare(0, 5, "page=") == 0)
                        pageSize = std::max<size_t>(1, std::strtoul(request[i].c_str() + 5, nullptr, 10));
                }
                session->configure(fuzzy, correction, learning);
                reply.send({"ok"});
            } else if (command == "forget-context") {
                session->forgetContext();
                reply.send({"ok"});
            } else if (command == "reload-learning") {
                session->reloadLearning();
                reply.send({"ok"});
            } else {
                reply.send({"error", "unknown request " + command});
            }
        } catch (const std::exception &e) {
            reply.send({"error", e.what()});
        }
        return true;
    }, idle, [&session] { return session->empty(); });
}
