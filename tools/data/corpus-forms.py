#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Word forms a wordlist lacks, from the word counts of a large corpus.

Usage: corpus-forms.py WORDS.tsv WORDLIST.combined.gz RULES_DIR LANG OUT
                       [--min-count N] [--short-min-count N]
                       [--other OTHER_WORDLIST.combined.gz]... [--other-freq F]
                       [--acronym-min N] [--no-stretched]
                       [--other-text WORDS.tsv] [--other-ratio R]

For languages with many forms per word (Finnish: a noun has hundreds),
whose wordlist misses a large share of running text. WORDS.tsv comes from
corpus-ngrams.py over the Leipzig news corpora and ParlaMint (CC BY 4.0, as
OUT's header says). A form is added when:

1. it is seen at least N times (--min-count);
2. its letters are those of `letters` in RULES_DIR/LANG.rules, if set (as
   build-dict.py reads them; Latin words in Cyrillic text);
3. it is in neither the wordlist nor RULES_DIR/LANG.supplement, nor in
   RULES_DIR/supplement.stop;
4. it has 2+ letters, and words of 2 or 3 letters are seen at least
   --short-min-count times (abbreviations and name parts are short);
5. it is not a common word of another language (in an --other list with
   f >= --other-freq: English titles in news, `The`, `of`);
6. kept in capitals (an acronym, below), it is seen at least
   --acronym-min times (default 0: any);
7. it is not a plainer spelling of a commoner word: the commonest word of
   the corpus spelled the same but for marks (ä, ö) has more of them
   (viela for vielä, hyva; säädä and räntä stay, they have the marks);
   the letters of `own-letters` in RULES_DIR/LANG.rules are not marks;
8. it is not an old spelling: no `respell` rule of RULES_DIR/LANG.rules
   (find-respellings.py) turns it into a known word (Romanian rîu for râu);
9. with --other-text (the other-words.tsv of corpus-ngrams.py: the Nynorsk
   speeches of ParlaMint-NO), it is not R times (--other-ratio) more common
   there than in WORDS.tsv, relative to each text's size (Nynorsk ikkje in
   Bokmål news);
10. with --no-stretched, unless kept in capitals, it has no letter three
   times in a row (sooo; not for languages that write some: Greek αντιιικός).

A form written with a capital in most places a sentence can't start is a
name and keeps its commonest spelling there (Britt-Marie, THL). Its frequency comes from a least-squares fit
of the wordlist's f on ln(count) over the words in both. OUT lists
`form<TAB>f<TAB>evidence` for build-dict.py, commonest first.
"""

import argparse
import math
import os
import sys

# python3 -I leaves this folder out of sys.path.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from corpustext import (  # noqa: E402
    STRETCHED, accents, fit_line, in_lowercase, letters_setting, own_letters, read_list, read_rules, read_wordlist, respell_rules, strip_accents)

CAPITAL_SHARE = 0.7


def fit(listed, counts):
    """(base, slope) of the least-squares line f = base + slope ln(count)
    over the words with both, and the number of those words."""
    pts = [(math.log(counts[w][0]), f) for w, f in listed.items() if f > 0 and counts.get(w, (0,))[0] >= 5]
    return *fit_line(pts), len(pts)


def read_other_text(path):
    """{word: count} of a `word<TAB>count` file, and the total."""
    counts = {}
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            w, c = line.rstrip("\n").split("\t")[:2]
            counts[w] = int(c)
    return counts, sum(counts.values())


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
    ap.add_argument("--acronym-min", type=int, default=0)
    ap.add_argument("--no-stretched", action="store_true")
    ap.add_argument("--other-text")
    ap.add_argument("--other-ratio", type=float, default=3.0)
    args = ap.parse_args()

    counts = {}
    with open(args.words, encoding="utf-8") as fh:
        for line in fh:
            w, c, inner, cap, spelling = line.rstrip("\n").split("\t")
            counts[w] = (int(c), int(inner), int(cap), spelling)
    listed = in_lowercase(read_wordlist(args.wordlist))
    known = set(listed)
    known |= {l.split("\t")[0].lower() for l in read_list(f"{args.rules_dir}/{args.lang}.supplement")}
    known |= {w.lower() for w in read_list(f"{args.rules_dir}/supplement.stop")}
    foreign = set()
    for path in args.other:
        foreign |= {w for w, f in in_lowercase(read_wordlist(path)).items() if f >= args.other_freq}

    rules = read_rules(args.rules_dir, args.lang)
    own = own_letters(rules)
    letters = letters_setting(rules, "letters")
    commonest = {}   # folded spelling: (count, word), over the corpus
    for w, (c, *_rest) in counts.items():
        k = strip_accents(w, own)
        if k not in commonest or (c, w) > commonest[k]:
            commonest[k] = (c, w)

    # The old spellings out of use.
    old = [(p, r) for p, r, flags in respell_rules(rules) if "both" not in flags]
    other_text, other_total = read_other_text(args.other_text) if args.other_text else ({}, 0)
    total = sum(c for c, *_rest in counts.values())

    def unwanted(w, c):
        """Rules 5, 7-9: another language's word, a plainer or an old spelling."""
        top = commonest[strip_accents(w, own)][1]
        return (w in foreign or (top != w and accents(top, own) > accents(w, own))
                or any(p.sub(r, w) in known for p, r in old)
                or bool(other_total) and other_text.get(w, 0) / other_total > args.other_ratio * c / total)

    base, slope, fitted = fit(listed, counts)
    added = []
    left_out = 0
    for w, (c, inner, cap, spelling) in counts.items():
        if c < args.min_count or w in known or len(w) < 2 or w.endswith("'"):
            continue
        if letters is not None and not all(ch in letters for ch in w if ch.isalpha()):
            continue
        if len(w) < 4 and c < args.short_min_count:
            continue
        if unwanted(w, c):
            left_out += 1
            continue
        form = spelling if inner and cap > CAPITAL_SHARE * inner and spelling else w
        acronym = form.isupper() and len(form) > 1
        if (acronym and c < args.acronym_min) or (args.no_stretched and not acronym and STRETCHED.search(w)):
            left_out += 1
            continue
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
    print(f"{args.out}: {len(added)} forms ({left_out} foreign words, plainer or old spellings, rare acronyms or stretched words left out); "
          f"fit f = {base:.1f} + {slope:.2f} ln(count)", file=sys.stderr)


if __name__ == "__main__":
    main()
