// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include <memory>
#include <string>
#include <vector>

namespace voice {

// The microphone through PulseAudio (16 kHz mono float), or with
// PARROTFISH_VOICE_WAV (tests) a 16 kHz mono s16 WAV file read in real
// time, then silence. The stand-in (standin.cpp) makes its own sound.
class Audio
{
public:
    Audio();
    ~Audio();

    bool open(std::string &error);
    bool read(std::vector<float> &chunk, std::string &error);

private:
    struct Backend;
    std::unique_ptr<Backend> m;
};

} // namespace voice
