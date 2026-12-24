// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "parrotfish/telex.h"
#include "parrotfish/utf8.h"

#include <algorithm>

namespace parrotfish {
namespace telex {

namespace {

// The vowels of each base and mark, by Tone.
const struct { char32_t base; Mark mark; const char32_t *tones; } Vowels[] = {
    {U'a', Mark::None, U"aàáảãạ"}, {U'a', Mark::Circumflex, U"âầấẩẫậ"}, {U'a', Mark::Breve, U"ăằắẳẵặ"},
    {U'e', Mark::None, U"eèéẻẽẹ"}, {U'e', Mark::Circumflex, U"êềếểễệ"}, {U'i', Mark::None, U"iìíỉĩị"},
    {U'o', Mark::None, U"oòóỏõọ"}, {U'o', Mark::Circumflex, U"ôồốổỗộ"}, {U'o', Mark::Horn, U"ơờớởỡợ"},
    {U'u', Mark::None, U"uùúủũụ"}, {U'u', Mark::Horn, U"ưừứửữự"}, {U'y', Mark::None, U"yỳýỷỹỵ"},
};

bool splitLetter(char32_t c, Letter *letter, Tone *tone)
{
    *tone = Tone::None;
    if (c >= U'a' && c <= U'z') {
        *letter = {c, Mark::None};
        return true;
    }
    if (c == U'đ') {
        *letter = {U'd', Mark::Stroke};
        return true;
    }
    for (const auto &v : Vowels)
        for (int t = 0; t < 6; ++t)
            if (v.tones[t] == c) {
                *letter = {v.base, v.mark};
                *tone = static_cast<Tone>(t);
                return true;
            }
    return false;
}

bool isVowel(char32_t c)
{
    return std::u32string(U"aeiouy").find(c) != std::u32string::npos;
}

Tone toneKey(char32_t c)
{
    const size_t i = std::u32string(U"fsrxj").find(c);
    return i == std::u32string::npos ? Tone::None : static_cast<Tone>(i + 1);
}

// The last vowels of the letters read, before any final consonants.
struct Run { size_t start, end; };
Run lastVowels(const std::vector<Letter> &letters)
{
    Run r = {0, letters.size()};
    while (r.end > 0 && !isVowel(letters[r.end - 1].base))
        --r.end;
    for (r.start = r.end; r.start > 0 && isVowel(letters[r.start - 1].base);)
        --r.start;
    return r;
}

// A second a, e or o, right after the first or later in the syllable (vietej).
bool circumflex(std::vector<Letter> &letters, char32_t c)
{
    if (c != U'a' && c != U'e' && c != U'o')
        return false;
    const Run r = lastVowels(letters);
    const char32_t before = letters.empty() ? 0 : letters.back().base;
    if (c == U'o' && (before == U'a' || before == U'e'))
        return false;   // ngoeo, ngoao
    for (size_t k = r.start; k < r.end; ++k)
        if (letters[k].base == c && letters[k].mark == Mark::None) {
            letters[k].mark = Mark::Circumflex;
            return true;
        }
    return false;
}

// w: ươ, ưa (but qua: quă), oă, else the first plain o or u.
bool hornOrBreve(std::vector<Letter> &letters)
{
    const Run r = lastVowels(letters);
    const bool afterQ = r.start > 0 && letters[r.start - 1].base == U'q';
    const size_t first = r.start + (afterQ ? 1 : 0);   // not qu's u
    const auto plain = [&](size_t k, char32_t c) {
        return k < r.end && letters[k].base == c && letters[k].mark == Mark::None;
    };
    for (size_t k = r.start; k < r.end; ++k)
        if (plain(k, U'u') && plain(k + 1, U'o')) {
            letters[k].mark = letters[k + 1].mark = Mark::Horn;
            return true;
        }
    for (size_t k = r.start; k < r.end; ++k)
        if (plain(k, U'a')) {
            if (k == first + 1 && plain(first, U'u'))
                letters[first].mark = Mark::Horn;
            else
                letters[k].mark = Mark::Breve;
            return true;
        }
    for (size_t k = first; k < r.end; ++k)
        if (plain(k, U'o') || plain(k, U'u')) {
            letters[k].mark = Mark::Horn;
            return true;
        }
    return false;
}

} // namespace

std::u32string Spelling::plain() const
{
    std::u32string out;
    for (const Letter &l : letters)
        out.push_back(l.base);
    return out;
}

bool Spelling::marked() const
{
    return tone != Tone::None
            || std::any_of(letters.begin(), letters.end(), [](const Letter &l) { return l.mark != Mark::None; });
}

bool spell(const std::u32string &word, Spelling *out)
{
    *out = Spelling();
    for (char32_t c : word) {
        Letter letter;
        Tone tone;
        if (!splitLetter(utf8::toLower(c), &letter, &tone))
            return false;
        out->letters.push_back(letter);
        if (tone != Tone::None)
            out->tone = tone;
    }
    return true;
}

char32_t compose(const Letter &letter, Tone tone)
{
    if (letter.mark == Mark::Stroke)
        return U'đ';
    for (const auto &v : Vowels)
        if (v.base == letter.base && v.mark == letter.mark)
            return v.tones[static_cast<int>(tone)];
    return letter.base;
}

std::u32string placeTone(const std::u32string &word, ToneStyle style)
{
    const size_t n = word.size();
    if (n < 2)
        return word;
    Letter first, second;
    Tone onFirst, onSecond;
    if (!splitLetter(utf8::toLower(word[n - 2]), &first, &onFirst)
            || !splitLetter(utf8::toLower(word[n - 1]), &second, &onSecond)
            || first.mark != Mark::None || second.mark != Mark::None
            || !((first.base == U'o' && (second.base == U'a' || second.base == U'e'))
                 || (first.base == U'u' && second.base == U'y')))
        return word;
    if (n > 2) {   // quý: u belongs to q; ngoéo's kind has no second style
        Letter before;
        Tone tone;
        if (!splitLetter(utf8::toLower(word[n - 3]), &before, &tone) || isVowel(before.base) || before.base == U'q')
            return word;
    }
    const Tone from = style == ToneStyle::Old ? onSecond : onFirst;
    if (from == Tone::None || (onFirst != Tone::None && onSecond != Tone::None))
        return word;
    std::u32string out = word;
    const auto put = [&out](size_t i, const Letter &letter, Tone tone) {
        const char32_t c = compose(letter, tone);
        out[i] = utf8::isUpper(out[i]) ? utf8::toUpper(c) : c;
    };
    put(n - 2, first, style == ToneStyle::Old ? from : Tone::None);
    put(n - 1, second, style == ToneStyle::Old ? Tone::None : from);
    return out;
}

bool read(const std::u32string &typed, Reading *out)
{
    *out = Reading();
    std::vector<Letter> &letters = out->spelling.letters;
    bool vowel = false;
    for (size_t i = 0; i < typed.size(); ++i) {
        Letter letter;
        Tone tone;
        if (!splitLetter(utf8::toLower(typed[i]), &letter, &tone))
            return false;
        const char32_t key = letter.mark == Mark::None && tone == Tone::None ? letter.base : 0;
        if (vowel && (toneKey(key) != Tone::None || key == U'z')) {
            out->spelling.tone = toneKey(key);
            continue;
        }
        if (circumflex(letters, key))
            continue;
        if (key == U'd' && !letters.empty() && letters[0].base == U'd' && letters[0].mark == Mark::None
                && (vowel || letters.size() == 1)) {
            letters[0].mark = Mark::Stroke;
            continue;
        }
        if (key == U'w') {
            if (hornOrBreve(letters))
                continue;
            letter = {U'u', Mark::Horn};
        }
        if (tone != Tone::None)
            out->spelling.tone = tone;
        vowel = vowel || isVowel(letter.base);
        letters.push_back(letter);
        out->from.push_back(i);
    }
    // No syllable ends in ươ: thuowr is thuở.
    const size_t n = letters.size();
    if (n >= 2 && letters[n - 1].base == U'o' && letters[n - 1].mark == Mark::Horn && letters[n - 2].base == U'u')
        letters[n - 2].mark = Mark::None;
    return true;
}

Difference compare(const Spelling &typed, const Spelling &word, bool prefix)
{
    Difference d;
    std::vector<Letter> left;   // the word's marked letters
    for (size_t k = 0; k < word.letters.size() && (!prefix || k < typed.letters.size()); ++k)
        if (word.letters[k].mark != Mark::None)
            left.push_back(word.letters[k]);
    for (const Letter &l : typed.letters) {
        if (l.mark == Mark::None)
            continue;
        const auto it = std::find_if(left.begin(), left.end(), [&](const Letter &w) {
            return w.base == l.base && w.mark == l.mark;
        });
        if (it == left.end())
            ++d.wrong;
        else
            left.erase(it);
    }
    if (typed.tone != Tone::None && typed.tone != word.tone)
        ++d.wrong;
    if (!prefix) {
        d.missing = static_cast<int>(left.size());
        d.missingTone = typed.tone == Tone::None && word.tone != Tone::None;
    }
    return d;
}

} // namespace telex
} // namespace parrotfish
