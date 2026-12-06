// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Recognizer's text work, without sherpa-onnx: shared by the helper and its
// stand-in.

#include "recognizer.h"

#include "common.h"

#include <cstring>

namespace voice {

std::string Recognizer::decode(const std::vector<float> &audio)
{
    std::string text;
    for (size_t at = 0; at < audio.size(); at += ChunkSeconds * Rate) {
        const size_t n = std::min<size_t>(audio.size() - at, ChunkSeconds * Rate);
        text = append(text, join(tokens(audio.data() + at, static_cast<int>(n))));
    }
    return text;
}

std::string Recognizer::join(const std::vector<Token> &tokens, float from, float to)
{
    std::string s;
    for (auto &t : tokens)
        if (t.time >= from && t.time < to)
            s += t.text;
    const std::string mark = "\xe2\x96\x81";   // SentencePiece's word start
    for (size_t p; (p = s.find(mark)) != std::string::npos;)
        s.replace(p, mark.size(), " ");
    const auto first = s.find_first_not_of(' ');
    const auto last = s.find_last_not_of(' ');
    return first == std::string::npos ? std::string() : s.substr(first, last - first + 1);
}

std::pair<std::string, std::string> Recognizer::split(const std::vector<Token> &tokens, float left, float split)
{
    size_t i = 0, j;
    while (i < tokens.size() && tokens[i].time < left)
        ++i;
    while (i < tokens.size() && punctuation(tokens[i].text))
        ++i;
    j = i;
    while (j < tokens.size() && tokens[j].time < split)
        ++j;
    while (j < tokens.size() && punctuation(tokens[j].text))
        ++j;
    const std::vector<Token> a(tokens.begin() + i, tokens.begin() + j), b(tokens.begin() + j, tokens.end());
    return {join(a), join(b)};
}

std::string Recognizer::append(const std::string &text, const std::string &part)
{
    return text.empty() || part.empty() ? text + part : text + " " + part;
}

void Recognizer::logTime(double since, size_t samples)
{
    log("decoded " + std::to_string(samples / double(Rate)).substr(0, 5) + " s in "
        + std::to_string(now() - since).substr(0, 5) + " s");
}

bool Recognizer::punctuation(const std::string &token)
{
    bool any = false;
    for (char c : token) {
        if (c == ' ')
            continue;
        if (!std::strchr(",.;:!?", c))
            return false;
        any = true;
    }
    return any;
}

} // namespace voice
