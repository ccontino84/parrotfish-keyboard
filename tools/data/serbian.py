# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Serbian's two alphabets, for the data tools (which put this folder on
sys.path: they run with python3 -I).

- to_latin(text): Cyrillic letters as Latin ones, always the same (љ: lj).
- to_cyrillic(text): the other way. lj, nj, dž are one letter (љ њ џ) but in
  the words of TWO_LETTERS (инјекција, надживети). A word with a letter
  Serbian doesn't have (Washington, Müller) stays in Latin letters.
"""

import functools
import re
import unicodedata

CYRILLIC = "абвгдђежзијклмнопрстћуфхцчш"
LATIN = "abvgdđežzijklmnoprstćufhcčš"
DIGRAPHS = {"љ": "lj", "њ": "nj", "џ": "dž"}
LETTERS = CYRILLIC + "љњџ"

TO_LATIN = dict(zip(CYRILLIC + CYRILLIC.upper(), LATIN + LATIN.upper())) | DIGRAPHS
TO_CYRILLIC = {latin: c for c, latin in TO_LATIN.items() if len(latin) == 1}
WORD = re.compile(r"[^\W\d_]+")
CYRILLIC_WORD = re.compile(r"[Ѐ-ӿ]+")
DIGRAPH = re.compile(r"(lj|nj|dž)", re.I)
# Where n j and d ž are two letters: the n or d that this finds.
TWO_LETTERS = re.compile(
    r"n(?=j(?:ek[ct]|icir))(?<=in)"                         # injekcija, injicirati
    r"|(?<=^ko)n(?=j(?:u[gkn]|ekt))|(?<=^di[sz]ju)n(?=j)"   # konjugacija, konjunkcija, konjektura
    r"|(?<=^a)n(?=jon)|(?<=^ta)n(?=jug)|(?<=^va)n(?=jezi)|(?<=^pi)n(?=jin)|(?<=^ma)n(?=jog)"
    r"|(?<=^na)d(?=ž(?:iv|njev|up))|(?<=^po)d(?=ž(?:anr|up|ar|e[gž]))|(?<=^pre)d(?=ž)|(?<=^o)d(?=ž(?:al|iv))")


def _capital(word, at):
    """Whether the letter at `at`, a capital, is in a word in capitals."""
    beside = word[at + 1:at + 2] or word[at - 1:at] if at else word[1:2]
    return beside != "" and beside.isupper()


@functools.lru_cache(maxsize=None)
def _latin_word(word):
    out = []
    for i, c in enumerate(word):
        low = DIGRAPHS.get(c.lower())
        if low is None or c.islower():
            out.append(TO_LATIN.get(c, c))
        else:
            out.append(low.upper() if _capital(word, i) else low.capitalize())
    return "".join(out)


def to_latin(text):
    """`text` in Latin letters."""
    if text.isascii():
        return text
    return CYRILLIC_WORD.sub(lambda m: _latin_word(m.group()), text)


@functools.lru_cache(maxsize=None)
def _cyrillic_word(word):
    split = {m.start() for m in TWO_LETTERS.finditer(word.lower())}
    out, i = [], 0
    while i < len(word):
        pair = word[i:i + 2]
        if DIGRAPH.fullmatch(pair) and i not in split:
            letter = next(c for c, latin in DIGRAPHS.items() if latin == pair.lower())
            out.append(letter if pair[0].islower() else letter.upper())
            i += 2
            continue
        if word[i] not in TO_CYRILLIC:
            return word
        out.append(TO_CYRILLIC[word[i]])
        i += 1
    return "".join(out)


def to_cyrillic(text):
    """`text` in Cyrillic letters."""
    return WORD.sub(lambda m: _cyrillic_word(m.group()), unicodedata.normalize("NFC", text))
