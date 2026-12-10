#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Word and word-pair counts from large corpus downloads.

Usage: corpus-ngrams.py OUT_DIR ARCHIVE... [--exclude TEST_FILE]...
                        [--other-words WORDS]

Each ARCHIVE is a .tar.gz of the Leipzig Corpora Collection (its
*-sentences.txt, `id<TAB>sentence`) or of ParlaMint (its plain-text *.txt
files under a year folder, `id<TAB>speech`). Speeches are split into
sentences, read as leipzig-wordlist.py reads them (NFC, no stress marks,
one kind of apostrophe). Left out:
- a sentence seen before, digits aside (page text repeated with a date);
- a sentence of the test sets (--exclude);
- a sentence with many words of --other-words (comma-separated: the
  Swedish speeches of ParlaMint-FI);
- a sentence with page text run together (SanomatKirjautuminen);
- the first part of a compound cut short before `ja` (sosiaali- ja
  terveysala): not a word of its own;
- the speaker's name before an interjection.

Writes OUT_DIR/words.tsv (`word<TAB>count<TAB>inner<TAB>inner_capitalised
<TAB>spelling`, by lowercase word: all occurrences, those not at a sentence
start, those of them with a capital, and its commonest spelling with
capitals there, if any: Britt-Marie, THL) and OUT_DIR/pairs.tsv
(`w1 w2<TAB>texts<TAB>count` with a header line, as read by count-pairs.py
--bigrams; pairs seen once are left out and `texts` repeats the count, no
text counts being kept). A pair doesn't cross a sentence end or a word left
out. The same inputs give the same output, byte for byte.

Counting 51 million words takes about three minutes and 6 GB of memory.
"""

import argparse
import collections
import hashlib
import io
import os
import re
import sys
import tarfile
import unicodedata

TOKEN = re.compile(r"[^\W\d_]+(?:['\-][^\W\d_]+)*'?")
SENTENCE_END = re.compile(r"[.!?…]+[\"'»”)\]]*\s+(?=\S)")
SPEAKER = re.compile(r"\[[^\]\[:]{1,80}:\s*")
SUBST = str.maketrans({"’": "'", "ʼ": "'", "‘": "'", "`": "'", "‐": "-", "‑": "-"})
RUN_TOGETHER = re.compile(r"[a-zäöåšž]{4}[A-ZÄÖÅŠŽ][a-zäöåšž]{3}")
CUT_SHORT = re.compile(r"-\s")
DIGITS = re.compile(r"\d+")


def texts(path):
    """The text field of each line of the archive's text files, NFC,
    without stress marks."""
    with tarfile.open(path, "r:gz") as tar:
        for member in tar:
            name = member.name
            leipzig = name.endswith("-sentences.txt")
            parlamint = name.endswith(".txt") and re.search(r"/\d{4}/[^/]+$", name)
            if not member.isfile() or not (leipzig or parlamint):
                continue
            for raw in io.TextIOWrapper(tar.extractfile(member), encoding="utf-8", errors="replace"):
                s = unicodedata.normalize("NFC", raw.rstrip("\n").split("\t")[-1].translate(SUBST))
                if not s.isascii():
                    s = "".join(c for c in s if unicodedata.category(c) != "Mn")
                yield s


def sentences(archives, excluded, other, stats):
    """The sentences to count, each as its list of words (None where a
    word was left out); stats["other"] counts those in the other language."""
    seen = set()
    for path in archives:
        for text in texts(path):
            for sentence in SENTENCE_END.split(SPEAKER.sub("[", text)):
                sentence = sentence.strip()
                if not sentence or sentence in excluded or RUN_TOGETHER.search(sentence):
                    continue
                key = hashlib.blake2b(DIGITS.sub("", sentence).encode(), digest_size=8).digest()
                if key in seen:
                    continue
                seen.add(key)
                words = [None if CUT_SHORT.match(sentence, m.end()) else m.group()
                         for m in TOKEN.finditer(sentence)]
                foreign = sum(w is not None and w.lower() in other for w in words)
                if other and foreign >= max(2, 0.15 * len(words)):
                    stats["other"] += 1
                    continue
                stats["sentences"] += 1
                yield words


def count(sentences):
    """(words, inner, capitalised, spellings, pairs) counters."""
    words, inner, capitalised, spellings, pairs = (collections.Counter() for _ in range(5))
    for found in sentences:
        prev = None
        for i, t in enumerate(found):
            if t is None:
                prev = None
                continue
            w = sys.intern(t.lower())
            words[w] += 1
            if i > 0:
                inner[w] += 1
                if t[0].isupper():
                    capitalised[w] += 1
                if t != w:
                    spellings[t] += 1
            if prev is not None:
                pairs[prev + " " + w] += 1
            prev = w
    return words, inner, capitalised, spellings, pairs


def write(out_dir, words, inner, capitalised, spellings, pairs):
    """Writes words.tsv and pairs.tsv; returns the number of pairs kept."""
    best = {}
    for t, c in spellings.items():
        k = t.lower()
        if k not in best or (c, t) > (spellings[best[k]], best[k]):
            best[k] = t
    os.makedirs(out_dir, exist_ok=True)
    with open(os.path.join(out_dir, "words.tsv"), "w", encoding="utf-8") as fh:
        for w, c in sorted(words.items(), key=lambda e: (-e[1], e[0])):
            fh.write(f"{w}\t{c}\t{inner[w]}\t{capitalised[w]}\t{best.get(w, '')}\n")
    kept = 0
    with open(os.path.join(out_dir, "pairs.tsv"), "w", encoding="utf-8") as fh:
        fh.write("pair\ttexts\tcount\n")
        for p, c in sorted(pairs.items()):
            if c >= 2:
                fh.write(f"{p}\t{c}\t{c}\n")
                kept += 1
    return kept


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out_dir")
    ap.add_argument("archives", nargs="+")
    ap.add_argument("--exclude", action="append", default=[])
    ap.add_argument("--other-words", default="")
    args = ap.parse_args()

    excluded = set()
    for path in args.exclude:
        with open(path, encoding="utf-8") as fh:
            excluded.update(l.strip() for l in fh if l.strip() and not l.startswith("#"))
    other = set(args.other_words.split(",")) - {""}

    stats = collections.Counter()
    counts = count(sentences(args.archives, excluded, other, stats))
    kept = write(args.out_dir, *counts)
    print(f"{args.out_dir}: {stats['sentences']} sentences, {sum(counts[0].values())} words, "
          f"{len(counts[0])} different, {kept} pairs seen twice or more; "
          f"{stats['other']} sentences in the other language left out", file=sys.stderr)


if __name__ == "__main__":
    main()
