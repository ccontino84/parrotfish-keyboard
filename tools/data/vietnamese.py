# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Vietnamese spelling helpers shared by the data tools (which put this
folder on sys.path: they run with python3 -I).

- old_tones(text): each syllable's tone mark where the old style puts it:
  on the vowel with a mark (ươ: ơ), else the last vowel before a final
  consonant, else the only one, the first of two (hòa, mùa, thủy) or the
  middle one of three (ngoài). Corrects the new style (hoà, thuỷ: our lists
  use the old one, about 90% of the corpora) and misplaced marks (cuả, qúa).
- is_syllable(word): the word has the shape of a Vietnamese syllable: an
  initial, vowels, a final c ch m n ng nh p t, no doubled vowel but oong,
  ooc (boong, voọc; ưu is none: cứu). Not the foreign words (car, teen) and
  Telex spellings (ddi, vieetj) of the corpora.
- read_telex(word): the syllable Telex keys spell, as the engine reads
  them: lee → lê, bar → bả.
"""

import functools
import re
import unicodedata

TONE_MARKS = "\u0300\u0301\u0303\u0309\u0323"   # huyền sắc ngã hỏi nặng
VOWELS = "aăâeêioôơuưy"
# The language's lowercase letters: a–z (foreign words and names have f j w
# z), đ, and every vowel with every tone.
LETTERS = "abcdefghijklmnopqrstuvwxyzđ" + "".join(
    unicodedata.normalize("NFC", v + t) for v in VOWELS for t in TONE_MARKS) + VOWELS
LETTER_SET = frozenset(LETTERS)

TOKEN = re.compile(r"[^\W\d_]+")
# A syllable's initial (gi only before a vowel: gì), vowels and final.
PARTS = re.compile(r"(ngh|ng|nh|ch|gh|gi(?=[aăâeêioôơuưy])|kh|ph|qu|th|tr|[bcdđghklmnprstvx])?([aăâeêioôơuưy]+)"
                   r"(ch|ng|nh|[cmnpt])?")
DOUBLE = re.compile(r"aa|ee|ii|uu|yy|oo(?!ng|c)")
TONE_KEYS = {"f": "\u0300", "s": "\u0301", "x": "\u0303", "r": "\u0309", "j": "\u0323"}
CIRCUMFLEX, BREVE, HORN, STROKE = "\u0302", "\u0306", "\u031b", "\u0335"


def old_tones(text):
    if text.isascii():
        return text
    return TOKEN.sub(lambda m: place_tone(m.group()), unicodedata.normalize("NFC", text))


@functools.lru_cache(maxsize=None)
def place_tone(word):
    """The word (NFC) with its tone where the old style puts it, if it is a
    syllable with one tone."""
    nfd = unicodedata.normalize("NFD", word)
    tones = [c for c in nfd if c in TONE_MARKS]
    if len(tones) != 1 or not is_syllable(word):
        return word
    letters = unicodedata.normalize("NFC", nfd.replace(tones[0], ""))
    m = PARTS.fullmatch(letters.lower())
    vowels, marked = m.group(2), [i for i, c in enumerate(m.group(2)) if c in "ăâêôơư"]
    if marked:
        k = marked[-1]
    elif m.group(3) or len(vowels) == 1:
        k = len(vowels) - 1
    else:
        k = 0 if len(vowels) == 2 else 1
    k += m.start(2)
    return letters[:k] + unicodedata.normalize("NFC", letters[k] + tones[0]) + letters[k + 1:]


def plain(word):
    """The letters without marks, lowercase: người → nguoi."""
    s = unicodedata.normalize("NFD", word.lower())
    return "".join(c for c in s if not unicodedata.combining(c)).replace("đ", "d")


def is_syllable(word):
    low = word.lower()
    # The vowel marks stay: ưu is no doubled u.
    toneless = unicodedata.normalize("NFC", "".join(c for c in unicodedata.normalize("NFD", low)
                                                    if c not in TONE_MARKS))
    return set(low) <= LETTER_SET and bool(PARTS.fullmatch(toneless)) and not DOUBLE.search(toneless)


def last_vowels(out):
    """(start, end) of the last vowels of the letters read, before any final
    consonants."""
    end = len(out)
    while end and out[end - 1][0] not in "aeiouy":
        end -= 1
    start = end
    while start and out[start - 1][0] in "aeiouy":
        start -= 1
    return start, end


def circumflex_key(out, c):
    """A second a, e or o, right after the first or later (vietej)."""
    if c not in "aeo" or (c == "o" and out and out[-1][0] in "ae"):   # ngoeo, ngoao
        return False
    for k in range(*last_vowels(out)):
        if out[k] == [c, ""]:
            out[k][1] = CIRCUMFLEX
            return True
    return False


def w_key(out):
    """ươ, ưa (but qua: quă), oă, else the first plain o or u."""
    start, end = last_vowels(out)
    first = start + (start > 0 and out[start - 1][0] == "q")   # not qu's u
    for k in range(start, end - 1):
        if out[k] == ["u", ""] and out[k + 1] == ["o", ""]:
            out[k][1] = out[k + 1][1] = HORN
            return True
    for k in range(start, end):
        if out[k] == ["a", ""]:
            if k == first + 1 and out[first] == ["u", ""]:
                out[first][1] = HORN
            else:
                out[k][1] = BREVE
            return True
    for k in range(first, end):
        if out[k] in (["o", ""], ["u", ""]):
            out[k][1] = HORN
            return True
    return False


def read_telex(word):
    """(letters, tone mark) the typed letters spell read as Telex, as
    tone_key gives them; None if they ask for no mark or a letter isn't
    Vietnamese. In step with the engine's telex::read (telex.cpp): both are
    tested on tests/data/telex.tsv."""
    out = []   # [plain letter, mark]
    tone, vowel = "", False
    for c in word.lower():
        if c not in LETTER_SET:
            return None
        nfd = unicodedata.normalize("NFD", c)
        letter, marks = nfd[0], nfd[1:]
        if c == "đ":
            letter, marks = "d", STROKE
        if not marks:
            if vowel and (c in TONE_KEYS or c == "z"):
                tone = TONE_KEYS.get(c, "")
                continue
            if circumflex_key(out, c):
                continue
            if c == "d" and out and out[0] == ["d", ""] and (vowel or len(out) == 1):
                out[0][1] = STROKE
                continue
            if c == "w":
                if w_key(out):
                    continue
                letter, marks = "u", HORN
        tone = next((m for m in marks if m in TONE_MARKS), tone)
        vowel = vowel or letter in "aeiouy"
        out.append([letter, "".join(m for m in marks if m not in TONE_MARKS)])
    if len(out) > 1 and out[-1] == ["o", HORN] and out[-2][0] == "u":   # thuở: no syllable ends in ươ
        out[-2][1] = ""
    if not tone and not any(m for _, m in out):
        return None
    return unicodedata.normalize("NFC", "".join("đ" if m == STROKE else l + m for l, m in out)), tone


def tone_key(syllable):
    """(letters without the tone, tone mark) of a lowercase syllable: hòa and
    hoà give the same."""
    nfd = unicodedata.normalize("NFD", syllable.lower())
    tone = next((c for c in nfd if c in TONE_MARKS), "")
    return unicodedata.normalize("NFC", "".join(c for c in nfd if c not in TONE_MARKS)), tone
