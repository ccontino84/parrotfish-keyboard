// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "recorder.h"

#include "audio.h"
#include "livetext.h"
#include "phrases.h"
#include "vad.h"

#include <cmath>
#include <cstdio>
#include <memory>

namespace voice {

namespace {

constexpr int MaxSeconds = 120;   // a recording stops by itself after this

} // namespace

Recorder::Recorder(Worker &worker, std::string vadModel)
    : m_worker(worker), m_vadModel(std::move(vadModel))
{
}

Recorder::~Recorder()
{
    cancel();
    if (m_thread.joinable())
        m_thread.join();
}

bool Recorder::start(bool continuing, const helper::Replier &reply)
{
    if (m_recording && m_command == None)
        return false;
    if (m_thread.joinable())
        m_thread.join();   // a stopped or cancelled one ends within a chunk
    m_command = None;
    m_recording = true;
    const int id = ++m_session;
    m_thread = std::thread([this, continuing, reply, id] { run(continuing, reply, id); });
    return true;
}

void Recorder::stop()
{
    int none = None;
    m_command.compare_exchange_strong(none, Stop);
}

void Recorder::cancel()
{
    m_command = Cancel;
    m_worker.drop(m_session);
}

bool Recorder::idle() const
{
    return !m_recording && m_worker.idle();
}

void Recorder::run(bool continuing, const helper::Replier &reply, int id)
{
    const auto previous = continuing && !m_lastSpeech.empty()
                              ? std::make_shared<std::vector<float>>(m_lastSpeech) : nullptr;
    struct Ended {
        std::atomic<bool> &recording;
        ~Ended() { recording = false; }
    } ended{m_recording};
    auto audio = std::make_unique<Audio>();
    Vad vad;
    std::string error;
    if (!audio->open(error)) {
        reply.send({"error", "microphone " + error});
        reply.send({"idle"});
        return;
    }
    if (!vad.open(m_vadModel)) {
        reply.send({"error", "vad"});
        reply.send({"idle"});
        return;
    }
    reply.send({"listening"});

    std::vector<float> recording;
    recording.reserve(Rate * 30);
    auto live = std::make_shared<LiveText>();
    Phrases phrases(previous != nullptr);
    Worker &worker = m_worker;

    auto window = [&](int64_t from, int64_t to) {
        from = std::max<int64_t>(0, from);
        to = std::min<int64_t>(recording.size(), to);
        return std::vector<float>(recording.begin() + from, recording.begin() + std::max(from, to));
    };
    auto decode = [&](const Segment &segment) {
        const Plan plan = phrases.add(segment);
        auto samples = window(plan.from, plan.to);
        float left = 0;
        if (plan.kind == Plan::AfterPrevious) {
            left = float(previous->size()) / Rate;
            samples.insert(samples.begin(), previous->begin(), previous->end());
        }
        worker.add(id, [samples, plan, left, live, id, reply, &worker](Recognizer &r) {
            const double t0 = now();
            const std::string fixed = live->decode(r, plan, samples, left);
            Recognizer::logTime(t0, samples.size());
            if (!worker.dropped(id)) {
                if (plan.kind != Plan::AfterPrevious)
                    reply.send({"fixed", std::to_string(plan.phrase - 1), fixed});
                reply.send({"open", std::to_string(plan.phrase), live->open});
            }
        });
    };

    std::vector<float> chunk(Window);
    while (m_command == None) {
        if (!audio->read(chunk, error)) {
            reply.send({"error", "microphone " + error});
            break;
        }
        recording.insert(recording.end(), chunk.begin(), chunk.end());
        for (const Segment &segment : vad.feed(chunk.data()))
            decode(segment);
        float sum = 0.0f;
        for (float v : chunk)
            sum += v * v;
        const float rms = std::sqrt(sum / Window);
        const float level = std::max(0.0f, std::min(1.0f, (20.0f * std::log10(rms + 1e-6f) + 60.0f) / 50.0f));
        char buf[16];
        std::snprintf(buf, sizeof(buf), "%.2f", level);
        reply.send({"level", buf});
        if (recording.size() >= static_cast<size_t>(MaxSeconds * Rate))
            break;
    }
    audio.reset();

    if (m_command == Cancel) {
        worker.drop(id);
        reply.send({"idle"});
        return;
    }
    for (const Segment &segment : vad.finish())
        decode(segment);
    if (!phrases.empty())
        m_lastSpeech = window(phrases.end() - ContextSeconds * Rate, phrases.end());
    worker.add(id, [live, id, reply, &worker](Recognizer &) {
        if (!worker.dropped(id))
            reply.send({"final", live->all()});
        reply.send({"idle"});
    });
}

} // namespace voice
