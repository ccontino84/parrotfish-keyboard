<!--
SPDX-FileCopyrightText: 2026 ccontino84
SPDX-License-Identifier: LGPL-2.1-or-later
-->

# Third-party material

| What | Licence | Our changes |
|---|---|---|
| AOSP LatinIME wordlists (`data/aosp/`, with AOSP's `NOTICE`), from android.googlesource.com/platform/packages/inputmethods/LatinIME | Apache-2.0 | converted into the dictionaries (`.pfd`), with words and frequencies added or adjusted from the sentence collections below |
| Sloleks Morphological Lexicon of Slovene 3.1 (Čibej, Gantar, Dobrovoljc, Krek, Holozan, Erjavec, Romih, Arhar Holdt, Krsnik, Robnik-Šikonja; hdl.handle.net/11356/2080, CLARIN.SI) | CC BY-SA 4.0 | its word forms with their Gigafida 2.0 counts, the 250,000 most frequent (names added automatically left out), as the Slovenian wordlist `data/sloleks/sl_wordlist.combined.gz` (`tools/data/sloleks-wordlist.py`), with frequencies on the AOSP scale; the Slovenian dictionary built from it (`sl.pfd`) is CC BY-SA 4.0 too |
| Leipzig Corpora Collection, Universität Leipzig / InfAI (wortschatz-leipzig.de; news corpora `ukr_news_2020_1M`, `_2022_1M`, `_2023_1M`, `_2024_1M`, `ukr_newscrawl_2011_1M`) | CC BY (Leipzig's terms name no version; CC BY 4.0 assumed) | word counts of their sentences, up to 250,000 of the commonest word forms (Latin-script words, Russian quotes, rare acronyms, stretched words such as sooo left out) as the Ukrainian wordlist `data/leipzig/uk_wordlist.combined.gz` (`tools/data/leipzig-wordlist.py`), with frequencies on the AOSP scale; the Ukrainian dictionary built from it (`uk.pfd`) |
| Leipzig Corpora Collection, Universität Leipzig / InfAI (news corpora `bul_news_2019_1M`, `_2020_1M`, `_2022_1M`, `bul_newscrawl_2011_1M`, `_2017_1M`) and ParlaMint-BG 5.0, transcripts of the Bulgarian National Assembly (ParlaMint contributors; hdl.handle.net/11356/2004, CLARIN.SI) | CC BY (Leipzig's terms name no version; CC BY 4.0 assumed); CC BY 4.0 | word counts of the Leipzig sentences, the word forms seen five times or more (Latin-script words, Russian quotes, rare acronyms, stretched words such as sooo left out) as the Bulgarian wordlist `data/leipzig/bg_wordlist.combined.gz` (`tools/data/leipzig-wordlist.py`), with frequencies on the AOSP scale; word counts of `bul_news_2020_1M`, `_2022_1M` and ParlaMint-BG: the forms seen five times or more that the wordlist lacks (stretched words left out), as `data/rules/bg.forms` (`tools/data/corpus-forms.py`), and their word-pair counts (pairs seen once left out; `tools/data/corpus-ngrams.py`) added to those of the sentence collections for the Bulgarian next-word data `data/pairs/bg.tsv.gz` (`tools/data/count-pairs.py --bigrams`); the Bulgarian dictionary built from them (`bg.pfd`) |
| srLex 1.3, inflectional lexicon of Serbian (Nikola Ljubešić; hdl.handle.net/11356/1233, CLARIN.SI) | CC BY-SA 4.0 | its word forms with their counts in srWaC, with the words of the AOSP Serbian list and the common words of the corpora below that it lacks: the 250,000 most frequent, with frequencies on the AOSP scale, as the Serbian wordlists `data/srlex/sr_Latn_wordlist.combined.gz` and, in Cyrillic letters, without foreign words, `sr_wordlist.combined.gz` (`tools/data/serbian-wordlist.py`); the dictionaries built from them (`sr.pfd`, `sr_Latn.pfd`) are CC BY-SA 4.0 too |
| Serbian web corpus srWaC 1.1 (Nikola Ljubešić, Filip Klubička; hdl.handle.net/11356/1063, CLARIN.SI; its part `srWaC1.1.01.xml.gz`) and ParlaMint-RS 5.0, transcripts of the National Assembly of Serbia (ParlaMint contributors; hdl.handle.net/11356/2004, CLARIN.SI) | CC BY-SA 4.0; CC BY 4.0 | word counts of their sentences, for the wordlists above; word-pair counts (pairs seen once left out; `tools/data/corpus-ngrams.py`) added to those of the sentence collections for the Serbian next-word data `data/pairs/sr_Latn.tsv.gz` and, in Cyrillic letters, `sr.tsv.gz` (`tools/data/count-pairs.py --bigrams`), which are CC BY-SA 4.0 too |
| Kres corpus n-grams 2.0 (Kaja Dobrovoljc; hdl.handle.net/11356/1193, CLARIN.SI) | CC BY-SA 4.0 | its word-pair counts (2-grams), added to those of the sentence collections for the Slovenian next-word data `data/pairs/sl.tsv.gz` (`tools/data/count-pairs.py --bigrams`), which is CC BY-SA 4.0 too |
| SGJP inflection data of Morfeusz 2 (Marcin Woliński, Zbigniew Bronk, Włodzimierz Gruszczyński, Witold Kieraś, Zygmunt Saloni, Danuta Skowrońska, Robert Wołosz; download.sgjp.pl/morfeusz/20261115/, `sgjp-20261115.tab.gz`) | BSD-2-Clause | its word forms seen often in the NKJP n-grams and missing from the AOSP Polish list (archaic, dialectal, vulgar and incorrect forms and abbreviations left out), with frequencies on the AOSP scale, as `data/rules/pl.forms` (`tools/data/sgjp-forms.py`) |
| N-grams of the balanced National Corpus of Polish (NKJP), Instytut Podstaw Informatyki PAN (zil.ipipan.waw.pl/NKJPNGrams, `1grams.gz`, `2grams.gz` of 2014-12-29) | CC BY (the page names no version; CC BY 4.0 assumed) | word counts for the frequencies of the Polish forms above; word-pair counts (punctuation stripped, pairs seen once left out; `tools/data/nkjp-ngrams.py`) added to those of the sentence collections for the Polish next-word data `data/pairs/pl.tsv.gz` (`tools/data/count-pairs.py --bigrams`) |
| Leipzig Corpora Collection, Universität Leipzig / InfAI (news corpora `fin_news_2020_1M`, `fin_news_2022_1M`, `fin_newscrawl_2017_1M`) and ParlaMint-FI 5.0, transcripts of the Finnish Parliament (ParlaMint contributors; hdl.handle.net/11356/2004, CLARIN.SI) | CC BY (Leipzig's terms name no version; CC BY 4.0 assumed); CC BY 4.0 | word counts of their sentences (Swedish speeches left out): the word forms seen five times or more that the AOSP Finnish list lacks, with frequencies on the AOSP scale, as `data/rules/fi.forms` (`tools/data/corpus-forms.py`); word-pair counts (pairs seen once left out; `tools/data/corpus-ngrams.py`) added to those of the sentence collections for the Finnish next-word data `data/pairs/fi.tsv.gz` (`tools/data/count-pairs.py --bigrams`) |
| Leipzig Corpora Collection, Universität Leipzig / InfAI (news corpora `swe_news_2020_1M`, `_2022_1M`, `_2023_1M`; `nob_news_2013_1M`, `nob_newscrawl_2019_1M`; `ron_news_2020_1M`, `_2022_1M`, `_2024_1M`; `ell_news_2022_1M`, `_2023_1M`, `_2024_1M`; `hrv_newscrawl_2011_1M`, `_2016_1M`, `hrv_news_2020_1M`) and ParlaMint-SE, -NO, -GR, -HR 5.0, transcripts of the Swedish, Norwegian, Greek and Croatian parliaments (ParlaMint contributors; hdl.handle.net/11356/2004, CLARIN.SI) | CC BY (Leipzig's terms name no version; CC BY 4.0 assumed); CC BY 4.0 | word counts of their sentences (the Nynorsk speeches of ParlaMint-NO left out): the word forms the AOSP lists lack, seen five times or more (sv, el) or twenty (nb, hr), with frequencies on the AOSP scale, as `data/rules/{sv,nb,el,hr}.forms` (`tools/data/corpus-forms.py`); word-pair counts (pairs seen once left out; `tools/data/corpus-ngrams.py`) added to those of the sentence collections for the next-word data `data/pairs/{sv,nb,ro,el,hr}.tsv.gz` (`tools/data/count-pairs.py --bigrams`) |
| Leipzig Corpora Collection, Universität Leipzig / InfAI (corpora `cat_news_2019_300K`, `cat_news_2020_300K`, `cat_news_2022_300K`, `cat_newscrawl_2016_1M`, `cat-ad_web_2017_1M`) and ParlaMint-ES-CT 5.0, transcripts of the Parliament of Catalonia (ParlaMint contributors; hdl.handle.net/11356/2004, CLARIN.SI) | CC BY (Leipzig's terms name no version; CC BY 4.0 assumed); CC BY 4.0 | word counts of their sentences (Spanish speeches, sentences in other languages, Spanish, French and English names and quotes, rare acronyms, stretched words left out): up to 250,000 of the commonest word forms as the Catalan wordlist `data/leipzig/ca_wordlist.combined.gz` (`tools/data/leipzig-wordlist.py`), with frequencies on the AOSP scale; word-pair counts (pairs seen once left out; `tools/data/corpus-ngrams.py`) added to those of the sentence collections for the Catalan next-word data `data/pairs/ca.tsv.gz` (`tools/data/count-pairs.py --bigrams`); the Catalan dictionary built from them (`ca.pfd`) |
| Leipzig Corpora Collection, Universität Leipzig / InfAI (news corpora `vie_news_2020_1M`, `_2022_1M`) | CC BY (Leipzig's terms name no version; CC BY 4.0 assumed) | syllable counts of their sentences (tones moved to their old-style place, spellings that are no Vietnamese syllable left out but frequent loanwords, names and acronyms): the syllables seen 20 times or more as the Vietnamese wordlist `data/leipzig/vi_wordlist.combined.gz` (`tools/data/leipzig-wordlist.py`), with frequencies on a log scale of their counts; syllable-pair counts (pairs seen once left out; `tools/data/corpus-ngrams.py`) added to those of the sentence collections for the Vietnamese next-word data `data/pairs/vi.tsv.gz` (`tools/data/count-pairs.py --bigrams`); the Vietnamese dictionary built from them (`vi.pfd`) |
| Common Voice sentences (commonvoice.mozilla.org) | CC0-1.0 | word and word-pair counts; random samples as test sentences (`tests/data/`) |
| Tatoeba sentences (tatoeba.org) | CC BY 2.0 FR | word and word-pair counts; random samples as test sentences (`tests/data/`) |
| Data derived from both (`data/pairs/`, `data/rules/*.boost`, `*.supplement`, `*.respellings`), built into the dictionaries | CC BY 2.0 FR and CC0-1.0 | generated word pairs, frequencies and word lists |
| Jolla keyboard 0.10.4 (`PreeditHandler.qml`, `PasteInputHandler.qml`, `HorizontalPredictionListView.qml` and `VerticalPredictionListView.qml` as on Sailfish OS 5.1, `PredictionListView.qml`, `PasteButtonBase.qml`, `PasteButton.qml`, `PasteButtonVertical.qml`, layouts `en`, `de`, `fr`, `fi`, `el`, `ru` (as on Sailfish OS 5.1) and accents of `da`, `pt`, `ro`), Jolla Ltd. | BSD-3-Clause | adapted in `handler/ParrotfishHandler.qml`, `handler/ParrotfishPlainHandler.qml`, `layouts/parrotfish/keydata.js`, the suggestion delegates `plugin/qml/Prediction*.qml`, `plugin/qml/SuggestionList.qml` and `plugin/qml/ClipboardButton.qml` (our engine, autocorrect and undo; the emoji button in the plain handler's bar; an apostrophe key and accents per language; the sticky key in the bottom row of `ru` and `el`; a divider between suggestions and the Chinese candidates' look; the clipboard history); Jolla's notice kept in the files |
| Jolla keyboard's Ukrainian layout `uk.qml`, Oleksii Serdiuk and Jolla Ltd. | BSD-3-Clause | its rows in `layouts/parrotfish/keydata.js`, shown on the Cyrillic layout while typing Ukrainian; the notice kept in the file |
| Jolla keyboard's Bulgarian layout `bg.qml` (phonetic), Kamen Bundev and Vladislav Evgeniev | BSD-2-Clause | its rows in `layouts/parrotfish/keydata.js` as the Cyrillic layout's Bulgarian rows, ЯВЕРТЪ (ѝ also on и's long press, Ь on ь's); the notice kept in the file |

The Ukrainian, Bulgarian and Vietnamese wordlists are derived from
corpora of the Leipzig Corpora Collection (Universität Leipzig / InfAI,
wortschatz-leipzig.de), licensed under CC BY. The Bulgarian word forms and
next-word data also use ParlaMint-BG 5.0 (hdl.handle.net/11356/2004),
licensed under CC BY 4.0.

Contains word frequencies derived from sentences of the Tatoeba collection
(tatoeba.org), licensed under CC BY 2.0 FR, and of Mozilla Common Voice
(CC0). Contains wordlists of the Android Open Source Project (Apache-2.0).
The Polish word forms (`pl.forms`) come from the SGJP inflection data of
Morfeusz 2, Copyright © 2007–2026 Marcin Woliński, Zbigniew Bronk,
Włodzimierz Gruszczyński, Witold Kieraś, Zygmunt Saloni, Danuta Skowrońska,
Robert Wołosz, licensed under BSD-2-Clause (LICENSES/BSD-2-Clause.txt).
The Polish frequencies and next-word data use the n-grams of the National
Corpus of Polish (NKJP, Instytut Podstaw Informatyki PAN), licensed under
CC BY.
The Finnish word forms and next-word data use news corpora of the Leipzig
Corpora Collection (Universität Leipzig / InfAI), licensed under CC BY, and
ParlaMint-FI 5.0 (hdl.handle.net/11356/2004), licensed under CC BY 4.0.
The Swedish, Norwegian, Greek and Croatian word forms and the next-word
data of these and of Romanian use news corpora of the Leipzig Corpora
Collection, licensed under CC BY, and ParlaMint-SE, -NO, -GR and -HR 5.0,
licensed under CC BY 4.0.

The Catalan wordlist and next-word data are derived from corpora of the
Leipzig Corpora Collection (Universität Leipzig / InfAI), licensed under
CC BY, and from ParlaMint-ES-CT 5.0 (hdl.handle.net/11356/2004), licensed
under CC BY 4.0.
The Slovenian wordlist, next-word data and dictionary are adapted from the
Sloleks Morphological Lexicon of Slovene 3.1 (hdl.handle.net/11356/2080)
and the Kres corpus n-grams 2.0 (hdl.handle.net/11356/1193), both licensed
under CC BY-SA 4.0, and are shared under the same licence.
The Serbian wordlists, next-word data and dictionaries are adapted from the
inflectional lexicon srLex 1.3 (hdl.handle.net/11356/1233) and the web
corpus srWaC 1.1 (hdl.handle.net/11356/1063), both licensed under
CC BY-SA 4.0, and from ParlaMint-RS 5.0 (hdl.handle.net/11356/2004),
licensed under CC BY 4.0, and are shared under CC BY-SA 4.0.

## Voice input (aarch64 builds)

| What | Licence | Our changes |
|---|---|---|
| sherpa-onnx 2.0.1 C API, prebuilt for aarch64 (github.com/k2-fsa/sherpa-onnx) | Apache-2.0 | none; linked by the helper `parrotfish-voice` |
| ONNX Runtime 1.28.2, as bundled by sherpa-onnx (github.com/microsoft/onnxruntime), Microsoft Corporation | MIT, with its third-party notices (`voice/licenses/`) | none |
| Silero VAD (`silero_vad.onnx`, github.com/snakers4/silero-vad), Silero Team | MIT | none |
| Speech model, downloaded by the user from the settings, not shipped: NVIDIA Parakeet TDT 0.6B v3, post-trained by Moondream (parakeet-ultra), converted to int8 ONNX by the sherpa-onnx project (huggingface.co/csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-ultra-int8) | CC BY 4.0 | none; credited on the settings page |

The helper `parrotfish-voice` is our code (LGPL-2.1-or-later) linked with
sherpa-onnx (Apache-2.0); Apache-2.0 is compatible with version 3 of the
LGPL only, so the helper binary is distributed under LGPL-3.0-or-later, as
the "or later" permits (`voice/licenses/LGPL-3.0.txt` and `GPL-3.0.txt`,
beside ONNX Runtime's and Silero VAD's notices). The downloader
`parrotfish-download` uses only Qt and the system's zlib.

## Chinese input (aarch64 builds)

| What | Licence | Our changes |
|---|---|---|
| fcitx5 5.1.23, only its utility library `libFcitx5Utils` (github.com/fcitx/fcitx5), fcitx5 contributors | LGPL-2.1-or-later | `cjk/patches/`: a build-only change (the library's RPATH); built from source as a shared library |
| libime 1.1.17 (github.com/fcitx/libime), CSSlayer and contributors | LGPL-2.1-or-later | none; built from source as shared libraries `libIMECore`, `libIMEPinyin` |
| kenlm (commit 4cb443e, inside libime; github.com/kpu/kenlm), Kenneth Heafield and contributors | LGPL-2.1-or-later, with BSD-3-Clause and MIT parts (their notices shipped as `kenlm-LICENSE` and `kenlm-double-conversion-LICENSE`) | none |
| Boost 1.81 headers (iostreams), compiled into libime | BSL-1.0 | none |
| fcitx's pinyin data: `dict-20260907` and `lm_sc.arpa-20260629` (download.fcitx-im.org, as libime uses them), fcitx contributors | LGPL-2.1-or-later | converted with libime's tools (`tools/data/build-chinese.sh`); downloaded from the settings or installed with `parrotfish-keyboard-languages-chinese` |

These libraries are installed in a folder of their own and used only by
Parrotfish. Their exact sources are pinned in `cjk/fetch-deps.sh` and
attached, with `cjk/patches/`, to each release; the pinyin data's sources
are attached to each `chinese-N` release.

The licence texts are in `LICENSES/`. Where each source was taken from
(commits, dates): `data/README.md`.
