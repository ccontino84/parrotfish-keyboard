// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include "protocol.h"
#include "worker.h"

#include <atomic>
#include <string>
#include <thread>
#include <vector>

namespace voice {

// One recording at a time, on its own thread: the microphone and the
// phrases at pauses, decoded by the Worker in order (also after the next
// recording has started). Its events go out as replies to the request that
// started it: listening, level, fixed, open, final, idle, error.
class Recorder
{
public:
    Recorder(Worker &worker, std::string vadModel);
    ~Recorder();

    // `continuing`: decode the first phrase after the end of the previous
    // recording's speech, so that a short phrase keeps its language. False
    // while one records that wasn't stopped or cancelled.
    bool start(bool continuing, const helper::Replier &reply);
    void stop();
    // Also drops what is left to decode, the final text included.
    void cancel();
    // Not recording, nothing to decode.
    bool idle() const;

private:
    void run(bool continuing, const helper::Replier &reply, int id);

    Worker &m_worker;
    const std::string m_vadModel;
    std::thread m_thread;
    enum Command { None, Stop, Cancel };
    std::atomic<int> m_command{None};
    std::atomic<bool> m_recording{false};
    int m_session = 0;
    std::vector<float> m_lastSpeech;   // the end of the previous recording's speech
};

} // namespace voice
