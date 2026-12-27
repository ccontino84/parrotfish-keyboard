<!--
SPDX-FileCopyrightText: 2026 ccontino84
SPDX-License-Identifier: LGPL-2.1-or-later
-->

# Parrotfish Keyboard

Better typing for the Sailfish OS keyboard, in several languages at once.

**Why Parrotfish?** Writing in more than one language on Sailfish means
switching keyboards again and again, often in the middle of a sentence.
Parrotfish follows the language you are writing instead. And it stays just
a keyboard: fully open source, it changes nothing in the system, never
goes online by itself (the only network access is a download you start in
the settings: a language, the Chinese data or the speech model), and leaves out everything
that isn't about typing.

What it adds to Jolla's keyboard:

- **Your languages, word by word.** Pick them in the settings, and
  download more there: suggestions, corrections and learning follow the
  language of each word, so one message can mix them.
- **Suggestions, autocorrect and learning.** Corrections (even of two words
  typed without a space) and next words, improved by what you type, learned
  only on the phone. One Backspace undoes a correction, and one you keep
  undoing stops. Four strengths, from Strong (also fixes real words typed by
  mistake) to Off. Put the cursor right after a word to correct it.
- **Swipe typing** (off by default): swipe over the letters of a word, and
  pick another word from the bar if needed; circle a key for a double
  letter.
- **Emoji.** A button at the end of the suggestion bar opens an emoji
  panel, with your recent emoji first, skin tones and gender forms on long
  press, in colour. Type an emoticon such as `:-)` and the button offers
  its emoji.
- **Clipboard history.** Pull the suggestion bar to the right for the last
  ten texts you copied: tap one to paste it, long-press it to remove it.
  *Typing aids* has a switch for it.
  Text copied from a password field shows as dots and leaves the bar after
  a minute. Other copies of a password are ordinary text: from a field
  that shows it (the eye button) once you have left it or in the browser,
  and from most password managers, whose mark Sailfish OS doesn't pass on.
- **Voice input,** recognised on the phone (aarch64): hold the spacebar and lift the finger on the microphone. The
  text appears as you speak, phrase by phrase, and is typed when you tap ✓.
  Tap or drag over words and say the replacement; undo takes back the last
  change. The speech model, NVIDIA's Parakeet (670 MB), is downloaded once
  from the settings. It picks the language by itself: in our tests it works
  well in Croatian, Czech, Dutch, English, Finnish, French, German, Italian,
  Polish, Portuguese and Spanish, less well in Danish, Romanian, Slovenian
  and Swedish; Catalan, Norwegian, Serbian and Vietnamese aren't supported.
- **Chinese pinyin** (simplified, aarch64): the *Auto (拼音)* layout turns
  the letters you type into characters, with the candidates in the bar
  (all of them in a grid), next characters after each pick, and learning
  from what you pick. Space takes the first candidate, Return the letters
  as typed. The data (35 MB) is downloaded from the settings, or installed
  with `parrotfish-keyboard-languages-chinese`.
- **Vietnamese** (experimental), typed in Telex or without the marks, with
  the Latin keyboards: `tieengs` stays in the field, the bar shows *tiếng*,
  and Space writes it. With autocorrect off, only a tap in the bar does.
- **Typing aids,** each one on or off: automatic capitals, a period on
  double space, emoticons replaced by their emoji, a long press that
  selects your language's most used accent, and offensive words treated as
  any other. For French, a space before ! ? : ; (under French in
  *Typing languages*).
- **Gestures,** each one on or off: a drag left from Backspace deletes
  whole words (back right brings them back, and a tap on the bar
  afterwards), and the swipe between keyboards can be turned off.
  Experimental, off by default: a slide sideways on the spacebar moves the
  cursor (not in Android apps).
- **Eight arrangements,** with Jolla's keys: QWERTY, QWERTZ and AZERTY for
  any Latin-script language; one Cyrillic layout, ЙЦУКЕН for Russian and
  Ukrainian, ЯВЕРТЪ (phonetic) for Bulgarian and ЉЊЕРТЗ for Serbian (a globe
  key switches between them, or *Keys* in Typing languages keeps one);
  Greek; and pinyin for Chinese.
  Optional language keys put the most used accented letters of the
  language you are typing on keys of their own (å ö ä for Swedish, ł ę ż
  for Polish), and change with it. A dot marks the keys with more
  characters; a long press (its delay can be set) shows your languages'
  accents first, and the sticky key keeps the last sign you picked (at
  first your language's own letter, ñ for Spanish or ç for Catalan). Digits
  come in a number row or as a numpad on the ?123 page, with their
  superscripts and fractions on a long press.
- **Customizable, and at home on Sailfish:** it looks like Jolla's keyboard,
  and key fill, border, highlight, height, spacing, the width of the space
  key, the digits and hints can be changed, with a live preview.

Languages: Czech, Dutch, English, Finnish, French, German, Italian,
Norwegian Bokmål, Polish, Portuguese (Brazil and Portugal), Romanian,
Slovenian, Spanish, Swedish. Experimental: Catalan, Croatian, Danish,
Serbian (in Latin letters), Vietnamese. In other scripts: Russian, Chinese
(simplified, pinyin); experimental: Bulgarian, Greek, Serbian (in Cyrillic
letters), Ukrainian. The experimental ones have too little public text to
build or test them as well as the others, or no native speaker has tried
them yet; feedback is welcome. The settings are translated into all of them
but Bulgarian, Catalan, Serbian and Vietnamese.

**Status:** 1.7. Tested on Sailfish OS 5.2 (aarch64);
the 32-bit build (armv7hl) is untested, reports are welcome.

## Install

1. From the
   [latest release](https://github.com/ccontino84/parrotfish-keyboard/releases/latest),
   download `parrotfish-keyboard-<version>` for your device: `aarch64` for
   most current devices (with voice input), `armv7hl` for 32-bit
   installations.
2. In **Settings > Untrusted software**, turn on *Allow untrusted software*.
3. Open the downloaded file (from the browser's downloads or the Files app)
   and install it. The keyboard restarts by itself.
4. In **Settings > Text input > Keyboards**, turn on the Parrotfish layout
   for your arrangement, for example *Auto (QWERTY)*, and *Auto (Кириллица)*
   or *Auto (Ελληνικά)* for Cyrillic or Greek, *Auto (拼音)* for Chinese
   (aarch64). The *Auto* layouts are at the
   top of the list. Each one types the languages of its alphabet. Switch
   to it as to any other keyboard: long-press the spacebar, or swipe.
5. Its settings are under **Settings > Text input**, in the Parrotfish
   section. In *Typing languages*, tap the languages you type in to
   download them (up to 7 MB each; Chinese 35 MB). For voice input, download
   the speech model in *Voice input* (Wi-Fi is better).

**Language packages** are the other way to get the languages, for
example to set up several phones or one that is rarely online. The text of
the latest release links to them; install them after the keyboard. They
change only with the dictionaries, so most keyboard updates need no new
ones. There are five:
`parrotfish-keyboard-languages-latin` (Czech,
Dutch, English, Finnish, French, German, Italian, Norwegian, Polish,
Portuguese, Romanian, Slovenian, Spanish, Swedish),
`parrotfish-keyboard-languages-latin-experimental` (Catalan, Croatian,
Danish, Serbian in Latin letters, Vietnamese),
`parrotfish-keyboard-languages-cyrillic` (Bulgarian, Russian, Serbian,
Ukrainian),
`parrotfish-keyboard-languages-greek` and, with the aarch64 builds,
`parrotfish-keyboard-languages-chinese`. A language downloaded in
the settings is used instead of the package's.

**Upgrading** works the same way: install the new RPM over the old one.
A language that is on and has a newer dictionary is listed under *Updates*
in *Typing languages*.
Your settings and learned words are kept. Voice input is part of the
keyboard since 1.4: the update replaces the old voice package by itself.

With Developer mode, the same from a terminal:

```sh
devel-su pkcon install-local parrotfish-*.rpm
```

[Harpoon](https://github.com/JuhaniLehtimaeki/Harpoon) installs the
keyboard too; the languages then come from the settings. Since 1.5.2 the
packages carry a signed build provenance, so its *Check build provenance*
can be set to *Refuse unless verified*.

## Uninstall

From a terminal (Developer mode):

```sh
devel-su pkcon remove parrotfish-keyboard-languages-latin-experimental   # if installed
devel-su pkcon remove parrotfish-keyboard-languages-latin                # if installed
devel-su pkcon remove parrotfish-keyboard-languages-cyrillic parrotfish-keyboard-languages-greek   # if installed
devel-su pkcon remove parrotfish-keyboard-languages-chinese              # if installed
devel-su pkcon remove parrotfish-keyboard
```

Settings stay in dconf; learned words, downloaded languages and the speech
model in your home directory. To remove them too:

```sh
dconf reset -f /apps/parrotfish-keyboard/
rm -r ~/.local/share/parrotfish-keyboard
```

## Safety and privacy

- **Nothing leaves the phone.** The keyboard itself never connects to the
  internet. The only access is a download you start in the settings:
  languages from Parrotfish's GitHub releases, the speech model from
  Hugging Face. A separate program downloads them, and accepts only the
  files this version lists, checked by SHA-256. GitHub and Hugging Face
  see the download, as for any download. Speech is recognised on the
  phone, by a process that can't use the network; the audio is neither
  sent nor saved. Pinyin is converted the same way, in a process of its
  own that can't use the network.
  Learned words are stored only on the phone. *Clear all learned data*, in
  the settings, removes them. Recent emoji are kept with the settings; a
  long press in the panel removes one. The clipboard history is kept only
  in memory, and can be switched off.
- **No system file is changed.** Parrotfish adds its own layouts, handler
  and settings to the stock keyboard. Jolla's own layouts are left as they
  are.
- **No root, no extra permissions.** It installs like any app and runs
  entirely as your user, inside Jolla's keyboard: no system services, no
  programs that run as root, no added permission rules.
- **Bug reports:** double-tap the version in Parrotfish's settings, then
  *Report a bug*. It opens a GitHub issue and fills in diagnostics: the versions, the keyboards and settings in use, and
  counts of learned data, and the format names of what is on the clipboard.
  They contain no words you typed or copied. You see the report before
  sending it.

## Development

Building, testing, and how it works inside: [DEVELOPMENT.md](DEVELOPMENT.md).
The published methods behind each engine feature: [docs/prior-art.md](docs/prior-art.md).
Adding a typing language: [docs/adding-a-language.md](docs/adding-a-language.md).
Third-party data and its licences: [THIRD-PARTY.md](THIRD-PARTY.md).

This project is developed with AI assistance.

## License

GNU Lesser General Public License, version 2.1 or (at your option) any later
version (LGPL-2.1-or-later), see [LICENSE](LICENSE). Parts adapted from
Jolla's keyboard are also under BSD-3-Clause (its Bulgarian layout's rows
under BSD-2-Clause). The dictionaries are built
from the Android Open Source Project's wordlists (Apache-2.0) and from
sentences of Mozilla Common Voice (CC0) and Tatoeba (tatoeba.org, CC BY 2.0
FR), with lexicons and corpus counts for Bulgarian, Catalan, Finnish, Polish,
Serbian, Slovenian, Ukrainian and Vietnamese.
Chinese input uses libime and fcitx5's utility library (LGPL-2.1-or-later)
and fcitx's pinyin data: see [THIRD-PARTY.md](THIRD-PARTY.md).
Copyright (c) 2026 [ccontino84](https://github.com/ccontino84).
