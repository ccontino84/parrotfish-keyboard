<!--
SPDX-FileCopyrightText: 2026 ccontino84
SPDX-License-Identifier: LGPL-2.1-or-later
-->

# Test data

`sentences-{en,it,de}.txt`: 2000 sentences each, drawn at random (seed
20261008) from the Mozilla Common Voice sentence files
(`github.com/common-voice/common-voice`, `server/data/<lang>/*.txt`, commit
`a28a4cbf9188dafac0cb266f90bc9938f8418564`; CC0-1.0). Only sentences of
6–25 words without digits or markup were kept. `DictionaryofForeignPhrases.txt`,
`countries-and-cities.txt` and `german-cities.txt` were skipped, because
they're lists of foreign words or names rather than running text.

Used by `tests/bench/lang-bench.cpp` to build mixed-language texts.

`tatoeba-{en,it,de}.txt`: 2000 sentences each of 4–20 words, drawn at
random (seed 20261008) from the Tatoeba per-language exports downloaded on
2026-10-08 (CC BY 2.0 FR). Everyday language, unlike the Common Voice
sentences. Used by `tests/bench/sentence-bench.cpp`.

The other languages (es, fr, pt, nl, sv, da, nb, ro; pt serves pt_BR and
pt_PT) were drawn the same way by `tools/data/sample-sentences.py` from Common
Voice commit `4c9c6a9c9b0561e029f1d65448edaf62947e12ec` and the Tatoeba
exports of 2026-10-26: at most 2000, and at most 5% of the sentences that
qualify, so small corpora keep enough for the word counts (sentences-nb
has 109, sentences-ro 673, tatoeba-nb 796). fi was drawn the same way on
2026-10-28, from the same Common Voice commit and the Tatoeba export of
that day (sentences-fi has 151):

```sh
tools/data/sample-sentences.py tests/data/sentences-es.txt ../corpora/cv/server/data/es/*.txt
tools/data/sample-sentences.py tests/data/tatoeba-es.txt ../corpora/spa_sentences.tsv.bz2 --min-words 4 --max-words 20
```

(Leave out the Common Voice files that `cvfiles` in
`tools/data/regenerate-lists.sh` skips.)

pl, cs, sl and hr were drawn the same way on 2026-11-10, from Common Voice
commit `b24381ce7136f2524a1128cb605b49111f79dbea` and the Tatoeba exports
of 2026-11-09. sl and hr have little text: sentences-sl has 93,
sentences-hr 41, tatoeba-sl 105 and tatoeba-hr 240, so their benchmarks
are rough.

ru, uk and el were drawn the same way on 2026-11-22, from the same Common
Voice commit and the Tatoeba exports of that day (sentences-el has 192,
tatoeba-el 1650; Common Voice's ru `singleword-benchmark.txt` left out).
bg was drawn the same way on 2026-12-12, from the same Common Voice commit
and the Tatoeba export of 2026-11-22 (sentences-bg has 1847, tatoeba-bg
1039; bg's Common Voice text is mostly older literature).
ca was drawn the same way on 2026-12-12, from the same Common Voice commit
and the Tatoeba export of that day (tatoeba-ca has 454: Tatoeba has little
Catalan); they are also left out of the Leipzig and ParlaMint counts.
vi was drawn the same way on 2026-12-22, from the same Common Voice commit
(its `sentence-collector.txt`) and the Tatoeba export of 2026-12-12, with
`--fix old-tones` (each tone in its old-style place, hòa: the keyboard's
spelling) and `--share 0.25` for sentences-vi (1013): its lists come from
news text, so the usual 5% would have left 202. tatoeba-vi has 1502.

sr_Latn and sr were drawn the same way on 2026-12-26, from the same Common
Voice commit and the Tatoeba export of that day, with `--fix latin` or
`--fix cyrillic` (Tatoeba has Serbian in both alphabets) and `--share 0.25`
for the sentences sets (216 each; tatoeba- 1850 each).

Both sets are left out of every word count (`--exclude` in
`tools/data/regenerate-lists.sh`), so the benchmarks don't test on data the
dictionaries were built from.

`alnum.txt`: tokens with one digit after a letter (mp3, ps4, h2o, win7),
written for the project. With a number row they are typed as one word;
`sentence-bench -N 75 -o tests/data/alnum.txt` checks that autocorrect
leaves them alone.

`telex.tsv`: letters typed and the syllable they spell in Telex (`-`: none),
written for the project. Both readers are tested with it: the engine's
(`engine/src/telex.cpp`) and the word lists' (`tools/data/vietnamese.py`).

`unknown-LANG.txt`: real words the dictionary lacks (names, rare words),
seen at least 5 times in Common Voice or Tatoeba (Danish and Bulgarian:
Tatoeba only, their Common Voice text is older literature), without spelling variants of
dictionary words. The suite inserts them typed correctly (`-o`): autocorrect
must leave them alone. Made by `tools/data/make-oov-list.py` from
`tools/data/regenerate-lists.sh`; kept here so every checkout benchmarks the
same words (CC BY 2.0 FR and CC0, like the sentences).
