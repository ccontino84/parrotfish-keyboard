#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Count which words follow which, for the starting next-word data.

Usage: count-pairs.py OUT.tsv.gz WORDLIST.combined.gz SUPPLEMENT RULES_DIR FILE...
                      [--prev N] [--next K] [--min-count C] [--exclude TEST_FILE]...
                      [--respellings RESPELLINGS] [--forms FORMS] [--names LANG.stop]
                      [--old-tones]

FILE is plain text (one sentence per line) or a Tatoeba export, as for
count-words.py. Words are compared in lowercase. For the N most frequent
words, OUT keeps the K most frequent next words that are in the wordlist
or the supplement (with the current spellings of RESPELLINGS, not the
old ones), as `prev<TAB>next<TAB>count`. Next words are written in
their most frequent spelling inside sentences (German `Dank`). `<s>` is
the start of a sentence, `<any>` the overall most frequent words (a fallback), a line
`prev<TAB>*<TAB>total` gives the number of all continuations of `prev` and
`prev<TAB>+<TAB>types` the number of different words that follow it (how
much the kept next words say: Witten-Bell).
Names in RULES_DIR/supplement.stop (corpus example names) are left out,
and so are the capitalised uses of those in --names (LANG.stop: Tatoeba's
Том, while том stays a word); a pair doesn't cross one.
--forms adds the words of a LANG.forms file to the known words (pl, whose
forms come from a lexicon and are common in the bigrams). --old-tones reads
Vietnamese FILEs NFC with hoà as hòa (vietnamese.py).

--bigrams FILE adds word pairs counted elsewhere (`w1 w2<TAB>texts<TAB>count`,
lowercased, as the Kres corpus n-grams of Slovenian; pairs seen in one
text only are left out), and --corpus-weight W multiplies the counts of
FILE... first: sl adds Kres's 100 million words to its 40,000 of Common
Voice and Tatoeba, weighted 300 (chosen on the benchmarks: the chat-like
corpora keep a tenth of the weight); pl adds the NKJP n-grams, weighted
100 with --min-count 100 (the gains on new text without losses on the test
corpora, at half the size); fi adds news and parliament pairs
(corpus-ngrams.py), weighted 100 with --min-count 30 (chosen the same way). Words seen only in the bigrams take
their spelling from the wordlist.
"""

import argparse
import collections
import os
import sys

# python3 -I leaves this folder out of sys.path.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from corpustext import (  # noqa: E402
    APOSTROPHES, SENTENCE_END, TOKEN, lines, read_list, test_sentences, wordlist_entries, write_gz)
import vietnamese  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("wordlist")
    ap.add_argument("supplement")
    ap.add_argument("rules_dir")
    ap.add_argument("files", nargs="+")
    ap.add_argument("--prev", type=int, default=20000)
    ap.add_argument("--next", type=int, default=64)
    ap.add_argument("--min-count", type=int, default=2)
    ap.add_argument("--exclude", action="append", default=[])
    ap.add_argument("--respellings", help="LANG.respellings of find-respellings.py")
    ap.add_argument("--bigrams", help="pairs counted elsewhere: `w1 w2<TAB>texts<TAB>count`")
    ap.add_argument("--corpus-weight", type=float, default=1.0)
    ap.add_argument("--forms", help="LANG.forms whose words count as known")
    ap.add_argument("--names", help="LANG.stop: names whose capitalised uses are left out")
    ap.add_argument("--old-tones", action="store_true")
    args = ap.parse_args()
    fix = vietnamese.old_tones if args.old_tones else (lambda s: s)

    known = set()
    listed = {}   # the wordlist's spelling of each word
    for e in wordlist_entries(args.wordlist):
        if not e["not_a_word"] and e["f"] > 0:
            known.add(e["word"].lower())
            listed.setdefault(e["word"].lower(), e["word"])
    for line in read_list(args.supplement) + (read_list(args.forms) if args.forms else []):
        known.add(line.split("\t")[0].lower())
    # Current spellings in, old ones out (find-respellings.py, as build-dict.py).
    for line in read_list(args.respellings) if args.respellings else []:
        old, new, kind = line.split("\t")[:3]
        known.add(new.lower())
        if kind == "old":
            known.discard(old.lower())
    stop = {w.lower() for w in read_list(f"{args.rules_dir}/supplement.stop")}
    known -= stop
    names = {w.lower() for w in read_list(args.names)} if args.names else set()

    excluded = {fix(l) for l in test_sentences(args.exclude)}

    unigram = collections.Counter()
    cased = collections.Counter()   # spellings not at a sentence start
    pairs = collections.defaultdict(collections.Counter)
    totals = collections.Counter()   # continuations of each word, all kept or not
    types = collections.Counter()    # different continuations in the bigrams
    weight = args.corpus_weight
    for path in args.files:
        for line in lines(path):
            line = fix(line)
            if line.strip() in excluded:
                continue
            for sentence in SENTENCE_END.split(line.translate(APOSTROPHES)):
                prev = "<s>"
                for t in TOKEN.findall(sentence):
                    w = t.lower()
                    if w in names and t != w:
                        prev = None
                        continue
                    unigram[w] += weight
                    if prev != "<s>":
                        cased[t] += 1
                    if prev is not None:
                        pairs[prev][w] += weight
                        totals[prev] += weight
                    prev = w
    if args.bigrams:
        with open(args.bigrams, encoding="utf-8") as fh:
            next(fh)   # the header
            for line in fh:
                gram, texts, count = line.rstrip("\n").split("\t")
                if int(texts) < 2:
                    continue
                prev, _, w = gram.partition(" ")
                count = int(count)
                unigram[prev] += count
                totals[prev] += count
                types[prev] += 1
                if prev in known and w in known:
                    pairs[prev][w] += count

    spelling = dict(listed) if args.bigrams else {}
    for t, c in cased.items():
        k = t.lower()
        if k not in spelling or c > cased[spelling[k]]:
            spelling[k] = t

    keep_prev = ["<s>"] + [w for w, _ in unigram.most_common() if w in known][:args.prev]
    out = [f"<any>\t*\t{int(sum(unigram.values()))}\n"]
    for w, c in [(w, c) for w, c in unigram.most_common(200) if w in known][:args.next * 2]:
        out.append(f"<any>\t{spelling.get(w, w)}\t{int(c)}\n")
    for prev in keep_prev:
        nexts = pairs.get(prev)
        if not nexts:
            continue
        chosen = [(w, c) for w, c in nexts.most_common(args.next * 4)
                  if w in known and c >= args.min_count][:args.next]
        if not chosen:
            continue
        out.append(f"{prev}\t*\t{int(totals[prev])}\n")
        out.append(f"{prev}\t+\t{max(len(nexts), types[prev])}\n")
        for w, c in chosen:
            out.append(f"{prev}\t{spelling.get(w, w)}\t{int(c)}\n")
    write_gz(args.out, "".join(out))


if __name__ == "__main__":
    main()
