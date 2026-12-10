#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Word forms a wordlist lacks, from the word counts of a large corpus.

Usage: corpus-forms.py WORDS.tsv WORDLIST.combined.gz RULES_DIR LANG OUT
                       [--min-count N] [--short-min-count N]
                       [--other OTHER_WORDLIST.combined.gz]... [--other-freq F]

For languages with many forms per word (Finnish: a noun has hundreds),
whose AOSP list misses a large share of running text. WORDS.tsv comes from
corpus-ngrams.py over the Leipzig news corpora and ParlaMint (CC BY 4.0, as
OUT's header says). A form is added when:

1. it is seen at least N times (--min-count);
2. it is in neither the wordlist nor RULES_DIR/LANG.supplement, nor in
   RULES_DIR/supplement.stop;
3. it has 2+ letters, and words of 2 or 3 letters are seen at least
   --short-min-count times (abbreviations and name parts are short);
4. it is not a common word of another language (in an --other list with
   f >= --other-freq: English titles in news, `The`, `of`);
5. it is not a plainer spelling of a commoner word: the commonest word of
   the corpus spelled the same but for marks (ä, ö) has more of them
   (viela for vielä, hyva; säädä and räntä stay, they have the marks).

A form written with a capital in most places a sentence can't start is a
name and keeps its commonest spelling there (Britt-Marie, THL). Its frequency comes from a least-squares fit
of the wordlist's f on ln(count) over the words in both. OUT lists
`form<TAB>f<TAB>evidence` for build-dict.py, commonest first.
"""

import argparse
import gzip
import math
import sys
import unicodedata

CAPITAL_SHARE = 0.7
# build-dict.py's BASE_EXTRA without ø, æ, œ, which these lists never folded.
STROKE = {"ł": "l", "đ": "d"}


def fit(listed, counts):
    """(base, slope) of the least-squares line f = base + slope ln(count)
    over the words with both, and the number of those words."""
    pts = [(math.log(counts[w][0]), f) for w, f in listed.items() if f > 0 and counts.get(w, (0,))[0] >= 5]
    mx = sum(x for x, _ in pts) / len(pts)
    my = sum(y for _, y in pts) / len(pts)
    slope = sum((x - mx) * (y - my) for x, y in pts) / sum((x - mx) ** 2 for x, _ in pts)
    return my - slope * mx, slope, len(pts)


def fold(word):
    s = unicodedata.normalize("NFD", "".join(STROKE.get(c, c) for c in word.lower()))
    return "".join(c for c in s if unicodedata.category(c) != "Mn")


def marks(word):
    return sum(1 for a, b in zip(word.lower(), fold(word)) if a != b)


def read_wordlist(path):
    """{lowercase word: highest f} of an AOSP wordlist."""
    words = {}
    with gzip.open(path, "rt", encoding="utf-8") as fh:
        for line in fh:
            if line.startswith(" word="):
                fields = dict(kv.split("=", 1) for kv in line.strip().split(","))
                if fields.get("not_a_word") != "true":
                    w = fields["word"].lower()
                    words[w] = max(words.get(w, 0), int(fields["f"]))
    return words


def read_list(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return [l.split("#", 1)[0].strip() for l in fh if l.split("#", 1)[0].strip()]
    except FileNotFoundError:
        return []


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("words")
    ap.add_argument("wordlist")
    ap.add_argument("rules_dir")
    ap.add_argument("lang")
    ap.add_argument("out")
    ap.add_argument("--min-count", type=int, default=5)
    ap.add_argument("--short-min-count", type=int, default=200)
    ap.add_argument("--other", action="append", default=[])
    ap.add_argument("--other-freq", type=int, default=130)
    args = ap.parse_args()

    counts = {}
    with open(args.words, encoding="utf-8") as fh:
        for line in fh:
            w, c, inner, cap, spelling = line.rstrip("\n").split("\t")
            counts[w] = (int(c), int(inner), int(cap), spelling)
    listed = read_wordlist(args.wordlist)
    known = set(listed)
    known |= {l.split("\t")[0].lower() for l in read_list(f"{args.rules_dir}/{args.lang}.supplement")}
    known |= {w.lower() for w in read_list(f"{args.rules_dir}/supplement.stop")}
    foreign = set()
    for path in args.other:
        foreign |= {w for w, f in read_wordlist(path).items() if f >= args.other_freq}

    commonest = {}   # folded spelling: (count, word), over the corpus
    for w, (c, *_rest) in counts.items():
        k = fold(w)
        if k not in commonest or (c, w) > commonest[k]:
            commonest[k] = (c, w)

    base, slope, fitted = fit(listed, counts)
    added = []
    left_out = 0
    for w, (c, inner, cap, spelling) in counts.items():
        if c < args.min_count or w in known or len(w) < 2 or w.endswith("'"):
            continue
        if len(w) < 4 and c < args.short_min_count:
            continue
        top = commonest[fold(w)][1]
        if w in foreign or (top != w and marks(top) > marks(w)):
            left_out += 1
            continue
        form = spelling if inner and cap > CAPITAL_SHARE * inner and spelling else w
        added.append((form, max(1, min(254, round(base + slope * math.log(c)))), c))
    added.sort(key=lambda e: (-e[2], e[0]))

    with open(args.out, "w", encoding="utf-8") as fh:
        # The header of the written file, split so that reuse doesn't take it as this file's.
        fh.write("# SPDX-" "FileCopyrightText: Leipzig Corpora Collection, Universität Leipzig / InfAI; "
                 "ParlaMint contributors\n"
                 "# SPDX-" "License-Identifier: CC-BY-4.0\n"
                 "# Generated by tools/data/corpus-forms.py; review a sample when it changes.\n"
                 f"# Frequency fit: f = {base:.1f} + {slope:.2f} ln(count), {fitted} words.\n"
                 "# form\tf\tevidence (news and parliament count)\n")
        for form, f, c in added:
            fh.write(f"{form}\t{f}\tcorpus {c}\n")
    print(f"{args.out}: {len(added)} forms ({left_out} foreign words or plainer spellings left out); "
          f"fit f = {base:.1f} + {slope:.2f} ln(count)", file=sys.stderr)


if __name__ == "__main__":
    main()
