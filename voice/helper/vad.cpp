// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "vad.h"

#include <sherpa-onnx/c-api/c-api.h>

#include <cmath>
#include <cstring>

namespace voice {

struct Vad::Backend {
    const SherpaOnnxVoiceActivityDetector *vad = nullptr;
    float peak = 0.0f;
    std::vector<float> scaled = std::vector<float>(Window);

    std::vector<Segment> take();
};

Vad::Vad()
    : m(std::make_unique<Backend>())
{
}

Vad::~Vad()
{
    if (m->vad)
        SherpaOnnxDestroyVoiceActivityDetector(m->vad);
}

bool Vad::open(const std::string &model)
{
    SherpaOnnxVadModelConfig config;
    std::memset(&config, 0, sizeof(config));
    config.silero_vad.model = model.c_str();
    config.silero_vad.threshold = 0.5f;
    config.silero_vad.min_silence_duration = 0.5f;
    config.silero_vad.min_speech_duration = 0.25f;
    config.silero_vad.window_size = Window;
    config.silero_vad.max_speech_duration = 30.0f;
    config.sample_rate = Rate;
    config.num_threads = 1;
    config.provider = "cpu";
    m->vad = SherpaOnnxCreateVoiceActivityDetector(&config, 60.0f);
    return m->vad != nullptr;
}

std::vector<Segment> Vad::feed(const float *chunk)
{
    float peak = 0.0f;
    for (int i = 0; i < Window; ++i)
        peak = std::max(peak, std::fabs(chunk[i]));
    m->peak = std::max(peak, m->peak * 0.995f);
    const float gain = std::min(20.0f, std::max(1.0f, 0.25f / std::max(m->peak, 1e-4f)));
    for (int i = 0; i < Window; ++i)
        m->scaled[i] = std::max(-1.0f, std::min(1.0f, chunk[i] * gain));
    SherpaOnnxVoiceActivityDetectorAcceptWaveform(m->vad, m->scaled.data(), Window);
    return m->take();
}

std::vector<Segment> Vad::finish()
{
    const std::vector<float> silence(Window, 0.0f);
    for (int i = 0; i < Rate * 6 / 10 / Window; ++i)
        SherpaOnnxVoiceActivityDetectorAcceptWaveform(m->vad, silence.data(), Window);
    SherpaOnnxVoiceActivityDetectorFlush(m->vad);
    return m->take();
}

std::vector<Segment> Vad::Backend::take()
{
    std::vector<Segment> out;
    while (!SherpaOnnxVoiceActivityDetectorEmpty(vad)) {
        const SherpaOnnxSpeechSegment *s = SherpaOnnxVoiceActivityDetectorFront(vad);
        const Segment segment{s->start, s->start + s->n};
        SherpaOnnxDestroySpeechSegment(s);
        SherpaOnnxVoiceActivityDetectorPop(vad);
        if (segment.end - segment.start >= Rate / 10)
            out.push_back(segment);
    }
    return out;
}

} // namespace voice
