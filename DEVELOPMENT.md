<!--
SPDX-FileCopyrightText: 2026 ccontino84
SPDX-License-Identifier: LGPL-2.1-or-later
-->

# Parrotfish development

## Layout

| Path | What |
|---|---|
| `engine/` | the typing engine: plain C++17, no Qt, so it builds and tests on the PC |
| `engine/tools/pf-query.cpp` | try the corrector by hand |
| `engine/TUNING.md` | why the engine's settings have their values |
| `docs/prior-art.md` | the published method behind each engine feature |
| `docs/adding-a-language.md` | a contributor's guide to adding a typing language |
| `plugin/` | QML module `Parrotfish.Keyboard` (Qt 5.6, `src/`): the engine as the list model Jolla's handlers expect (`PredictionEngine`), languages and downloads, learning, voice (`voice*`) and Chinese (`compositionengine.*`) on the keyboard's side, the helper processes (`helperprocess.*`), the clipboard history (`clipboardhistory.*`), the colour emoji images; `emoji/`: emoji code in plain JavaScript (`EmojiUtil`, `Emoticons`); `qml/`: the bar components the handlers share (`SuggestionList`, the suggestions with the clipboard before them, and its delegates), `FieldWriter` (how the Latin handler's word reaches the field) and `DeleteDrag` (the drag from Backspace); `SwipeTrail` (`src/swipetrail.*`), swipe typing's trail |
| `handler/` | `ParrotfishHandler.qml` (Latin, Cyrillic, Greek) and its `.conf` (registered only for our layouts' code, PARROTFISH; Jolla's layouts keep XT9 or Hunspell); `ParrotfishCjkHandler.qml` (pinyin); `ParrotfishPlainHandler.qml`, the layouts' plain handler (in Jolla's plugin directory) |
| `layouts/` | the Auto layouts, one file per arrangement, each `parrotfish/ParrotfishKeyboard.qml` with its `arrangementKey` (`layouts_parrotfish.conf`; pinyin in `layouts_parrotfish_cjk.conf`); the keys, from Jolla's rows, in `parrotfish/keydata.js`, with the layout's settings in `parrotfish/arrangements.js`; the emoji panel (`parrotfish/emoji/`), the voice panel and the space key's menu (`parrotfish/voice/`), the drag from Backspace (`parrotfish/BackspaceDrag.qml`), the slide on the spacebar that moves the cursor (`parrotfish/SpaceCursor.qml`, its numbers in `parrotfish/spacecursor.js`), swipe typing (`parrotfish/SwipeTyping.qml`, its loops in `parrotfish/swipeloop.js`), the touch of these three (`parrotfish/KeyDrag.qml`) |
| `voice/` | voice input (aarch64): the helper `parrotfish-voice` (`helper/`: microphone, Silero VAD, Parakeet through sherpa-onnx; its requests in `main.cpp`; `standin.cpp`, tones heard as words, for the emulator and the tests), `licenses/`; `fetch-deps.sh` downloads the prebuilt libraries into `deps/` |
| `cjk/` | Chinese input (aarch64): the helper `parrotfish-cjk` (`helper/`: libime; its requests in `main.cpp`; `fakesession.cpp`, a few words, for the emulator); `fetch-deps.sh` downloads the pinned sources of fcitx5 (only its utility library is built) and libime into `deps/`, `patches/` are applied to them, `build-deps.sh` builds them (below); `licenses/` |
| `helper-common/` | the helpers' line protocol (`protocol.h`) and seccomp network block (`sandbox.cpp`); `plugin/src/helperprocess.*` is the keyboard's side |
| `downloader/` | `parrotfish-download`, the only program that uses the network, started by the settings: the speech model, the dictionaries and the pinyin data, as pinned, checked by SHA-256; its output in `main.cpp`; test `no-network` checks that the plugin and the keyboard's QML don't use the network |
| `settings/` | our section in Settings → Text input (`settings=` in both `.conf` files points to it, as XT9's does) |
| `cli/` | `parrotfish`, a command that shows what the keyboard is learning (reads `learning.db`) |
| `translations/` | the settings' and the voice panel's translations, `parrotfish-keyboard-<lang>.ts` (qsTr; the context is the file's name, a second argument tells gendered words apart: `qsTr("Off", "learning")`); new texts: `lupdate -no-obsolete -locations none settings handler layouts plugin/qml -ts translations/*.ts`, then translate them (Qt Linguist or by hand) and put back the SPDX header lupdate drops. Built with the SDK's Qt 5 `lrelease` (none on the PC: skipped), installed in `/usr/share/translations`, loaded by the plugin |
| `rpm/` | RPM spec (also used by SailfishOS:Chum, below) |
| `tools/split-languages.py` | the RPM's file lists: each dictionary to its language package |
| `tools/pf` | the developer front door (below): tests, lint, benchmark suite, comparisons, RPM |
| `tools/data/` | Python tools that build and maintain the dictionary data |
| `tools/eval/` | benchmark helpers: parameter sweeps, mixed-language texts |
| `tools/qt56-scan.sh` | flags QML and JavaScript that the phone's Qt 5.6 rejects |
| `data/aosp/` | AOSP wordlists (Apache-2.0), unchanged |
| `data/rules/` | per-language rules and reviewed generated lists (below) |
| `tests/data/` | held-out test sentences per language (`README.md` there) |
| `data/layouts/` | the keys of Parrotfish's arrangements as on the phone, for the PC tests and benchmarks (`pitch`: keys taller than wide; QWERTY logged on a phone, the others by the same geometry); the phone gets `phone-qwerty.layout`, for the moment before the handler passes the real keys |
| `tests/unit/` | unit tests (ctest) |
| `tests/qml/` | PC tests with the plugin: the handlers, the bar, the gestures that start on a key; Sailfish OS's modules replaced by stand-ins, and a clock the tests move on in place of `plugin/qml/clock.js` (ctest `qml`, `qml-bar`, `qml-gestures` and `qml-cjk`); the layout's pure parts, `keydata.js`, `arrangements.js`, `handlerchoice.js` and `swipeloop.js` (ctest `qml-layout`, no plugin); needs `qmltestrunner` |
| `tests/settings/` | every settings page on the PC with the plugin and stand-ins for Silica; any QML warning fails it (ctest `settings`, needs `qmltestrunner`, `dbus-run-session` and `dconf`) |
| `tests/tools/` | the data scripts on made-up archives and lists (ctest `corpus-tools`) |
| `tests/bench/` | accuracy benchmarks: typos and autocorrect in running text (`sentence-bench`), next words (`nextword-bench`), single words (`typo-bench`), mixed languages (`lang-bench`) |

## Comments

Comments say what the code can't: a non-obvious reason (Qt 5.6 draws emoji
in black and white; apps delete one code point per Backspace), a trap, or
what a function takes and returns, in a line or two. They don't describe
what the user sees (that is the README and CHANGELOG), repeat what another
comment or this file says, give the reasons behind a design decision, or
tell how a bug was found. Files based on Jolla's list their changes in the
header, briefly. Examples are in English.

## Build and test

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
ninja -C build            # engine, dictionaries (build/data/*.pfd), tests
(cd build && ctest --output-on-failure)
```

With Chinese input (libime built from source, the data built with its
tools; needs Boost, extra-cmake-modules and zstd):

```sh
cjk/fetch-deps.sh && cjk/build-deps.sh build/cjk-deps
tools/data/build-chinese.sh build/cjk-deps build/cjk-data
cmake -S . -B build -DPARROTFISH_CJK=ON -DPARROTFISH_CJK_PREFIX=$PWD/build/cjk-deps/prefix \
      -DPARROTFISH_CJK_TEST_DATA=$PWD/build/cjk-data
```

The front door, `tools/pf` (Python, standard library only; `tools/pf -h`):

```sh
tools/pf lint                   # QML/JS that Qt 5.6 rejects
tools/pf test                   # build, unit and QML tests
tools/pf suite                  # the standard benchmark suite, stored with its commit
tools/pf suite --label try --param otherLanguageMargin=8   # an experiment
tools/pf compare before try    # two runs side by side, better/WORSE marked
tools/pf diff before try       # the words whose outcome changed
tools/pf sweep changeCost "6 7 8"   # a parameter's values, ranked
tools/pf failures               # typos left or fixed wrong, sorted by cause
tools/pf check                  # before a release: lint, tests, suite, and
                                # exit 1 if a number got worse than the last run
tools/pf rpm --version 1.1.0~alpha1    # phone RPM (sfdk), copied if configured
```

`pf rpm` builds the dictionaries on the PC and hands them to the RPM's build
in `prebuilt/` (git-ignored, removed afterwards) with a fingerprint of their
inputs; the RPM's build copies them only if its inputs have the same
fingerprint (`data/CMakeLists.txt`), else builds them itself. The files are
byte for byte the same either way; the RPM takes about 40 s instead of
10 minutes. `pf rpm --from-source` builds them in the SDK, as a release build
(no `prebuilt/`) does.

The suite, for all 25 languages, at Normal as the phone's default
(`--param strength=3` for Strong, `strength=1` for Gentle): typos in
running text with the number row, uncertain taps and names mixed in
(`typos-`); typos that make another real word (`realword-`, fixed only at
Strong); codes with a digit and words of another language left alone
(`codes-`, `mixed-`); real misspellings from your own lists (`missp-`);
next words and keystrokes saved (`nextword-`). The 1.0 baselines:
`1.0-baseline`, `-strong`, `-gentle`. Each language is typed with a typical set of
dictionaries loaded (en, it, de together; fr, es, en; ca, es, en; the
others with en)
on QWERTY; sv, da, nb and fi on `phone-nordic.layout` (QWERTY with å ö ä
where their language keys put them), cs, sl, hr and sr_Latn on QWERTZ; ru and uk
together on `phone-jcuken.layout` (Ukrainian: `phone-jcuken-uk.layout`, its
own rows), bg alone on `phone-yavert.layout` (ЯВЕРТЪ), sr alone on
`phone-ljnjertz.layout` (ЉЊЕРТЗ), el alone on `phone-greek.layout` (a layout
loads its script's languages only).
`pf table [LABEL]` shows a run's main numbers, one line per language; `pf compare` marks the cases
one of the runs lacks or failed. Each run stores its wall and CPU time
(per case too); the cases run longest first.

Faster runs and sweeps, why typos stay unfixed (`pf failures`), and each
benchmark's options: [tests/bench/README.md](tests/bench/README.md).

Settings of one machine are in
`parrotfish-dev.ini` next to the checkout, else `~/.config/parrotfish-dev.ini`
(or `$PF_CONFIG`; `tools/pf config` shows the one in use): where results go
(outside the repo), where `pf rpm` copies the RPM, the sfdk target, more
test texts of your own for the next-word cases (`[eval]`,
`NAME = LANG:PATH`, one message per line; as the language's next-word
cases), and lists of real misspellings
for the `missp-NAME` cases (`[misspellings]`, `NAME = LANG:PATH`, see `tests/bench/README.md`).

Try words: `build/engine/pf-query -l data/layouts/phone-qwerty.layout -d build/data/en.pfd teh wrk helo`

Sanitizers: configure a second tree with
`-DCMAKE_BUILD_TYPE=Debug -DCMAKE_CXX_FLAGS="-fsanitize=address,undefined"`.

## Phone build (RPM)

```sh
voice/fetch-deps.sh        # once: voice input's prebuilt libraries (aarch64)
cjk/fetch-deps.sh          # once: Chinese input's sources (aarch64; built in the RPM)
sfdk config target=SailfishOS-5.1.0.11-aarch64
sfdk build                 # RPM in RPMS/
```

Local builds carry a pre-release suffix in the spec's `Version`
(`0.1.0~alpha1`); only CI release builds have the plain version. A version
with a `~` also gets `PARROTFISH_DEVTOOLS=ON` (the spec decides): `pf-query`
and the benchmarks in `/usr/libexec/parrotfish-keyboard/`, with their test
sentences. Release builds leave them out.

Six packages: `parrotfish-keyboard` (no dictionaries), and five noarch
language packages, four named by script, `parrotfish-keyboard-languages-latin`,
`parrotfish-keyboard-languages-latin-experimental` (the Latin languages
marked experimental in `data/rules/*.language`), `-languages-cyrillic` and
`-languages-greek` (`parrotfish-languages-*` until 1.2, which they
obsolete), and on
aarch64 `-languages-chinese` (the pinyin data, `-DPARROTFISH_CJK_PACKAGE_DATA`
from `cjk/data/`, which `tools/pf rpm` and CI fetch from the published
release); the spec's file lists come from
`languages.json` (`tools/split-languages.py`, which also writes each
dictionary's record, `CODE.pfd.sha256`). On aarch64 the keyboard package
also holds voice input: the helper, sherpa-onnx and onnxruntime (private
copies in `/usr/lib64/parrotfish-keyboard-voice`, neither provided nor
required) and Silero VAD; it obsoletes the voice package of 1.3. The
keyboard shows the microphone only once the model is downloaded
(`~/.local/share/parrotfish-keyboard/voice/`).

Dictionaries come from a language package or from the settings, which
download them into `~/.local/share/parrotfish-keyboard/dictionaries/`
(`CODE.pfd` and its record, written last). `Languages` (plugin) knows
every language of `languages.json` and where its dictionary is; the
engine tries this release's file first (the record matches the pinned
hash), a download before a package's, and the next one if one is refused.
The settings tell the keyboard about a download or a delete through the
dconf key `dictionaries-changed`. With no dictionary, or only refused
ones, the empty suggestion bar says so (`PredictionEngine`'s
`dictionaryProblem`). A language package requires
`parrotfish-keyboard` and `parrotfish-dictionary-format = N`, which the
keyboard provides (the spec's `dictformat`, checked against the engine's
`FormatVersion` by ctest `spec`). The keyboard doesn't require a
language package (one file at a time, from the Files app, neither could be
installed first).

### Publishing dictionaries

The dictionaries build byte for byte the same on every machine. Each one
the settings can download is pinned in `data/dictionaries.json`: the
GitHub release that holds it (`languages-N`, never the latest release)
and the SHA-256 of the compressed and the unpacked file; `languages.json`
gets them as each language's `download`. Test `dictionaries-pinned` fails
when a built dictionary isn't the pinned one. Then, before the next
keyboard release: **Actions > Languages > Run workflow** with the next tag
(`.github/workflows/languages.yml`): it builds the dictionaries, publishes
the changed and new ones as that release with the licence texts (the
language packages follow, see "Making a release"), and
keeps the updated `data/dictionaries.json` as the artifact `pinned`;
commit it. Unchanged dictionaries keep their release, so a keyboard
update downloads nothing for them. The same by hand:
`tools/data/languages-release.py prepare build/data data/dictionaries.json
languages-N out/`, then `gh release create languages-N out/* --latest=false`.
The licence texts go as `THIRD-PARTY.md` and one `licenses.zip`.

The pinyin data is pinned the same way in `data/chinese.json` (release
`chinese-N`, the four files' SHA-256, compressed and unpacked; test
`chinese-pinned`). When the data changes (`tools/data/build-chinese.sh`):
`tools/data/chinese-release.py prepare DATA_DIR data/chinese.json chinese-N
out/` updates the pins locally; commit them, then run the Languages
workflow with the tag `chinese-N`: it builds the data with libime's tools,
checks it against the pins and publishes it with the licence texts; commit
its artifact `pinned` if it differs (the compressed files' hashes).
`chinese-release.py fetch` gets the data back into `cjk/data/` for the
offline package.

## Continuous integration and releases

`.github/workflows/checks.yml` runs on every push and pull request:
`tools/qt56-scan.sh`, `reuse lint`, then the build and `ctest` in an
Ubuntu 24.04 container (Qt 5.15; the QML tests draw in software, no
OpenGL). It keeps the dictionaries it built as the artifact
`dictionaries`.

Making a release:

1. On the release branch (`dev/<major.minor>`): one commit per feature, each
   with its `CHANGELOG.md` bullet under `## <version> (unreleased)`. Then a
   release commit: `Version:` in `rpm/parrotfish-keyboard.spec` with no `~`
   suffix, and the entry's heading dated, `## <version> (date)`. Push the
   branch.
2. On GitHub: **Actions > Release > Run workflow**, from the release branch.
   `.github/workflows/release.yml` checks that the version has no `~`, that
   `v<Version>` doesn't exist, that `CHANGELOG.md` has its entry and that
   `main` can fast-forward to the commit. It runs the checks, then builds
   the RPMs for aarch64 and armv7hl against the Sailfish OS 5.1.0.11 SDK
   targets with the checks' dictionaries in `prebuilt/`. It checks every
   package with `rpm -K` and signs its build provenance (`gh attestation
   verify FILE --repo OWNER/NAME` checks it). Finally it drafts
   the release `v<Version>` for that commit, with the two
   `parrotfish-keyboard` RPMs and the
   exact sources of Chinese input's libraries with `cjk/patches/` attached
   (the LGPL wants them from the same place). The
   release text is the changelog entry (`ci/release-notes.sh <version>`)
   and the language packages' links, followed by GitHub's generated notes.
3. If it fails: fix it on the branch, delete the draft if there is one,
   push and run it again. `main` hasn't changed.
4. If it works: fast-forward `main` (`git push origin dev/<major.minor>:main`),
   try the draft's RPMs on a phone (the language packages: the run's
   artifact `rpm-aarch64`), then publish the draft. Publishing
   creates the tag `v<Version>` on that commit and starts
   `.github/workflows/language-packages.yml`: it adds the run's language
   packages (the aarch64 build's) to the newest `languages-N` and to
   `chinese-N`, where they are missing. They come from the run's artifact
   `rpm-aarch64`, which GitHub keeps for 90 days: don't delete the run
   before publishing. If it fails, re-run it in Actions: it adds only what
   is missing.

Never add an RPM to a `languages-N` or `chinese-N` release before the
keyboard release is published: Harpoon installs the RPMs of the newest
published release that has any, whether it is the latest or not. A
release that has a language package keeps it: a change to the packages
alone (a language leaving `experimental`, a `Conflicts:`) reaches users
with the next `languages-N`.

The RPM builds use the community Sailfish SDK images
([coderus/sailfishos-platform-sdk](https://hub.docker.com/r/coderus/sailfishos-platform-sdk))
through `ci/build-rpm.sh`, which also runs locally with Docker:

```sh
ci/build-rpm.sh aarch64      # or armv7hl; RPM in out/ (the image is about 3 GB)
```

For aarch64 it runs `voice/fetch-deps.sh` and `cjk/fetch-deps.sh` first.

With dictionaries in `prebuilt/` (copy `build/data/*.pfd` and
`build/data/inputs.sha256` there), the RPM's build copies them instead of
building them under emulation.

## Packaging for SailfishOS:Chum

Anyone with an account on the Sailfish OS build service can package
Parrotfish for [SailfishOS:Chum](https://github.com/sailfishos-chum/main);
the spec is ready for it. The package's `_service` points `tar_git` at this
repository, pinned to a release tag (`v<Version>`) or its commit:

```xml
<services><service name="tar_git">
  <param name="url">https://github.com/ccontino84/parrotfish-keyboard.git</param>
  <param name="branch">main</param>
  <param name="revision">v1.0.0</param>
</service></services>
```

- `tar_git` takes the version from the tag (dropping the `v`) and leaves
  `rpm/` out of the sources: nothing in the build reads `rpm/`
  (`tools/split-languages.py` is outside it for that reason). The test
  builds' developer tools stay out, as the version has no `~`.
- The dictionaries are built from `data/` during the build (no `prebuilt/`),
  so it takes longer than the RPMs from GitHub; nothing is downloaded.
- No voice input and no Chinese input: their libraries or sources can't be
  downloaded during the build (the spec's `voice` and `cjk` are 0 with
  `_chum`).
- One spec; Chum builds the keyboard and its Latin, Cyrillic and Greek
  language packages. Each `%description` ends with Chum's metadata, so
  they show up in the Chum app;
  a language package installs the keyboard, which needs no language
  package (as above).
- Tested on Sailfish OS 5.1 and 5.2 (aarch64; armv7hl builds, untested).
  Older targets can be disabled in the package's meta.
- After each release, the package maintainer moves `revision` to the new
  tag.

## Dictionary data

Where each source was taken from, the rules files and how to regenerate
the generated lists: [data/README.md](data/README.md).
