#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Word and word-pair counts from large corpus downloads.

Usage: corpus-ngrams.py OUT_DIR ARCHIVE... [--exclude TEST_FILE]...
                        [--other-words WORDS] [--speech-lang LANG] [--segment-lang LANG]
                        [--comma-below] [--old-tones]

Each ARCHIVE is a .tar.gz of the Leipzig Corpora Collection (its
*-sentences.txt, `id<TAB>sentence`) or of ParlaMint (its plain-text *.txt
files under a year folder, `id<TAB>speech`; with --segment-lang, its TEI
speech segments in that language instead: ParlaMint-ES-CT's Catalan ones).
Speeches are split into sentences, read as leipzig-wordlist.py reads them
(NFC, no stress marks, one kind of apostrophe; with --comma-below,
Romanian ş ţ as ș ț, the spelling of the AOSP list; with --old-tones,
Vietnamese hoà as hòa: vietnamese.py). Left out:
- a sentence seen before, digits aside (page text repeated with a date);
- a sentence of the test sets (--exclude);
- a sentence with many words of --other-words (comma-separated: the
  Swedish speeches of ParlaMint-FI);
- with --speech-lang (a language code: nb), a ParlaMint speech whose `Lang`
  in the archive's *-meta.tsv is another language (the Nynorsk speeches of
  ParlaMint-NO); the code's names come from the corpus's TEI root file;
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
out. With --speech-lang, also OUT_DIR/other-words.tsv (`word<TAB>count`)
of the speeches left out, counted the same way, for corpus-forms.py
--other-text. The same inputs give the same output, byte for byte.

Counting 51 million words takes about three minutes and 3 GB of memory;
the pair counts go to disk in sorted parts (OUT_DIR/parts, removed after).
"""

import argparse
import collections
import hashlib
import heapq
import io
import os
import re
import shutil
import sys
import tarfile

# python3 -I leaves this folder out of sys.path.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from corpustext import SENTENCE_END, TOKEN, archive_texts, normalise, test_sentences  # noqa: E402
import vietnamese  # noqa: E402

SPEAKER = re.compile(r"\[[^\]\[:]{1,80}:\s*")
RUN_TOGETHER = re.compile(r"[a-zäöåšž]{4}[A-ZÄÖÅŠŽ][a-zäöåšž]{3}")
CUT_SHORT = re.compile(r"-\s")
DIGITS = re.compile(r"\d+")
COMMA_BELOW = str.maketrans("şţŞŢ", "șțȘȚ")
PARLAMINT_ARCHIVE = re.compile(r"ParlaMint-")
# Pair counts kept in memory before a sorted part goes to disk (about 2 GB).
PART_PAIRS = 15_000_000


def other_speeches(path, lang):
    """The IDs of the ParlaMint speeches of the archive whose *-meta.tsv
    `Lang` is not one of the names the TEI root file gives code `lang`."""
    names, langs = set(), {}
    with tarfile.open(path, "r:gz") as tar:
        for member in tar:
            if not member.isfile():
                continue
            if re.search(r"\.TEI/ParlaMint-[A-Z-]+\.xml$", member.name):
                root = tar.extractfile(member).read().decode("utf-8", errors="replace")
                for tag in re.findall(r"<language [^>]*>[^<]*</language>", root):
                    if re.search(rf'ident="{re.escape(lang)}"', tag):
                        names.add(re.sub(r"<[^>]+>", "", tag).strip())
            elif member.name.endswith("-meta.tsv"):
                rows = io.TextIOWrapper(tar.extractfile(member), encoding="utf-8", errors="replace")
                head = next(rows).rstrip("\n").split("\t")
                i, j = head.index("ID"), head.index("Lang")
                for row in rows:
                    f = row.rstrip("\n").split("\t")
                    langs[f[i]] = f[j]
    if not names:
        sys.exit(f"corpus-ngrams.py: {path} names no language {lang!r}")
    return {s for s, name in langs.items() if name not in names}


def texts(path, segment_lang=None, fix=None):
    """archive_texts(), normalised; fix: a spelling change (--comma-below,
    --old-tones)."""
    for speech, line in archive_texts(path, segment_lang):
        s = normalise(line)
        yield speech, fix(s) if fix else s


def sentences(archives, excluded, other, stats, speech_lang=None, fix=None, other_speeches_only=False,
              segment_lang=None):
    """The sentences to count, each as its list of words (None where a
    word was left out); stats["other"] counts those in the other language.
    With speech_lang, the speeches in other languages are left out, or
    are the only ones read (other_speeches_only); with segment_lang, only
    the TEI segments in that language are read."""
    seen = set()
    for path in archives:
        skip = other_speeches(path, speech_lang) if speech_lang and PARLAMINT_ARCHIVE.match(os.path.basename(path)) \
            else frozenset()
        stats["other speeches"] += len(skip)
        for speech, text in texts(path, segment_lang, fix):
            if (speech in skip) != other_speeches_only:
                continue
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


def spill(pairs, parts_dir, parts):
    """Writes the pair counts to a sorted part file and empties them."""
    os.makedirs(parts_dir, exist_ok=True)
    path = os.path.join(parts_dir, f"{len(parts)}.tsv")
    with open(path, "w", encoding="utf-8") as fh:
        for p in sorted(pairs):
            fh.write(f"{p}\t{pairs[p]}\n")
    parts.append(path)
    pairs.clear()


def count(sentences, parts_dir):
    """(words, inner, capitalised, spellings, pair part files) of the sentences."""
    words, inner, capitalised, spellings, pairs = (collections.Counter() for _ in range(5))
    parts = []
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
        if len(pairs) > PART_PAIRS:
            spill(pairs, parts_dir, parts)
    spill(pairs, parts_dir, parts)
    return words, inner, capitalised, spellings, parts


def merged(parts):
    """(pair, count) over the sorted part files, each pair once, in order."""
    files = [open(p, encoding="utf-8") for p in parts]
    pair, total = None, 0
    for line in heapq.merge(*files, key=lambda l: l.split("\t", 1)[0]):
        p, c = line.rstrip("\n").split("\t")
        if p != pair:
            if pair is not None:
                yield pair, total
            pair, total = p, 0
        total += int(c)
    if pair is not None:
        yield pair, total
    for f in files:
        f.close()


def write(out_dir, words, inner, capitalised, spellings, parts):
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
        for p, c in merged(parts):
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
    ap.add_argument("--speech-lang")
    fixes = ap.add_mutually_exclusive_group()
    fixes.add_argument("--comma-below", action="store_true")
    fixes.add_argument("--old-tones", action="store_true")
    ap.add_argument("--segment-lang")
    args = ap.parse_args()

    excluded = test_sentences(args.exclude)
    fix = None
    if args.comma_below:
        fix = lambda s: s.translate(COMMA_BELOW)  # noqa: E731
    elif args.old_tones:
        fix = vietnamese.old_tones
    if fix:
        excluded = {fix(l) for l in excluded}
    other = set(args.other_words.split(",")) - {""}

    stats = collections.Counter()
    parts_dir = os.path.join(args.out_dir, "parts")
    counts = count(sentences(args.archives, excluded, other, stats, args.speech_lang, fix,
                             segment_lang=args.segment_lang), parts_dir)
    kept = write(args.out_dir, *counts)
    shutil.rmtree(parts_dir)
    if args.speech_lang:
        parlamint = [a for a in args.archives if PARLAMINT_ARCHIVE.match(os.path.basename(a))]
        left_out = collections.Counter(w.lower() for found in sentences(
            parlamint, excluded, other, collections.Counter(), args.speech_lang, fix, True) for w in found if w)
        with open(os.path.join(args.out_dir, "other-words.tsv"), "w", encoding="utf-8") as fh:
            for w, c in sorted(left_out.items(), key=lambda e: (-e[1], e[0])):
                fh.write(f"{w}\t{c}\n")
    print(f"{args.out_dir}: {stats['sentences']} sentences, {sum(counts[0].values())} words, "
          f"{len(counts[0])} different, {kept} pairs seen twice or more; "
          f"{stats['other']} sentences in the other language left out"
          + (f", {stats['other speeches']} speeches in other languages" if args.speech_lang else ""), file=sys.stderr)


if __name__ == "__main__":
    main()
