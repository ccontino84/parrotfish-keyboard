#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""A wordlist (data/leipzig/LANG_wordlist.combined.gz) from Leipzig Corpora
Collection downloads (CC BY, wortschatz-leipzig.de), for languages AOSP has
no list for, in the AOSP format that tools/data/build-dict.py reads.

Usage: leipzig-wordlist.py LANG SCALE_WORDLIST.gz OUT.gz CORPUS.tar.gz...
                           [--top N] [--min-count N] [--acronym-min N]
                           [--foreign LIST.gz]... [--foreign-ratio R]
                           [--foreign-floor N] [--other-words WORDS]
                           [--exclude TEST_FILE]...

LANG is uk, bg or ca. Each CORPUS is a Leipzig archive
(xxx_news_2024_1M.tar.gz), whose *-sentences.txt are counted, or a
ParlaMint archive (ParlaMint-ES-CT.tgz), whose TEI speech segments in LANG
are (those in other languages are left out). A sentence repeated across
archives counts once; one of the test sets (--exclude) or one with many
words of --other-words (comma-separated, lowercase: function words of other
languages) not at all. Words are
letters with inner ' or - (’ ʼ ‘ ` count as ': м'ясо) and Catalan's l·l
(ŀl counts as l·l); a word with a letter outside the language's alphabet
(Latin, ы in Ukrainian), of a foreign shape (ca: -ción), with a digit or,
unless an acronym, with a letter three times in a row (sooo, hmmm) is left
out. Case:
- a word capitalised where a sentence or quote can't start, at least ten
  times as often as it is written in lowercase, is a name and keeps its
  capital (Київ); otherwise it is lowercase (віра, not the name Віра);
  after an elided article or preposition (ca l', d') the next letter is
  the one that counts (d'Europa, l'home);
- a word mostly in capitals is an acronym, kept (flagged abbreviation, as
  AOSP does) only if seen --acronym-min times (default 1,000) or more;
  Roman numerals are left out;
- one-letter words only from the language's list (no initials, no р. for
  рік), which may have a letter of their own (Bulgarian ѝ).
With --foreign (the Russian AOSP list; more than one may be given), a word
of such a list much rarer in the corpus than in the list (its rank more
than R times lower, default 300) is taken for a quote in that language and
left out (что, человек), unless it is among the N commonest
(--foreign-floor, default 5,000) or in the language's not_foreign set.
The N most frequent words (default 250,000, as the other lists; fewer when
words seen as often as the first one left out must go too) seen --min-count
times or more (default 5: the tail below has more typos) get the
frequencies of SCALE_WORDLIST by rank (an AOSP list), so that they sit on
the same scale as the other languages' lists.
The same inputs give the same output, byte for byte.

Counting 5M sentences takes about three minutes.
"""

import argparse
import collections
import gzip
import hashlib
import os
import re
import sys

# python3 -I leaves this folder out of sys.path.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from corpustext import (  # noqa: E402
    SENTENCE_END, STRETCHED, WORD, archive_texts, normalise, test_sentences, wordlist_entries)

LANGS = {
    "uk": {"description": "Українська",
           "letters": "абвгґдеєжзиіїйклмнопрстуфхцчшщьюя'-",
           "single": "абвєжзйіоуя",
           # Taken for Russian by --foreign, but Ukrainian too (checked by hand).
           "not_foreign": {"он", "но", "других", "смерти", "умер"}},
    "bg": {"description": "Български",
           "letters": "абвгдежзийклмнопрстуфхцчшщъьюя-",
           # ѝ only as a word of its own: within one, a й spelt wrong (тоѝ).
           "single": "авеиосуяѝ",
           "not_foreign": set()},
    "ca": {"description": "Català",
           "letters": "abcdefghijklmnopqrstuvwxyzàçèéíïòóúü·'-",
           "single": "aiou",
           "elided": ("l'", "d'", "s'", "n'", "m'", "t'"),
           "roman": "latin",
           # Spanish words in Catalan text: Catalan writes -ció.
           "foreign_shape": re.compile(r"ción|ciones$"),
           # Taken for French or Spanish by --foreign, but Catalan too:
           # Balearic sa, literary ans, Valencian este.
           "not_foreign": {"sa", "ans", "plus", "para", "este", "esta", "estos"}},
}

# A capital after these (or at the start) may just start a sentence or quote.
OPENER = re.compile(r"[.!?:;«\"“„…—–-]")
# Roman numerals: in Cyrillic letters (ХХІ століття) or Latin ones (segle XXI).
ROMAN = {"cyrillic": re.compile(r"^[ІХ]+$"),
         "latin": re.compile(r"^X{0,3}(?:IX|IV|V?I{0,3})$")}


def texts(paths, lang):
    """The sentences of the archives: Leipzig's, those of ParlaMint's TEI
    segments in `lang`."""
    for path in paths:
        for speech, text in archive_texts(path, lang):
            yield from [text] if speech is None else SENTENCE_END.split(text)


def sentences(paths, lang, other, excluded, stats):
    """Sentences of the archives, NFC, without stress marks; repeats and
    those in the other language (stats["other"]) skipped."""
    seen = set()
    for s in texts(paths, lang):
        s = normalise(s)
        h = hashlib.blake2b(s.encode(), digest_size=8).digest()
        if h in seen or s.strip() in excluded:
            continue
        seen.add(h)
        if other:
            words = WORD.findall(s)
            if sum(w.lower() in other for w in words) >= max(2, 0.15 * len(words)):
                stats["other"] += 1
                continue
        stats["sentences"] += 1
        yield s


def count(paths, lang, other, excluded, stats):
    """{surface form: [count, count where a capital means a name]}."""
    counts = collections.defaultdict(lambda: [0, 0])
    for s in sentences(paths, lang, other, excluded, stats):
        end = 0
        for m in WORD.finditer(s):
            c = counts[m.group()]
            c[0] += 1
            if end and not OPENER.search(s, end, m.start()):
                c[1] += 1
            end = m.end()
    return counts


def choose(counts, lang, acronym_min):
    """{word: (count, acronym)}, one spelling per lowercase form."""
    letters, single = set(LANGS[lang]["letters"]), LANGS[lang]["single"]
    shape = LANGS[lang].get("foreign_shape")
    groups = collections.defaultdict(list)
    for form, (n, inner) in counts.items():
        low = form.lower()
        if (low in single or (len(low) > 1 and set(low) <= letters)) and not (shape and shape.search(low)):
            groups[low].append((form, n, inner))
    elided = LANGS[lang].get("elided", ())
    roman = ROMAN[LANGS[lang].get("roman", "cyrillic")]
    out = {}
    for low, forms in groups.items():
        # The elided article or preposition (l', d') and the word after it.
        cut = next((len(e) for e in elided if low.startswith(e) and len(low) > len(e)), 0)
        heads = [(f[cut:], n, i) for f, n, i in forms]
        total = sum(n for _, n, _ in forms)
        lower = sum(n for f, n, _ in heads if f[0].islower())
        caps = sum(n for f, n, _ in heads if len(f) > 1 and f.isupper())
        cap = [(i, low[:cut] + f) for f, _, i in heads if f[0].isupper() and not (len(f) > 1 and f.isupper())]
        if caps > total - caps:
            if total >= acronym_min and not roman.match(low[cut:].upper()):
                out[low[:cut] + low[cut:].upper()] = (total, True)
        elif STRETCHED.search(low):
            continue
        elif cap and max(cap)[0] > 0 and sum(i for i, _ in cap) >= 10 * lower:
            out[max(cap)[1]] = (total, False)
        else:
            out[low] = (total, False)
    return out


def ranks(path):
    """{lowercase word: rank} of an AOSP list, by frequency."""
    found = sorted(((e["word"], e["f"]) for e in wordlist_entries(path)), key=lambda e: -e[1])
    out = {}
    for i, (w, _) in enumerate(found):
        out.setdefault(w.lower(), i + 1)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("lang", choices=sorted(LANGS))
    ap.add_argument("scale")
    ap.add_argument("out")
    ap.add_argument("corpora", nargs="+")
    ap.add_argument("--top", type=int, default=250000)
    ap.add_argument("--min-count", type=int, default=5)
    ap.add_argument("--acronym-min", type=int, default=1000)
    ap.add_argument("--foreign", action="append", default=[])
    ap.add_argument("--foreign-ratio", type=float, default=300)
    # The commonest words are never taken for foreign ones (по, так in Ukrainian).
    ap.add_argument("--foreign-floor", type=int, default=5000)
    ap.add_argument("--other-words", default="")
    ap.add_argument("--exclude", action="append", default=[])
    args = ap.parse_args()
    other = set(args.other_words.split(",")) - {""}
    excluded = test_sentences(args.exclude)
    stats = collections.Counter()
    words = choose(count(args.corpora, args.lang, other, excluded, stats), args.lang, args.acronym_min)
    entries = sorted(((w, n, a) for w, (n, a) in words.items() if n >= args.min_count),
                     key=lambda e: (-e[1], e[0]))
    dropped = 0
    for path in args.foreign:
        foreign = ranks(path)
        kept = []
        for e in entries:
            r = foreign.get(e[0].lower())
            if (r and e[0] not in LANGS[args.lang]["not_foreign"]
                    and len(kept) + 1 > max(args.foreign_ratio * r, args.foreign_floor)):
                dropped += 1
            else:
                kept.append(e)
        entries = kept
    if len(entries) > args.top:
        # Words seen as often as the first one left out go too: no cut by spelling.
        last = entries[args.top][1]
        entries = [e for e in entries[:args.top] if e[1] > last]
    with gzip.open(args.scale, "rt", encoding="utf-8") as fh:
        # f=0 marks profanity (build-dict.py), not a frequency.
        scale = sorted((f for f in map(int, re.findall(r"\bf=(\d+)", fh.read())) if f), reverse=True)
    lines = [f"dictionary=main:{args.lang},locale={args.lang},"
             f"description={LANGS[args.lang]['description']},date=0,version=1\n"]
    for i, (word, _, acronym) in enumerate(entries):
        f = scale[min(i, len(scale) - 1)]
        flags = "abbreviation" if acronym else ""
        lines.append(f" word={word},f={f},flags={flags},originalFreq={f}\n")
    with open(args.out, "wb") as raw, gzip.GzipFile(fileobj=raw, mode="wb", filename="", mtime=0) as out:
        out.write("".join(lines).encode("utf-8"))
    print(f"{args.out}: {len(entries)} words (of {len(words)}; {dropped} foreign dropped); "
          f"the last seen {entries[-1][1]} times; {stats['sentences']} sentences, "
          f"{stats['other']} in the other language left out", file=sys.stderr)


if __name__ == "__main__":
    main()
