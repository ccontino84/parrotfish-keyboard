<!--
SPDX-FileCopyrightText: 2026 ccontino84
SPDX-License-Identifier: LGPL-2.1-or-later
-->

# Benchmarks

The suite and the front door (`tools/pf`) are in
[DEVELOPMENT.md](../../DEVELOPMENT.md), "Build and test". Here: faster runs,
failure causes, and the benchmarks run by hand.

Faster runs and sweeps:

- `pf suite` reuses a case whose fingerprint (the bench binary, with the
  engine linked in, and the contents of every file it reads: dictionaries,
  layout, texts, lists; its options and `--param`s) matches a stored run,
  and runs only the others: after a change to Italian data only the cases
  that load it run again; nothing changed, about 2 s. `--all` runs
  everything. Cases longer than an even share of the work are split by
  texts across the cores (`-k`, `-Z`, joined by the bench's `-J`: the same
  numbers); `--no-shard` doesn't.
- Decision settings (the parameters only `Engine::decide` reads:
  `isDecisionParam` in `engine/src/params.cpp`: the decision costs and thresholds, margins,
  `unknown*`, strength other than Strong) are replayed on the same searches:
  `pf suite --label L --replay changeCost=8 --replay
  unknownBase=11,changeCostShort=15` stores `L` and `L[SETTINGS]`
  for each, the same numbers as runs with `--param`, for about the time of
  one run.
- `pf sweep NAME "V1 V2 ..."`: replayed in one run if NAME is a decision
  parameter; otherwise two stages: every value on the first 300 texts of
  each case (`--quick N`; the test texts are random samples, so the first
  lines are one too), then the `--best K` (2) on the whole suite. Ranked by
  `--score` (default `-wer_after`: metrics averaged over the cases).
- `pf diff A B [CASES]`: the words whose outcome changed between two runs
  (fixed, wrong, left; correct words kept, changed), per case, with counts
  and examples (typed (meant: what A gave / what B gave)). `pf suite`
  keeps each sentence-bench case's words with a typo or a change
  (`sentence-bench -O`, about 0.8 MB a run, next to the run's file).

Why typos stay unfixed: `pf failures [CASES] [--param NAME=VALUE]` reruns
the suite's sentence-bench cases (default `^(typos|missp)-`) with `-C`
(each typo, misspelling and changed word with the engine's candidates and
`Result::reason`) and sorts every typo or misspelling not fixed, or fixed
to another word, by cause: (a) the target is in no loaded dictionary; (b)
it is not among the candidates; (c) a commoner word ranks first; (d) it
ranks first, but the "unknown word" hypothesis is its main rival (the
confidence falls short); (e) it ranks first and a rule keeps it out (the
reason: language not sure, another language's word, the confidence
thresholds against other candidates, digits, a capital after a word...);
(f) another word ranks first for other reasons (taps, context). Per case:
counts, the commonest target words of each cause with an example, the
changed correct words; then a table of causes per case.

Benchmarks:

```sh
build/tests/typo-bench -l data/layouts/phone-qwertz.layout -d build/data/de.pfd [-d build/data/en.pfd] \
    [-o tests/data/unknown-de.txt] [-n 1000] [-P gentleConfidence=0.7]
build/tests/lang-bench -d build/data/en.pfd -d build/data/it.pfd -d build/data/de.pfd [-P switchProb=0.01]
```

Running text, as on the phone (all languages, previous words as context):

```sh
build/tests/sentence-bench -l data/layouts/phone-qwerty.layout -t tests/data/tatoeba-en.txt \
    -d build/data/en.pfd -d build/data/it.pfd -d build/data/de.pfd [-P strength=2]
```

Words keep a final apostrophe only where the word with it is in a loaded
dictionary (Italian po'); closing quotes and possessives the dictionaries
don't have (boys') are typed without it (`tests/bench/typos.h`,
`typedWords`; `-E` prints the words as typed). Each sentence is a new text; `-m it` starts it leaning towards a language as
the plugin does (the last text's), `-B` adds the first word of a text and
2-letter words separately, `-F` types only the first words. `-R` makes
the typos real words (wad for was; for Strong, `-P strength=3`): the
`real word` row counts them fixed, the `clean` row the correct words
changed.

Closer to real typing (sentence-bench uses Normal, as the phone; wrong
keys go mostly sideways, 10% up or down):

```sh
build/tests/sentence-bench -l data/layouts/phone-qwerty.layout -t tests/data/sentences-en.txt -m en \
    -d build/data/en.pfd -d build/data/it.pfd -d build/data/de.pfd \
    -X -N 75 -o tests/data/unknown-en.txt [-S slips.log [-M]]
tools/eval/bench-sweep.sh changeCost "5 7 9" ...same arguments...
```

`-X` adds a missing space (`thisis`), the space typed as a key above the
spacebar (`thisbis`) and, with `-N 75` (a number row 75% tall), a top-row
letter typed as the digit above it (`h3llo`; a leading digit is typed as
it is, as the handler does). `-o` mixes in words no loaded dictionary knows
(names), which must stay as typed; with `-N`, `-o tests/data/alnum.txt`
does the same for codes with a digit (`mp3`, `ps4`). `-S` takes the slip
directions from a slips.log (one person's hands; `-M` mirrors them, as for
the other hand). `-T` adds taps that touched one key and lifted on its neighbour (shown
as the handler would; `-K` also gives the engine the other key, as the
phone does). `-L` adds the results by typed length (2, 3–4, 5+
letters), as used for the thresholds by length. The last line sums up, with the word error rate before and
after autocorrect; `bench-sweep.sh` prints it for each value of a parameter.

Vietnamese is typed as it is written unless `-a` says how: `telex`
(`vieetj`), `late` (the marks at the end of the word, `vietej`), `keys` (a
key for each letter, tones in Telex, `viêtj`), `no-tones` (`vieet`) or `bare`
(`viet`); "correct changed" then counts the words that Space doesn't make
the one meant (all but `late` in the suite: `typing-*-vi`).

Real misspellings, as people spell (recieve, propio, Vorraussetzung), not
slips of the finger:

```sh
build/tests/sentence-bench -l data/layouts/phone-qwerty.layout -t tests/data/sentences-en.txt -m en \
    -d build/data/en.pfd -d build/data/it.pfd -d build/data/de.pfd -N 75 -r 0 -W en-misspellings.tsv [-A]
```

`-W` reads a list (`misspelling<TAB>correct[<TAB>source<TAB>flags]`, `#`
comments; flag `accents-only` for citta, Strasse) and types the words of the
sentences that have one as one of them, as is: a share `-w` (1) of them, at
most `-c` (3) times each word. A two-word correction (alot for "a lot")
matches two words. `-A` types each pair once instead, after three words of
a sentence. The rows "misspelling" and "missp. accents" and the summary say
how many were fixed, changed to another word (wrong) or left. The lists
are not in the repo (licences); `tools/pf suite` runs the ones named in
`[misspellings]` as `missp-NAME`.

Next words and completions (the word-pair data):

```sh
build/tests/nextword-bench -l data/layouts/phone-qwerty.layout -t tests/data/tatoeba-en.txt -m en \
    -d build/data/en.pfd -d build/data/it.pfd -d build/data/de.pfd [-v]
BENCH=build/tests/nextword-bench tools/eval/bench-sweep.sh pairWeight "0.3 0.5 0.7" ...same arguments...
```

Before each word, with the line up to it as context, it counts the word
among the next-word suggestions (top 1, top 3; the first word of a line
apart) and the share of words no dictionary knows. Then it types each word
letter by letter, without typos, and picks it once it is among the first
three suggestions (one tap, with the space): the keystrokes saved (KSR) are
1 − taps / (letters + spaces). `-v` prints the words the top 3 missed.
Tatoeba's example names (Tom, Mary; `data/rules/supplement.stop`) have no
word pairs, so they and the words after them are mostly misses.

Mixed-language texts, for rules that concern other languages' words:
`tools/eval/mix-sentences.py insert tests/data/tatoeba-en.txt
tests/data/tatoeba-it.txt > mix.txt` puts one Italian word into each English
sentence (`switch`: an English sentence, then an Italian one); run
sentence-bench on it with `-m en -r 0 -v` and count the `changed` lines:
every one is a word of the other language changed by autocorrect.

`-P name=value` overrides any engine parameter (`EngineParams`,
`CorrectorParams`, `LanguageParams`); the defaults in the headers come from
these benchmarks.
