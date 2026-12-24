// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Telex, how Vietnamese is typed on a keyboard without its letters: aa ee oo
// for â ê ô, aw ow uw (or w alone) for ă ơ ư, dd for đ, and after the vowel
// s f r x j for the tones (z: none). The engine reads it as a spelling of the
// word (Dictionary::telex); the letters typed stay as they are.

#pragma once

#include <string>
#include <vector>

namespace parrotfish {
namespace telex {

enum class Tone : unsigned char { None, Huyen, Sac, Hoi, Nga, Nang };   // a à á ả ã ạ
enum class Mark : unsigned char { None, Circumflex, Breve, Horn, Stroke };

struct Letter {
    char32_t base;   // a plain lowercase letter
    Mark mark;
};

struct Spelling {
    std::vector<Letter> letters;
    Tone tone = Tone::None;

    std::u32string plain() const;
    bool marked() const;   // a mark or a tone
};

// The letters of a word as written; false if one is neither a-z nor
// Vietnamese.
bool spell(const std::u32string &word, Spelling *out);

// The letter as written.
char32_t compose(const Letter &letter, Tone tone = Tone::None);

// The tone of a final oa, oe or uy: on its first vowel (hòa, thủy: the old
// style, the dictionary's) or on its second (hoà, thuỷ). Other words are
// written alike in both.
enum class ToneStyle : unsigned char { Old, New };
std::u32string placeTone(const std::u32string &word, ToneStyle style);

// What typed letters spell, read as Telex; Vietnamese letters with a key of
// their own may be among them.
struct Reading {
    Spelling spelling;
    std::vector<size_t> from;   // of each letter: the typed one it comes from
};
bool read(const std::u32string &typed, Reading *out);

// The marks and tone of `word` against those typed. `prefix`: `word` goes on
// after the letters typed, so those it has more may still be typed.
struct Difference {
    int wrong = 0;     // typed, not in the word
    int missing = 0;   // in the word, not typed
    bool missingTone = false;
    bool none() const { return !wrong && !missing && !missingTone; }
};
Difference compare(const Spelling &typed, const Spelling &word, bool prefix = false);

} // namespace telex
} // namespace parrotfish
