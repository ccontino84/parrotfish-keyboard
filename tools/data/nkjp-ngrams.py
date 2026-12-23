#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Word and word-pair counts from the NKJP n-grams.

Usage: nkjp-ngrams.py DIR

DIR holds 1grams.gz and 2grams.gz of the n-grams of the balanced National
Corpus of Polish (zil.ipipan.waw.pl/NKJPNGrams, CC BY): `count tokens`
lines, lowercase, with punctuation attached to the tokens (`się,`,
`roku.`). Writes DIR/words.tsv (`word<TAB>count`, for sgjp-forms.py) and
DIR/pairs.tsv (`w1 w2<TAB>texts<TAB>count` with a header line, as the Kres
n-grams read by count-pairs.py --bigrams). Leading and trailing punctuation
is stripped, tokens that are not words are dropped, and so is a pair whose
first token ends a sentence. NKJP gives no text counts: pairs seen once are
left out and `texts` repeats the count.
"""

import collections
import gzip
import os
import re
import sys

# python3 -I leaves this folder out of sys.path.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from corpustext import WORD  # noqa: E402

EDGE = re.compile(r"^[\W_]*(.*?)([\W_]*)$")
SENTENCE_END = re.compile(r"[.!?…]")


def clean(token):
    """(the word or None, whether the token ends a sentence)"""
    word, trail = EDGE.match(token.replace("’", "'")).groups()
    return (word if WORD.fullmatch(word) else None), bool(SENTENCE_END.search(trail))


def ngrams(path, n):
    with gzip.open(path, "rt", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            parts = line.split()
            if len(parts) == n + 1:
                yield int(parts[0]), parts[1:]


def main():
    d = sys.argv[1]
    words = collections.Counter()
    for count, (token,) in ngrams(f"{d}/1grams.gz", 1):
        w, _ = clean(token)
        if w:
            words[w] += count
    with open(f"{d}/words.tsv", "w", encoding="utf-8") as fh:
        for w, c in words.most_common():
            fh.write(f"{w}\t{c}\n")

    pairs = collections.Counter()
    for count, (first, second) in ngrams(f"{d}/2grams.gz", 2):
        if count < 2:
            continue
        w1, end = clean(first)
        w2, _ = clean(second)
        if w1 and w2 and not end:
            pairs[f"{w1} {w2}"] += count
    with open(f"{d}/pairs.tsv", "w", encoding="utf-8") as fh:
        fh.write("pair\ttexts\tcount\n")
        for p, c in sorted(pairs.items()):
            fh.write(f"{p}\t{c}\t{c}\n")
    print(f"{d}: {len(words)} words, {len(pairs)} pairs", file=sys.stderr)


if __name__ == "__main__":
    main()
