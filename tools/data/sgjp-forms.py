#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Polish word forms the AOSP list lacks, from the SGJP inflection data.

Usage: sgjp-forms.py SGJP.tab.gz NKJP_WORDS.tsv WORDLIST.combined.gz SUPPLEMENT OUT
                     [--min-count N]

The AOSP Polish list misses many inflected forms (first and second person,
rarer cases: głosowaliśmy, wyjrzeć), which then look like typos. SGJP
(Morfeusz 2's dictionary data, BSD-2-Clause) lists every form of its
words; NKJP_WORDS.tsv holds word counts of the National Corpus of Polish
(nkjp-ngrams.py). A form is added when:

1. it is in SGJP, of letters only (inner ' or -), 2+ letters, not an
   abbreviation, not marked archaic, dialectal, vulgar or incorrect, and
   not a Roman numeral;
2. it is in neither the wordlist nor SUPPLEMENT;
3. NKJP has it at least N times (--min-count);
4. it is not a plainer spelling of a commoner word (the surname Bedzie
   next to będzie: typed, it would stand instead of getting its accents).

Its frequency comes from a least-squares fit of the wordlist's f on
ln(NKJP count) over the words in both. OUT lists `form<TAB>f<TAB>evidence`
for build-dict.py, commonest first.
"""

import argparse
import gzip
import math
import re
import sys
import unicodedata

WORD = re.compile(r"[^\W\d_]+(?:['\-][^\W\d_]+)*")
SKIPPED = ("daw.", "arch.", "gwar.", "wulg.", "niepopr.")
# build-dict.py's BASE_EXTRA without ø, æ, œ, which these lists never folded.
STROKE = {"ł": "l", "đ": "d"}


def fold(word):
    s = unicodedata.normalize("NFD", "".join(STROKE.get(c, c) for c in word.lower()))
    return "".join(c for c in s if unicodedata.category(c) != "Mn")


def accented_letters(word):
    """The letters fold() changes, ł included."""
    return sum(1 for a, b in zip(word.lower(), fold(word)) if a != b)


def fit(listed, counts):
    """(base, slope) of the least-squares line f = base + slope ln(count)
    over the words with both, and the number of those words."""
    pts = [(math.log(counts[w]), f) for w, f in listed.items() if f > 0 and counts.get(w, 0) >= 5]
    mx = sum(x for x, _ in pts) / len(pts)
    my = sum(y for _, y in pts) / len(pts)
    slope = sum((x - mx) * (y - my) for x, y in pts) / sum((x - mx) ** 2 for x, _ in pts)
    return my - slope * mx, slope, len(pts)


def plainer(added, listed, counts):
    """The added forms whose commonest accent variant (in NKJP) has more
    accented letters: plainer spellings of a commoner word."""
    commonest = {}
    for key in list(listed) + [form.lower() for form, _, _ in added]:
        k, c = fold(key), counts.get(key, 0)
        if k not in commonest or c > commonest[k][1]:
            commonest[k] = (key, c)
    out = set()
    for e in added:
        top = commonest[fold(e[0])][0]
        if top != e[0].lower() and accented_letters(top) > accented_letters(e[0]):
            out.add(e)
    return out


def read_sgjp(path):
    """{lowercase form: spelling} of the usable forms (lowercase preferred)."""
    forms = {}
    with gzip.open(path, "rt", encoding="utf-8") as fh:
        in_header = False
        for line in fh:
            if line.startswith("#<COPYRIGHT>"):
                in_header = True
            if in_header or line.startswith("#"):
                in_header = in_header and not line.startswith("#</COPYRIGHT>")
                continue
            parts = line.rstrip("\n").split("\t")
            form = parts[0]
            if len(parts) < 3 or len(form) < 2 or not WORD.fullmatch(form):
                continue
            key = form.lower()
            if parts[2].startswith("brev") or (len(parts) > 4 and any(q in parts[4] for q in SKIPPED)):
                continue
            if key not in forms or form == key:
                forms[key] = form
    return forms


def read_wordlist(path):
    words = {}
    with gzip.open(path, "rt", encoding="utf-8") as fh:
        for line in fh:
            if line.startswith(" word="):
                fields = dict(kv.split("=", 1) for kv in line.strip().split(","))
                if fields.get("not_a_word") != "true":
                    w = fields["word"].lower()
                    words[w] = max(words.get(w, 0), int(fields["f"]))
    return words


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sgjp")
    ap.add_argument("nkjp_words")
    ap.add_argument("wordlist")
    ap.add_argument("supplement")
    ap.add_argument("out")
    ap.add_argument("--min-count", type=int, default=20)
    args = ap.parse_args()

    forms = read_sgjp(args.sgjp)
    counts = {}
    with open(args.nkjp_words, encoding="utf-8") as fh:
        for line in fh:
            w, c = line.rstrip("\n").split("\t")
            counts[w] = int(c)
    listed = read_wordlist(args.wordlist)
    supplement = set()
    with open(args.supplement, encoding="utf-8") as fh:
        for line in fh:
            line = line.split("#", 1)[0].strip()
            if line:
                supplement.add(line.split("\t")[0].lower())

    base, slope, fitted = fit(listed, counts)

    added = []
    for key, form in forms.items():
        c = counts.get(key, 0)
        if key in listed or key in supplement or c < args.min_count or re.fullmatch("[ivxlcdm]+", key):
            continue
        added.append((form, max(1, min(254, round(base + slope * math.log(c)))), c))
    left_out = plainer(added, listed, counts)
    added = sorted(set(added) - left_out, key=lambda e: (-e[2], e[0]))

    with open(args.out, "w", encoding="utf-8") as fh:
        # The header of the written file, split so that reuse doesn't take it as this file's.
        fh.write("# SPDX-" "FileCopyrightText: 2007-2026 Marcin Woliński, Zbigniew Bronk, Włodzimierz Gruszczyński, "
                 "Witold Kieraś, Zygmunt Saloni, Danuta Skowrońska, Robert Wołosz (SGJP)\n"
                 "# SPDX-" "FileCopyrightText: Instytut Podstaw Informatyki PAN (NKJP n-grams)\n"
                 "# SPDX-" "License-Identifier: BSD-2-Clause AND CC-BY-4.0\n"
                 "# Generated by tools/data/sgjp-forms.py; review a sample when it changes.\n"
                 f"# Frequency fit: f = {base:.1f} + {slope:.2f} ln(NKJP count), {fitted} words.\n"
                 "# form\tf\tevidence (NKJP count)\n")
        for form, f, c in added:
            fh.write(f"{form}\t{f}\tnkjp {c}\n")
    print(f"{args.out}: {len(added)} forms ({len(left_out)} plainer spellings left out); "
          f"fit f = {base:.1f} + {slope:.2f} ln(count)", file=sys.stderr)


if __name__ == "__main__":
    main()
