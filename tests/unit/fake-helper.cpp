// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// A helper for helperprocess-test: echo ARGS, sleep MS (then "slept"),
// notice ARGS (a message of its own), crash, cannot-run (exit 2), exit
// (exit 1 without "bye"); slow-exit: 300 ms between "bye" and the exit.
//   fake-helper IDLE_SECONDS [cannot-run|slow-exit]

#include "protocol.h"

#include <sys/prctl.h>
#include <unistd.h>

#include <cstdlib>
#include <string>

int main(int argc, char **argv)
{
    prctl(PR_SET_DUMPABLE, 0);   // "crash" is on purpose: no core dump, no desktop crash report
    if (argc > 2 && std::string(argv[2]) == "cannot-run")
        return 2;
    const int idle = argc > 1 ? std::atoi(argv[1]) : 0;
    const bool slowExit = argc > 2 && std::string(argv[2]) == "slow-exit";
    const int code = helper::serve([](const helper::Fields &request, const helper::Replier &reply) {
        const std::string &command = request[0];
        if (command == "echo") {
            helper::Fields out = {"echo"};
            out.insert(out.end(), request.begin() + 1, request.end());
            reply.send(out);
        } else if (command == "sleep") {
            usleep(std::atoi(request.at(1).c_str()) * 1000);
            reply.send({"slept"});
        } else if (command == "notice") {
            helper::Fields out = {"note"};
            out.insert(out.end(), request.begin() + 1, request.end());
            helper::announce(out);
        } else if (command == "crash") {
            std::abort();
        } else if (command == "exit") {
            std::exit(1);
        }
        return true;
    }, idle);
    if (slowExit)
        usleep(300 * 1000);
    return code;
}
