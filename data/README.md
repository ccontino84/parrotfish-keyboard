<!--
SPDX-FileCopyrightText: 2026 ccontino84
SPDX-License-Identifier: LGPL-2.1-or-later
-->

# Dictionary data

Sources (THIRD-PARTY.md has their licences):

| Source | Taken from | Version |
|---|---|---|
| AOSP LatinIME wordlists (en_US, it, de; es, fr, pt_BR, pt_PT, nl, sv, da, nb, ro; fi; pl, cs, hr; ru, el; sr) | `android.googlesource.com/platform/packages/inputmethods/LatinIME`, `dictionaries/` | commit `127336e9f29d69607eab55982324b210279ae8c5` (fetched 2026-10-08, the second group 2026-10-26, fi 2026-10-28, pl, cs and hr 2026-11-10, ru and el 2026-11-22, sr 2026-12-26; list versions 44–54, from 2014) |
| Leipzig Corpora Collection (the uk wordlist, `data/leipzig/`, CC BY; `tools/data/leipzig-wordlist.py`; AOSP has no uk list) | `downloads.wortschatz-leipzig.de/corpora/`: `ukr_news_{2020,2022,2023,2024}_1M`, `ukr_newscrawl_2011_1M` (`tar.gz`), with the Russian AOSP list as `--foreign` and frequency scale | fetched 2026-11-22 (ukr_news_2024 built 2025-02-13) |
| Leipzig Corpora Collection and ParlaMint-BG (the bg wordlist, `data/leipzig/`, the forms `data/rules/bg.forms` and word pairs, CC BY; `tools/data/leipzig-wordlist.py bg` with the Russian AOSP list as `--foreign` and frequency scale, `corpus-ngrams.py`, `corpus-forms.py`; AOSP has no bg list) | `downloads.wortschatz-leipzig.de/corpora/`: `bul_news_{2019,2020,2022}_1M`, `bul_newscrawl_{2011,2017}_1M` (`tar.gz`; forms and pairs from `bul_news_2020` and `2022` only); `hdl.handle.net/11356/2004` (CLARIN.SI), `ParlaMint-BG.tgz` | Leipzig fetched 2026-11-22, ParlaMint 5.0 fetched 2026-12-12 |
| Sloleks Morphological Lexicon of Slovene (the sl wordlist, `data/sloleks/`, CC BY-SA 4.0; `tools/data/sloleks-wordlist.py`; the AOSP sl list has 60k words and missed 7–10% of Slovenian text) | `hdl.handle.net/11356/2080` (CLARIN.SI), `Sloleks.3.1.zip` | 3.1 (2026-02), fetched 2026-11-10 |
| SGJP inflection data of Morfeusz 2 (the Polish forms `data/rules/pl.forms`, BSD-2-Clause; `tools/data/sgjp-forms.py`; the AOSP pl list lacks many inflected forms) | `download.sgjp.pl/morfeusz/20261115/sgjp-20261115.tab.gz` | 2026-11-15, fetched 2026-12-02 |
| NKJP n-grams (Polish word counts and pairs, CC BY; `tools/data/nkjp-ngrams.py`) | `zil.ipipan.waw.pl/NKJPNGrams`: `1grams.gz`, `2grams.gz` | 2014-12-29, fetched 2026-12-02 |
| Leipzig Corpora Collection and ParlaMint-FI (the Finnish forms `data/rules/fi.forms` and word pairs, CC BY; `tools/data/corpus-ngrams.py`, `corpus-forms.py`) | `downloads.wortschatz-leipzig.de/corpora/`: `fin_news_2020_1M`, `fin_news_2022_1M`, `fin_newscrawl_2017_1M` (`tar.gz`); `hdl.handle.net/11356/2004` (CLARIN.SI), `ParlaMint-FI.tgz` | ParlaMint 5.0; fetched 2026-12-10 |
| Leipzig Corpora Collection and ParlaMint-SE, -NO, -GR, -HR (the forms `data/rules/{sv,nb,el,hr}.forms` and the word pairs of sv, nb, ro, el, hr, CC BY; `tools/data/corpus-ngrams.py`, `corpus-forms.py`; ro: Leipzig only, no forms) | `downloads.wortschatz-leipzig.de/corpora/`: `swe_news_{2020,2022,2023}_1M`, `nob_news_2013_1M`, `nob_newscrawl_2019_1M`, `ron_news_{2020,2022,2024}_1M`, `ell_news_{2022,2023,2024}_1M`, `hrv_newscrawl_{2011,2016}_1M`, `hrv_news_2020_1M` (`tar.gz`); `hdl.handle.net/11356/2004` (CLARIN.SI), `ParlaMint-{SE,NO,GR,HR}.tgz` (Bokmål speeches of NO only) | ParlaMint 5.0; fetched 2026-12-12 |
| Leipzig Corpora Collection and ParlaMint-ES-CT (the ca wordlist, `data/leipzig/`, and word pairs, CC BY; `tools/data/leipzig-wordlist.py`, `corpus-ngrams.py`; AOSP has no ca list) | `downloads.wortschatz-leipzig.de/corpora/`: `cat_news_{2019,2020,2022}_300K`, `cat_newscrawl_2016_1M`, `cat-ad_web_2017_1M` (`tar.gz`; the only Catalan news and web archives besides older ones and Wikipedia's, CC BY-SA); `hdl.handle.net/11356/2004` (CLARIN.SI), `ParlaMint-ES-CT.tgz` (its Catalan speeches), with the Spanish AOSP list as frequency scale and the Spanish, French and English ones as `--foreign` | ParlaMint 5.0; fetched 2026-12-12 |
| Leipzig Corpora Collection (the vi wordlist, `data/leipzig/`, and word pairs, CC BY; `tools/data/leipzig-wordlist.py vi` with the log scale, `corpus-ngrams.py --fix old-tones`; AOSP has no vi list) | `downloads.wortschatz-leipzig.de/corpora/`: `vie_news_2020_1M`, `vie_news_2022_1M` (`tar.gz`; not `vie_wikipedia_2021_1M`: Wikipedia text is CC BY-SA) | fetched 2026-12-12 |
| srLex 1.3, srWaC 1.1 (CC BY-SA 4.0) and ParlaMint-RS (CC BY) (the sr and sr_Latn wordlists, `data/srlex/`, with the AOSP sr list, and word pairs; `tools/data/serbian-wordlist.py`, `corpus-ngrams.py`; the AOSP list alone takes its frequencies from Wikipedia's articles on places and stars and has few first and second persons) | CLARIN.SI: `hdl.handle.net/11356/1233`, `srLex_v1.3.gz`; `hdl.handle.net/11356/1063`, `srWaC1.1.01.xml.gz` (one of six parts: its paragraphs are shuffled); `hdl.handle.net/11356/2004`, `ParlaMint-RS.tgz` | ParlaMint 5.0; fetched 2026-12-26 |
| Common Voice sentences | `github.com/common-voice/common-voice`, `server/data/<lang>/` | en, it, de: commit `a28a4cbf9188dafac0cb266f90bc9938f8418564` (2026-10-08); es, fr, pt, nl, sv-SE, da, nb-NO, ro, fi: commit `4c9c6a9c9b0561e029f1d65448edaf62947e12ec` (2026-10-26, fi 2026-10-28); pl, cs, sl, hr: commit `b24381ce7136f2524a1128cb605b49111f79dbea` (2026-11-09); ru, uk, el: the same commit (2026-11-22); bg: the same commit (2026-12-12); ca: the same commit (2026-12-12); vi: the same commit (its `sentence-collector.txt`, 2026-12-12); sr: the same commit (2026-12-26) |
| Tatoeba sentences | `downloads.tatoeba.org/exports/per_language/<lang>/` | eng, ita, deu: 2026-10-08; spa, fra, por, nld, swe, dan, nob, ron: 2026-10-26; fin: 2026-10-28; pol, ces, slv, hrv: 2026-11-09; rus, ukr, ell, bul: 2026-11-22; cat, vie: 2026-12-12; srp: 2026-12-26 |
| fcitx pinyin data (Chinese input; `tools/data/build-chinese.sh`) | `download.fcitx-im.org/data/`: `dict-20260907.tar.zst`, `lm_sc.arpa-20260629.tar.zst` (pinned by SHA-256 in the script) | dict 2026-09-07, lm_sc 2026-06-29 |
| Jolla keyboard | Sailfish OS 5.2.0.17 RPMs `jolla-keyboard` (`PreeditHandler.qml`) and `jolla-keyboard-layout-western` (uk.qml, bg.qml, el.qml too); ru.qml from Sailfish OS 5.1.0.11 | 0.10.4 |

The counts come from `tools/data/count-words.py` and `count-pairs.py`; the
derived lists from `find-boosts.py`, `find-supplement.py` and
`find-respellings.py`. The test sentences (`tests/data/`, up to 2000 per
language, random) are left out of all counts. Jolla's layouts, as adapted:
QWERTY gets a full-width apostrophe key at the end of the middle row and `"`
on B in the symbol view; QWERTZ unchanged; AZERTY the apostrophe in place of
ç after N, ç on C's long press (QWERTY ÅÖÄ, fi.qml, was dropped in 1.1:
the language keys put å ö ä in its places); all get æ
ă on A, õ œ on O, ș on S, ț on T, and the letters of Jolla's pl, cs and sl
layouts (ą on A, ć č on C, ď đ on D, ę ě on E, ł on L, ń ň on N, ř on R,
ś š on S, ť on T, ů on U, ż ź ž on Z).

`tools/data/build-dict.py` turns an AOSP wordlist into a memory-mapped `.pfd`
file (format: `engine/include/parrotfish/dictformat.h`). Besides the words,
each file holds the language's letter model (section `LTRS`, 0.2–0.4 MB): a
character 4-gram of the list's words without accents, so that a word missing
from the list that looks like the language (a name) is left alone more often
than random letters (`EngineParams::unknownLetterWeight`). Long letters one
change from a word get less of that benefit, the longer the less
(`unknownLongLetterCost`): those are mostly the word misspelled (recieve,
goverment), not a new word. It reads, from
`data/rules/`:

| File | Content | Made by |
|---|---|---|
| `<lang>.rules` | spelling rules (`ae ä`, `e' è final`, `ş ș`); `telex` (the letters typed may spell a word in Telex, vi: `engine/include/parrotfish/telex.h`); settings for the generators: `paradigm`/`paradigm-plain` (real verb forms that are not accent misspellings), `only-marks`, `no-misspellings`, `capitalised-nouns`, `min-freq` (drop the padding of a list; ro), `one-source` (a supplement word needs only N sightings in both corpora together; fi, sl, hr, el), `own-letters` (letters with a key of their own that Unicode writes as an accented letter, ru `й`, uk `йї`: their base is themselves, so свои is not an accent slip for свой), `letters` (the letters a word may have besides ' and -: other words are left out, el polytonic καὶ, Latin look-alikes), `both-spellings` (a mark written or left out at will, ru `ё`: the spelling without it is added as a word, not skipped as a variant); word forms the list lacks, for the engine (`Dictionary::isWordForm`; fi): `suffix ENDING... [after=LETTERS] [drop=LETTERS]` (endings on a word: kännykkä → kännykkänsä; `drop`: talon → taloni) and `compound MIN PARTS` (up to PARTS words of at least MIN letters, and hyphenated parts). Such forms stand when typed (never autocorrected, and count for their language) but are never suggested | hand |
| `<lang>.lowercase` | abbreviations the list has only in capitals that are often typed in lower case (`OK`, `SMS`): the lowercase spelling is added as a word too, so typed that way it stands (optional) | hand |
| `<lang>.shorthands` | chat shorthands the list lacks in lower case (`idk`, `btw`): added as words that stand when typed but are never suggested (optional) | hand |
| `<lang>.offensive` | the only marks of offensive words (`possibly_offensive` of the AOSP lists also marks ordinary ones and is ignored): strong profanity and slurs, with their forms (`cunt`), `+word` if the list lacks it. With *Suggest offensive words* on, they are treated as any other word; off, they are suggested only once the user has kept them often, and never an autocorrection. Not marked: words with an ordinary meaning too (ru `сука`), mild ones (`arse`), the body, sex and sexual orientation. `-word`: such a word that the list lacks or hides (f=0) (optional) | hand |
| `<lang>.keep` | plain spellings that are words of their own, never marked as misspellings (pt `forca`, ro `frumoasa`); also words the supplement keeps even where another language's text uses them more (de `Tja`, en `wad`), or that are a single letter or another word's accent variant (el `η`) | hand |
| `<lang>.misspellings` | accent-less spellings that are not words (`perche` → `perché`) | `tools/data/find-accent-misspellings.py`, reviewed |
| `<lang>.supplement` | common words missing from the AOSP list (`uomo`, `überhaupt`) | `tools/data/find-supplement.py`, reviewed |
| `<lang>.boost` | everyday frequencies: raised for words common in Tatoeba (`I'm`, `guess`), lowered for written-text function words (`in`, `of`); rank mapping, see the script | `tools/data/find-boosts.py`, reviewed |
| `<lang>.paradigms`, `<lang>.paradigm-skip` | regular verb endings, irregular verbs to leave alone | hand |
| `<lang>.forms` | missing forms of regular verbs (`riuscivi`); pl: the SGJP forms seen in NKJP; fi, sv, nb, el, hr: the forms seen in the news and parliament corpora | `tools/data/complete-paradigms.py`, pl `tools/data/sgjp-forms.py`, fi, sv, nb, el, hr `tools/data/corpus-forms.py`; review a sample |
| `supplement.stop` | Tatoeba example names and over-used words, kept out of all generated data | hand |
| `<lang>.stop` | the language's own Tatoeba example names (ru `Том`, `Мэри`): their capitalised uses are left out of the boosts and word pairs, the lowercase word (`том`) stays | hand |
| `../pairs/<lang>.tsv.gz` | starting next-word data (word pairs) | `tools/data/count-pairs.py` |

The generated lists need the sentence corpora (Common Voice, CC0; Tatoeba,
CC BY 2.0 FR; about 900 MB), for Polish the NKJP n-grams and the SGJP
forms (about 700 MB with the derived counts), and for fi, sv, nb, ro, el, hr, bg, ca and vi
the Leipzig and ParlaMint archives, for sr srLex, srWaC and ParlaMint
(0.6–1.5 GB a language with the counts), which are not in the repo: keep them in a `corpora` folder next to the repo (`../corpora`). To
regenerate the lists and the test lists of unknown real words
(`tests/data/unknown-*.txt`):

```sh
tools/data/regenerate-lists.sh ../corpora --fetch   # without --fetch: reuse ../corpora
tools/data/regenerate-lists.sh ../corpora es fr     # only these languages
git diff data/rules                            # review before committing
```

Languages: `en` (AOSP en_US), `it`, `de`, `es`, `fr`, `pt_BR`, `pt_PT`,
`nl`, `sv`, `da`, `nb`, `ro`, `fi`, `pl`, `cs`, `sl` (Sloleks), `hr`, `ru`,
`uk`, `bg` (Leipzig), `el`, `ca` (Leipzig and ParlaMint), `vi` (Leipzig),
`sr` and `sr_Latn` (srLex; Serbian in Cyrillic and in Latin letters: two languages here,
as a layout types those of its script; `data/CMakeLists.txt`). Both Portuguese
lists use the same corpora (`pt`). What the keyboard and the settings know
of each language (its name, Experimental, the accented letters of the
long-press menus, its punctuation signs, the usual layout and the system
languages it stands for) is in `data/rules/LANG.language`
(`tools/data/language-list.py` documents the lines), installed as one
`languages.json` and read by the plugin's `Languages` (a QML singleton for
the layout and the settings). Adding one: [docs/adding-a-language.md](../docs/adding-a-language.md).
The lists of da come from little corpus text (Common Voice has 0.1–1 MB
for it), so its next-word data is thin. Finnish has many forms per word, and the AOSP
list misses about 10% of the words of Tatoeba text: the supplement (with
`one-source`, as Common Voice has little Finnish), the forms of the news
and parliament corpora (51 million words) and the `suffix` and `compound`
rules bring that down to about 2%. Swedish, Norwegian, Greek and Croatian take forms
and word pairs from news and parliament text too (55–140 million words a
language), Romanian only the pairs (its forms made typos fixed worse).
Vietnamese writes words as syllables apart (Việt Nam), so its list is one
of syllables: those of the Leipzig news seen 20 times or more, with each
tone where the old style puts it (hòa, thủy, the commoner spelling; hoà
and misplaced marks such as cuả are counted as hòa, của: `--fix old-tones` of
the tools, `tools/data/vietnamese.py`), and only spellings of a syllable's
shape (no Telex strings such as ddi, no foreign car, teen) besides
acronyms, the loanwords and names of `vi.keep` and those seen 300 times
(covid, Messi) but those that Telex would read as a commoner syllable (Lee:
lê). Its frequencies are on a log scale of the counts: syllables are used
far more evenly than words. A
syllable without marks is a word of its own (di, đi): `no-misspellings`.
Serbian is written in two alphabets, and its texts mix them: every text is
read in each one (`--fix`, `tools/data/serbian.py`) for its own lists. Both
have ekavian and ijekavian forms (mleko, mlijeko), as srLex.
