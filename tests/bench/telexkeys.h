// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

// How Vietnamese texts are typed on a keyboard without their letters
// (sentence-bench -a).

#pragma once

#include "parrotfish/telex.h"

#include <string>

namespace bench {

enum class Typing {
    AsWritten,
    Telex,     // each mark after its letter, the tone last (vieetj)
    Late,      // marks and tone after the syllable (vietej)
    Keys,      // the marked letters on keys, the tone in Telex (viêtj)
    NoTones,   // marks in Telex, no tones (vieet)
    Bare,      // neither (viet)
};

inline bool parseTyping(const std::string &name, Typing *out)
{
    static const char *const names[] = {"as-written", "telex", "late", "keys", "no-tones", "bare"};
    for (int i = 0; i < 6; ++i)
        if (name == names[i]) {
            *out = static_cast<Typing>(i);
            return true;
        }
    return false;
}

// `word` as typed: lowercase, or itself where it has nothing to spell out.
inline std::u32string typedKeys(const std::u32string &word, Typing typing)
{
    using namespace parrotfish::telex;
    Spelling s;
    if (typing == Typing::AsWritten || !spell(word, &s) || !s.marked())
        return word;
    std::u32string out, late;
    bool hornTyped = false;
    for (size_t k = 0; k < s.letters.size(); ++k) {
        const Letter &l = s.letters[k];
        if (typing == Typing::Keys && l.mark != Mark::None) {
            out.push_back(compose(l));
            continue;
        }
        out.push_back(l.base);
        if (typing == Typing::Bare || l.mark == Mark::None)
            continue;
        const bool horn = l.mark == Mark::Horn || l.mark == Mark::Breve;
        const bool pair = l.mark == Mark::Horn && k + 1 < s.letters.size() && s.letters[k + 1].mark == Mark::Horn;
        if (pair || (horn && hornTyped))
            continue;   // one w for ươ, after the o
        hornTyped = horn;
        (typing == Typing::Late ? late : out).push_back(horn ? U'w' : l.base);
    }
    out += late;
    if (s.tone != Tone::None && typing != Typing::NoTones && typing != Typing::Bare)
        out.push_back(U"_fsrxj"[static_cast<int>(s.tone)]);
    return out;
}

} // namespace bench
