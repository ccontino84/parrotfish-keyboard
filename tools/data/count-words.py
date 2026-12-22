#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Count word tokens in sentence files.

Usage: count-words.py OUT.tsv FILE... [--exclude TEST_FILE]... [--old-tones]

FILE is plain text (one sentence per line), or a Tatoeba export
(`id<TAB>lang<TAB>sentence`, optionally .bz2). Typographic apostrophes are
normalised to '. A trailing apostrophe stays part of the token, so the
Italian `perche'` is not counted as `perche`. With --old-tones,
Vietnamese text is read NFC with hoà as hòa (vietnamese.py).

OUT has one line per lowercase word:
`word<TAB>count<TAB>cased<TAB>cased_count<TAB>inner_count`, where `cased` is
the most frequent spelling not at the start of a sentence, `cased_count`
its count there, and `inner_count` all occurrences not at the start.
"""

import argparse
import collections
import os
import sys

# python3 -I leaves this folder out of sys.path.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from corpustext import APOSTROPHES, TOKEN, lines, test_sentences  # noqa: E402
import vietnamese  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("files", nargs="+")
    ap.add_argument("--exclude", action="append", default=[])
    ap.add_argument("--old-tones", action="store_true")
    args = ap.parse_args()
    out, files = args.out, args.files
    fix = vietnamese.old_tones if args.old_tones else (lambda s: s)
    excluded = {fix(l) for l in test_sentences(args.exclude)}
    total = collections.Counter()
    cased = collections.Counter()
    for path in files:
        for line in lines(path):
            line = fix(line)
            if line.strip() in excluded:
                continue
            for i, t in enumerate(TOKEN.findall(line.translate(APOSTROPHES))):
                total[t.lower()] += 1
                if i > 0:
                    cased[t] += 1
    best = {}
    inner = collections.Counter()
    for t, c in cased.items():
        k = t.lower()
        inner[k] += c
        if k not in best or c > cased[best[k]]:
            best[k] = t
    with open(out, "w", encoding="utf-8") as fh:
        for w, c in total.most_common():
            b = best.get(w, w)
            fh.write(f"{w}\t{c}\t{b}\t{cased.get(b, 0)}\t{inner[w]}\n")
    print(f"{out}: {len(total)} types, {sum(total.values())} tokens")


if __name__ == "__main__":
    main()
