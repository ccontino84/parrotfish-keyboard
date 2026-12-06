// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The voice helper's stand-in, for the emulator and the PC tests (no
// sherpa-onnx, no microphone): Audio makes "phrases", tones of 1.2 s with
// pauses of 0.8 s, each a step higher; Vad finds them by their level; the
// recognizer hears each tone's pitch as one word. The same audio always
// gives the same words, as overlapping decodes need.

#include "audio.h"
#include "recognizer.h"
#include "vad.h"

#include <chrono>
#include <cmath>
#include <thread>

namespace voice {

namespace {

constexpr float Pi = 3.14159265f;
constexpr int Pitches = 8;
const char *const Words[Pitches] = {"alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "golf", "hotel"};
constexpr float Loud = 0.02f;   // rms of a chunk with a tone in it

float pitch(int step)
{
    return 200.0f + 60.0f * float(step % Pitches);
}

float rms(const float *samples, int n)
{
    float sum = 0.0f;
    for (int i = 0; i < n; ++i)
        sum += samples[i] * samples[i];
    return n > 0 ? std::sqrt(sum / float(n)) : 0.0f;
}

} // namespace

struct Audio::Backend {
    int64_t position = 0;
    double next = 0;
};

Audio::Audio()
    : m(std::make_unique<Backend>())
{
}

Audio::~Audio() = default;

bool Audio::open(std::string &)
{
    m->next = now();
    return true;
}

bool Audio::read(std::vector<float> &chunk, std::string &)
{
    m->next += double(chunk.size()) / Rate;
    const double wait = m->next - now();
    if (wait > 0)
        std::this_thread::sleep_for(std::chrono::duration<double>(wait));
    const int64_t cycle = 2 * Rate;   // 1.2 s of tone, 0.8 s of pause
    for (float &s : chunk) {
        const int64_t at = m->position++;
        const int64_t inCycle = at % cycle;
        s = inCycle < Rate * 6 / 5 ? 0.3f * std::sin(2 * Pi * pitch(int(at / cycle)) * float(inCycle) / Rate) : 0.0f;
    }
    return true;
}

struct Vad::Backend {
    int64_t position = 0;     // samples fed
    int64_t start = -1;       // of the phrase being heard
    int64_t lastLoud = 0;     // the end of its last loud chunk
};

Vad::Vad()
    : m(std::make_unique<Backend>())
{
}

Vad::~Vad() = default;

bool Vad::open(const std::string &)
{
    return true;
}

std::vector<Segment> Vad::feed(const float *chunk)
{
    std::vector<Segment> out;
    const bool loud = rms(chunk, Window) > Loud;
    m->position += Window;
    if (loud) {
        if (m->start < 0)
            m->start = m->position - Window;
        m->lastLoud = m->position;
    } else if (m->start >= 0 && m->position - m->lastLoud >= Rate / 2) {
        out.push_back({m->start, m->lastLoud});
        m->start = -1;
    }
    return out;
}

std::vector<Segment> Vad::finish()
{
    std::vector<Segment> out;
    if (m->start >= 0)
        out.push_back({m->start, m->lastLoud});
    m->start = -1;
    return out;
}

Recognizer::~Recognizer() = default;

bool Recognizer::load(const std::string &, int)
{
    std::this_thread::sleep_for(std::chrono::milliseconds(300));
    return true;
}

// A word at the start of each tone, named by its pitch (zero crossings).
std::vector<Recognizer::Token> Recognizer::tokens(const float *samples, int n)
{
    std::vector<Token> out;
    int start = -1;
    int crossings = 0;
    auto end = [&](int at) {
        if (start >= 0 && at - start >= Rate / 10) {
            const float hz = float(crossings) / 2.0f / (float(at - start) / Rate);
            const int step = std::max(0, std::min(Pitches - 1, int(std::lround((hz - 200.0f) / 60.0f))));
            out.push_back({std::string("\xe2\x96\x81") + Words[step], float(start) / Rate});
        }
        start = -1;
        crossings = 0;
    };
    for (int at = 0; at + Window <= n; at += Window) {
        const bool loud = rms(samples + at, Window) > Loud;
        if (loud && start < 0)
            start = at;
        if (!loud)
            end(at);
        for (int i = std::max(at, 1); loud && i < at + Window; ++i)
            crossings += (samples[i - 1] < 0) != (samples[i] < 0);
    }
    end(n - n % Window);
    return out;
}

} // namespace voice
