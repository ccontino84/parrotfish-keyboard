// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// parrotfish-voice MODEL_DIR [IDLE_SECONDS]: offline speech recognition for
// the keyboard, started by the plugin (VoiceInput), on the helpers' line
// protocol (helper-common/protocol.h).
//   requests: start | continue | stop | cancel   (answered at once; start
//     is refused with "error busy" while one records)
//   a recording's events, as replies to its start or continue, after it:
//     listening | level <0-1> | fixed <phrase> <text> | open <phrase> <text>
//     | final <text> | idle | error <what>
//   its own messages: model loading | model ready | model failed
// It records while listening and cuts the audio into phrases at pauses. At
// each pause it decodes the newest phrase together with the one before
// (Phrases): that one's text won't change any more (fixed), the newest one's
// may (open, replacing the previous open text). Phrases are numbered from 0
// in each recording. On stop, final is all of it, then idle. continue
// starts like start, but decodes the first phrase after the end of the
// previous recording's speech, so that a short phrase keeps its language.
// It quits after a minute unused (IDLE_SECONDS), so that the model doesn't stay in
// memory, and can't use the network (helper-common/sandbox.cpp).

#include "common.h"
#include "protocol.h"
#include "recognizer.h"
#include "recorder.h"
#include "sandbox.h"
#include "worker.h"

#include <sched.h>

#include <atomic>
#include <cstdlib>
#include <fstream>
#include <thread>

#ifndef PARROTFISH_VOICE_DATA
#define PARROTFISH_VOICE_DATA "/usr/share/parrotfish-keyboard-voice"
#endif

using namespace voice;

namespace {


// The CPUs with the highest maximum frequency: the big cores.
std::vector<int> bigCores()
{
    std::vector<std::pair<int, long>> cpus;
    for (int i = 0; i < 64; ++i) {
        std::ifstream f("/sys/devices/system/cpu/cpu" + std::to_string(i) + "/cpufreq/cpuinfo_max_freq");
        long freq = 0;
        if (f >> freq)
            cpus.push_back({i, freq});
    }
    long top = 0;
    for (auto &c : cpus)
        top = std::max(top, c.second);
    std::vector<int> big;
    for (auto &c : cpus)
        if (c.second == top)
            big.push_back(c.first);
    return big;
}

} // namespace

int main(int argc, char **argv)
{
    if (argc < 2) {
        std::fprintf(stderr, "usage: %s MODEL_DIR [IDLE_SECONDS]\n", argv[0]);
        return 2;
    }
    const int idleSeconds = argc > 2 && std::atoi(argv[2]) > 0 ? std::atoi(argv[2]) : 60;
    // First, before any thread: the helper never needs the network.
    std::string sandboxError;
    if (!helper::denyNetwork(sandboxError))
        log("network not blocked: " + sandboxError);
    const std::string modelDir = argv[1];
    const std::string vadModel = std::string(PARROTFISH_VOICE_DATA) + "/silero_vad.onnx";

    // Only the big cores: the little ones slow the decoding down.
    std::vector<int> big = bigCores();
    int threads = big.empty() ? 2 : static_cast<int>(big.size());
    if (const char *t = std::getenv("PARROTFISH_VOICE_THREADS"))
        threads = std::max(1, std::atoi(t));
    threads = std::min(threads, 4);
    if (!big.empty()) {
        cpu_set_t set;
        CPU_ZERO(&set);
        for (int c : big)
            CPU_SET(c, &set);
        sched_setaffinity(0, sizeof(set), &set);
    }

    Recognizer recognizer;
    Worker worker(recognizer);
    Recorder recorder(worker, vadModel);

    std::atomic<bool> modelFailed{false};   // a recording's decoding never ends then
    helper::announce({"model", "loading"});
    std::thread loader([&] {
        const double t0 = now();
        if (recognizer.load(modelDir, threads)) {
            log("model loaded in " + std::to_string(now() - t0) + " s, " + std::to_string(threads) + " threads");
            worker.setReady();
            helper::announce({"model", "ready"});
        } else {
            modelFailed = true;
            helper::announce({"model", "failed"});
        }
    });
    loader.detach();

    const int code = helper::serve([&](const helper::Fields &request, const helper::Replier &reply) {
        const std::string &command = request[0];
        if (command == "start" || command == "continue") {
            if (!recorder.start(command == "continue", reply))
                reply.send({"error", "busy"});
        } else if (command == "stop") {
            recorder.stop();
        } else if (command == "cancel") {
            recorder.cancel();
        } else {
            reply.send({"error", "unknown request " + command});
        }
        return true;
    }, idleSeconds, [&] { return modelFailed || recorder.idle(); });
    // Not through the destructors: the model may still be loading on its thread.
    std::_Exit(code);
}
