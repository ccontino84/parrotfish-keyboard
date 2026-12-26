#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""The Serbian wordlists, one in each alphabet, from the srLex 1.3
inflectional lexicon (CC BY-SA 4.0, hdl.handle.net/11356/1233) and the AOSP
list, in the AOSP format that tools/data/build-dict.py reads.

Usage: serbian-wordlist.py SRLEX.gz AOSP.gz ENGLISH.gz WORDS.tsv KEEP LATIN.gz CYRILLIC.gz
                           [--top N] [--min-count N] [--corpus-min N]

The AOSP list (Cyrillic) takes its frequencies from Wikipedia's articles on
places and stars (насеље, магнитуда) and has few first and second persons;
srLex has each form's count in the srWaC web corpus, but lacks common words
(zašto, mišljenje) or hardly counts them (neću). So: srLex's forms seen N times or more (--min-count,
default 10) with their counts, and the AOSP words it lacks, with their count
in WORDS.tsv (corpus-ngrams.py, Latin letters) brought to srLex's scale; an
AOSP word seen less often than N keeps N. Words both lack are taken from
WORDS.tsv, counted the same way, if seen --corpus-min times or more (default
200: covid) and not English; one mostly written with a capital inside
sentences keeps it. A word of srLex counts at least a tenth of its count in
WORDS.tsv (not all of it: WORDS.tsv has much parliament text). The N most frequent (--top, default 250,000, as
the other lists) get the AOSP list's frequencies by rank.

The Cyrillic list leaves out the words with letters Serbian doesn't have
(web, Windows) and, unless the AOSP list has them, those spelled as in
another language: English ones (ENGLISH.gz: online) and names that don't
look Serbian (Google, John; Ćosić stays).

Both leave out words typed without their marks, common on the web and in the
AOSP list (zelim, takodje): srLex lacks them, and has or the web prefers the
marked one (želim, takođe). srLex itself has some with dj (nadje for nađe) or
hardly counted (necu). The words of KEEP (sr_Latn.keep) stay.
"""

import argparse
import gzip
import os
import re
import statistics
import sys

# python3 -I leaves this folder out of sys.path.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from corpustext import STRETCHED, WORD, read_list, read_wordlist, write_wordlist  # noqa: E402
import serbian  # noqa: E402

# Serbian words the AOSP list lacks that are spelled as English ones.
NOT_ENGLISH = set("""tablet pardon probate aha haha oho gratis reprogram placebo bot halal karaoke fiesta vibrator kernel
    implant normative motivator manipulator regenerator minibus hematoma kimono rap tirade roaming vespa tester mutant
    vodka promenade inhalator stent tremor separator alternator moped biceps triceps patina aspirator memento uterus
    respirator heparin ambient incognito sebum napalm matador veranda migrant humanoid citrus salamander antagonist
    bingo pergola kebab steroid elevator tabulator resort""".split())
ONE_LETTER = set("aiouskeOAIUSKE")
# Spellings of other languages: double consonants but those a prefix makes
# (oddaljen, vannastavni), and letters Serbian doesn't write together.
FOREIGN = re.compile(r"(?<!^o)(?<!^[nv]a)(?<!^po)(?<!^pre)([bcčdfghklmnprstvzšž])\1|(?<!^n)ee|oogl|book|[cp]h(?![aeiou])"
                     r"|th$|sh$|ck$|tz|ght|sch")
# A Serbian name, not one spelled as abroad (John, Dusan for Dušan).
SERBIAN_NAME = re.compile(r"[čćžšđ]|[ln]j|(?:ov|ev|in|sk)(?:[aeiou]|om|im|ih|og|oj)?$")
# Of a word's spellings in lowercase and with a capital (nada, Nada; not
# srbije), those with this share of the commoner one.
CASE_SHARE = 0.1
CAPITAL_SHARE = 0.7
# A word typed without its marks: the marked one is this many times as common.
MARKED_RATIO = 5
MARKS = "čćžšđ"
PLAIN = str.maketrans(MARKS, "cczsd")
# The share of its corpus count that a word of srLex has at least.
CORPUS_SHARE = 0.1
CYRILLIC_ONLY = re.compile(r"[Ѐ-ӿ]+(?:['-][Ѐ-ӿ]+)*")


def lexicon(path):
    """{form: count} of srLex, all its readings together."""
    counts = {}
    with gzip.open(path, "rt", encoding="utf-8") as fh:
        for line in fh:
            f = line.rstrip("\n").split("\t")
            if f[6] != "0" and WORD.fullmatch(f[0]) and (len(f[0]) > 1 or f[0] in ONE_LETTER):
                counts[f[0]] = counts.get(f[0], 0) + int(f[6])
    return counts


def corpus_words(path):
    """{word: (count, its spelling: with a capital if mostly written so)}."""
    words = {}
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            word, count, inner, capitalised, spelling = line.rstrip("\n").split("\t")
            name = spelling and int(capitalised) >= CAPITAL_SHARE * max(1, int(inner))
            words[word] = int(count), spelling if name else word
    return words


def typed_plain(words, known, keep):
    """Those of `words` that are another word typed without its marks: not
    those `known`, unless with dj, nor those of `keep`."""
    def marks(w):
        return sum(c in MARKS for c in w.lower())

    marked = {}   # as typed plain -> (count, word)
    for w, n in words.items():
        if marks(w):
            for plain in {w.lower().translate(PLAIN), w.lower().replace("đ", "dj").translate(PLAIN)}:
                marked[plain] = max((n, w), marked.get(plain, (0, "")))
    found = set()
    for w, n in words.items():
        if (w.lower() in known and not (w.islower() and "dj" in w)) or w in keep or w[1:] != w[1:].lower():
            continue
        count, other = marked.get(w.lower().translate(PLAIN), (0, ""))
        if marks(other) > marks(w) and count >= MARKED_RATIO * n:
            found.add(w)
    return found


def merged(lexicon, aosp, corpus, english, keep, min_count, corpus_min):
    """{word: count} of the three sources, in Latin letters."""
    total, most = {}, {}
    for w, n in lexicon.items():
        k = w.lower()
        total[k] = total.get(k, 0) + n
        most[k] = max(n, most.get(k, 0))
    ratio = statistics.median(n / corpus[w][0] for w, n in total.items() if w in corpus and corpus[w][0] >= 100)
    floors = {w: round(CORPUS_SHARE * ratio * n) for w, (n, _) in corpus.items()}
    counted = {w for w, n in total.items() if n >= floors.get(w, 0)}
    words = {w: n for w, n in lexicon.items()
             if w.lower() in counted and n >= max(min_count, CASE_SHARE * most[w.lower()])}
    words |= {corpus[w][1]: floors[w] for w in total if w not in counted and floors[w] >= min_count}
    known = {w.lower() for w in words}
    for w in sorted(aosp):
        if w.lower() not in known and WORD.fullmatch(w) and (len(w) > 1 or w in ONE_LETTER):
            words[w] = max(min_count, round(ratio * corpus.get(w.lower(), (0, ""))[0]))
    known |= {w.lower() for w in aosp}
    for w, (n, spelling) in corpus.items():
        if n >= corpus_min and w not in known and w not in english and len(w) > 2 and not STRETCHED.search(w):
            words[spelling] = round(ratio * n)
    plain = typed_plain(words, counted, keep)
    return {w: n for w, n in words.items() if w not in plain}


def in_cyrillic(word, spelled, listed, english):
    """`word` in Cyrillic letters, None if it is of another language: a word
    the AOSP list lacks that is English, or a name not of a Serbian shape."""
    if word in spelled and not serbian.TWO_LETTERS.search(word.lower()):
        return spelled[word]
    out = serbian.to_cyrillic(word)
    if not CYRILLIC_ONLY.fullmatch(out) or FOREIGN.search(word.lower()):
        return None
    if word.lower() in listed or word.split("-")[0].lower() in listed:
        return out
    if word.islower():
        return out if word not in english or word in NOT_ENGLISH else None
    return out if SERBIAN_NAME.search(word) and "dj" not in word.lower() else None


def write(path, lang, description, counts, scale):
    write_wordlist(path, lang, description, [(word, "") for word, _ in counts], scale)
    print(f"{path}: {len(counts)} words; the last seen {counts[-1][1]} times", file=sys.stderr)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("srlex")
    ap.add_argument("aosp")
    ap.add_argument("english")
    ap.add_argument("words")
    ap.add_argument("keep")
    ap.add_argument("latin")
    ap.add_argument("cyrillic")
    ap.add_argument("--top", type=int, default=250000)
    ap.add_argument("--min-count", type=int, default=10)
    ap.add_argument("--corpus-min", type=int, default=200)
    args = ap.parse_args()
    listed = read_wordlist(args.aosp)
    aosp = {serbian.to_latin(w) for w in listed}
    english = {w.lower() for w in read_wordlist(args.english)}
    words = merged(lexicon(args.srlex), aosp, corpus_words(args.words), english, set(read_list(args.keep)),
                   args.min_count, args.corpus_min)
    entries = sorted(words.items(), key=lambda e: (-e[1], e[0]))
    scale = sorted(listed.values(), reverse=True)
    write(args.latin, "sr_Latn", "Srpski", entries[:args.top], scale)

    # The AOSP list knows how its words are spelled in Cyrillic (Шенјанг): the
    # commoner spelling, but for the words serbian.py knows (инјекција).
    spelled = {serbian.to_latin(w): w for w in sorted(listed, key=listed.get) if CYRILLIC_ONLY.fullmatch(w)}
    lower = {w.lower() for w in aosp}
    cyrillic = [(c, n) for c, n in ((in_cyrillic(w, spelled, lower, english), n) for w, n in entries) if c]
    write(args.cyrillic, "sr", "Српски", cyrillic[:args.top], scale)


if __name__ == "__main__":
    main()
