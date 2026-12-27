<!--
SPDX-FileCopyrightText: 2026 ccontino84
SPDX-License-Identifier: LGPL-2.1-or-later
-->

# Changelog

## 1.7.0 (2026-12-27)

### New

- **Clipboard history.** The bar keeps the last ten texts you copied.
  - Pull the bar to the right to see them. A small arrow at the edge shows
    that there are more.
  - Tap a text to paste it. Long-press it to remove it.
  - Long-press the paste button to clear them all.
  - They are kept in memory only, never saved.
  - You can turn it off in *Typing aids*.
- **Vietnamese** (experimental), on the QWERTY, QWERTZ and AZERTY keyboards.
  Turn it on in *Typing languages*.
  - Type in Telex. `tieengs` stays in the field while the bar shows *tiếng*;
    Space then writes *tiếng*. With autocorrect off, tap the word in the bar
    instead.
  - You can also type without the marks. The keyboard then guesses them, but
    it is wrong more often.
  - The language keys are ê ô ư đ ơ.
  - *Tone placement* chooses between *hòa, thủy* and *hoà, thuỷ*. It shows
    under Vietnamese in *Typing languages* when Vietnamese is on.
- **Serbian** (experimental), in both alphabets, with ekavian and ijekavian
  words.
  - *Srpski*: Latin letters, on the QWERTY, QWERTZ and AZERTY keyboards. The
    language keys are š č ć ž đ.
  - *Српски*: Cyrillic letters, on the Cyrillic keyboard, with the Serbian
    keys (љ њ е р т з).
- **Suggest offensive words**, a new switch in *Typing aids*. It is off by
  default. When it is on, offensive words are treated like any other word.

### Improved

- **Copied passwords.** A text copied from a password field shows as dots in
  the bar. It leaves the bar after a minute; its background shrinks to show
  the time left. You can still paste it with the app's own *Paste*.
- **More suggestions.** A small arrow at the right end of the bar shows that
  there are more.
- **Deleting with a drag from Backspace.** The paste button now stays in the
  bar, next to the deleted text. The deleted text has more room.
- **Chinese** can be switched off in *Typing languages*, like every other
  language. *Auto (拼音)* then types plain letters.
- **French:** *Space before ! ? : ;* has moved to *Typing languages*. It shows
  under French when French is on.
- **Fewer words count as offensive**, in every language: only strong
  profanity and slurs.
  - Ordinary words that were marked by mistake are suggested, corrected to
    and swiped again: *naked* in English, *kommen* in German, *perro* in
    Spanish. So are words about the body or sex.
  - The dictionaries know more swear words, so these are no longer corrected
    to something else.
  - With *Suggest offensive words* off, an offensive word is still suggested
    once you have typed it three times. Autocorrect never writes it for you.
- **Dictionary updates.** Every language except Chinese has one, 2 to 7 MB
  each. Greek also gets a few more next words. *Updates*, in *Typing
  languages*, now lists only the languages that are on.

### Fixed

- Swiping to another keyboard could stop working until you pressed a key.
  This happened after opening the spacebar's menu with the slide on the
  spacebar turned on, or when the system took over a touch that began on
  Backspace, the spacebar or a letter.
- In split landscape, the suggestions covered the voice input panel.
- After a failed or stopped download, the next try could end with
  *A downloaded file was damaged*.

## 1.6.2 (2026-12-24)

### Fixed

- Bulgarian, and on some phones Russian and Ukrainian: the letters could
  become narrow after the phone was turned while the keyboard was closed.
- *Auto (拼音)* typed `，` and `。` in password fields.
- The field to try the keyboard in, on the settings pages: a long press
  selects a word, and a tap elsewhere after it no longer removes letters.
- Terminals in Android apps (Termux, Termius): the letters show as you type,
  Backspace works on them, and nothing is autocorrected or learned (based
  on DaDosDude's patch, issue #3).

## 1.6.1 (2026-12-22)

### New

- **Single key** (*Layout*, *Language keys*; the default while the sticky
  key is on): one key after L (after N on AZERTY) with the letter your
  language needs most, such as ñ, ç or é, or an apostrophe. With the
  sticky key on, the sticky key shows it. Settings you changed stay as
  they are.
- **Side** (*Layout*): the sticky key and the language keys go to the
  right or the left together.
- Language keys for Spanish (ñ) and Catalan (ç); in Catalan, long-press
  L for l·l.

### Improved

- Symbol pages with the language keys: each sign once, % back with the
  numpad, the same pages on either side.
- With a language key or the sticky key in the bottom row, comma and
  period are as wide as the letters.
- A language key's long press shows only the other accents of its letter.
- Long-press menus open after 400 ms (was 500), unless you set a delay.
- Settings: *Typing* shows whether swipe typing is on; *Key highlight*,
  *Sticky key* and *Space before ! ? : ;* can always be set.
- AZERTY without the sticky key has Jolla's ç after N.

### Fixed

- The sticky key sometimes didn't keep a pick from its long press.
- AZERTY: the bottom row no longer shifts when the sticky key is turned
  on or off.
- Termux with `enforce-char-based-input`: Backspace works (issue #3).

## 1.6.0 (2026-12-20)

### New

- **Swipe typing** (*Typing*, off by default): swipe over the letters of a
  word; the other likely words are in the bar. Circle a key for a double
  letter. It works in search fields and address bars too. While it is on,
  a swipe no longer switches keyboards: long-press the spacebar instead.
- **Bulgarian** (experimental), with the keys of Jolla's phonetic
  Bulgarian layout (ЯВЕРТЪ; Shift on ь types ѝ); ѝ is also on и's long
  press. Download it in the settings, or install
  `parrotfish-keyboard-languages-cyrillic`.
- **One Cyrillic layout,** *Auto (Кириллица)* in place of *Auto (ЙЦУКЕН)*:
  it shows the keys of the Cyrillic language you type in, and with more
  than one a key on the keyboard switches between them; *Keys* in Typing
  languages keeps one set. The spacebar shows which keys are on.
- Catalan, as an experimental language, on QWERTY with its accented letters
  on the language keys. For l·l, long-press L for the dot, or leave it out:
  collegi becomes col·legi.

### Improved

- Swedish, Norwegian Bokmål and Romanian are no longer experimental, and
  Greek and Croatian get better too: more words and better next-word
  suggestions (Romanian: the suggestions), learned from news and
  parliament text (downloads of 2.7–5.3 MB). If you use language packages, update both Latin
  ones together: Swedish, Norwegian and Romanian are now in
  `parrotfish-keyboard-languages-latin`.
- A word of another of your typing languages keeps the accents you typed
  (está is no longer changed to està in Catalan text).
- Cyrillic and Greek type only the phone's language (or Greek, the only
  one) until you turn on others; with all of an alphabet's languages off,
  its layout is a plain keyboard, without suggestions.
- On the Cyrillic layout the bottom row's signs are as wide as the
  letters, which leaves a wider spacebar, and ?123 and Enter follow the
  space key width setting too.

## 1.5.3 (2026-12-16)

### New

- **Slide on the spacebar to move the cursor** (*Gestures*):
  experimental, off by default, not in Android apps.
- **Key highlight** (*Appearance*): *Off*, *Subtle* (the new default) or
  *Strong* (as before), for the language keys and the numpad.

### Improved

- The settings have a *Gestures* page, also for the Backspace drag and the
  swipe between keyboards.
- *Auto (拼音)* stays on in password, e-mail and web address fields, and
  types plain letters there.

### Fixed

- Some apps: a password shown with the eye button was treated as normal
  text, and could be learned.
- A drag from Backspace right after a swipe to another keyboard switched
  keyboards again.
- Android apps: Backspace after an undone correction brings back the
  word's suggestions.
- No more emoji in password fields in split landscape.
- *Learned words*: forgetting a word could lose the ones learned just
  before.

## 1.5.2 (2026-12-10)

### Improved

- Finnish is no longer experimental: more words and better next-word
  suggestions, learned from news and parliament text (download about 7 MB).
  If you use language packages, update both Latin ones together: Finnish
  is now in `parrotfish-keyboard-languages-latin`.
- Language updates are listed at the top of *Typing languages*.
- Harpoon installs just the keyboard, also with *Check build provenance*
  set to *Refuse unless verified*. The language packages are now on the
  dictionaries' releases, linked from each keyboard release.

## 1.5.1 (2026-12-10)

### New

- After a drag from Backspace, the bar shows what it deleted: a tap puts
  it back (in split landscape, the middle column). It goes with the next
  key.
- A long press on a digit (number row and numpad) shows its superscript
  and 1/n (⁵ ⅕); the other fractions are behind ›.

### Fixed

- Sailfish Browser on Sailfish OS 5.2 no longer loses the second letter
  of words on web pages.
- Web pages that change a word while you type it (a username made lower
  case) no longer lose letters.
- *Swipe to switch keyboards* off now holds in every field, also in
  search, address, e-mail and password fields.
- In split landscape, the column of a Backspace drag fades out when the
  text goes on below it.

## 1.5.0 (2026-12-06)

### New

- **Chinese pinyin** (simplified, aarch64): the *Auto (拼音)* layout turns
  the letters you type into characters. The candidates are in the bar,
  all of them in a grid behind …; a tap takes one, or a part of the
  reading (Backspace undoes it). Space takes the first candidate, Return
  the letters as typed, and next characters follow each pick. It learns
  from what you pick, with the shared learning setting, and *Learned
  words* lists and clears it. The data (35 MB) is downloaded in *Typing
  languages*, or installed with the new package
  `parrotfish-keyboard-languages-chinese`. Conversion runs in a process of
  its own that can't use the network. Password, e-mail and URL fields get
  the letters as they are.
- **Drag Backspace to delete words** (Layout page, on by default): slide
  left from Backspace and the words before the cursor go one by one as
  the finger moves; back right brings them back; lifting keeps the text
  as it is. The bar shows what is being deleted. A tap and a hold work as
  before.

### Fixed

- Android apps (Firefox, web pages): words were rewritten or doubled
  while typing, and Backspace could stop or bring deleted words back.
  Corrections, picks and undo are now one change for the app.
- The emoji button is back in fields that turn suggestions off, such as
  search boxes in the Sailfish Browser (not in password fields).
- *Learned words*: *Clear one language* did nothing.
- Chinese, Japanese or Korean characters were taken back as a word
  (underlined) by Backspace or the cursor after them.
- Labels that shrink to fit (‰, the language keys) no longer run over
  the key's edges with a large key spacing.
- A script error in a key no longer leaves the keyboard stuck with every
  key acting as a long press.

### Improved

- Voice input's helper quits after a minute unused instead of five, also
  counting the time the phone sleeps; the model loads again in the
  background while the microphone already records.
- The packages and releases name the licences of Chinese input's
  libraries, and each release carries their exact sources.

## 1.4.2 (2026-12-02)

### Improved

- **Polish typed without diacritics:** l now finds ł as an accent-less
  letter, as a finds ą (bylo → było, wlasnie → właśnie, zolw → żółw). The
  same for đ in Croatian (medu → među).
- When the letters you typed have more than one accented form, all of them
  come right after the first suggestion (laka → łąka, łąką).
- Polish dictionary: about 120,000 more word forms (wyjrzeć, głosowaliśmy)
  from the SGJP inflection data, and next-word data from the National
  Corpus of Polish. The Polish download grows from 2.5 to 4.5 MB.
- Updated dictionaries for Polish, Croatian, French and Slovenian: update
  them in *Typing languages*.

## 1.4.1 (2026-11-29)

### New

- **Accent on long press** (Typing aids, off by default): a long press on
  a letter selects the most used accent of the language you are typing in
  (è in Italian, ä in German), so releasing types it. Moving the finger
  selects as before; the menu's order doesn't change.
- **Long-press menu delay** on the Typing page: how soon the long-press
  menus open (250–800 ms, 500 by default, as before), on Parrotfish's
  keys, the emoji key and the spacebar.

### Fixed

- *Typing languages*: turning on a third language turned off the others.
- With no language installed for a layout's alphabet, a long press shows
  all of a key's accents directly, not only ›.
- Android apps: a word still underlined when you switched apps or closed
  the keyboard was deleted, or typed twice, by the next key.

### Improved

- Dutch: ë comes before é in the long-press order (corpus counts).
- The new settings texts were translated without native speakers:
  corrections are welcome.

## 1.4.0 (2026-11-24)

### New

- **Languages from the settings:** *Typing languages* lists every
  language; tap one to download it (twice on mobile data), and update or
  delete it there. The keyboard itself still never goes online: these
  downloads are the only network access, checked by SHA-256. The language
  packages remain as the other way to install languages.
- **Cyrillic and Greek:** *Auto (ЙЦУКЕН)* for Russian and Ukrainian
  (experimental), with a globe key to switch between them, and *Auto
  (Ελληνικά)* for Greek (experimental). Download them in the settings, or
  install the new packages `parrotfish-keyboard-languages-cyrillic` and
  `-greek`.
- **Numpad** on the ?123 page: *Digits*, on the Layout page.
- **Correct a word** by putting the cursor right after it. In Android
  apps, a replacement can leave an extra space.

### Improved

- Typos with other languages' accents (à in Dutch text) are corrected.
- Voice input is part of the keyboard (aarch64): the update replaces the
  voice package and keeps the speech model.
- Each layout remembers its last language.
- *Typing languages* is grouped by alphabet; an alphabet whose layouts
  are all off is off too.
- *Look & feel* is now *Appearance*; *Swipe to switch keyboards* is on
  the Layout page.
- *Space before ! ? : ;* applies to French text only; the sticky key is
  for the Latin layouts.
- The settings are translated into Russian, Ukrainian and Greek.

The Latin language packages are unchanged apart from the version. The new
settings texts were translated without native speakers: corrections are
welcome.

## 1.3.0 (2026-11-17)

### New

- **Voice input,** recognised on the phone, in a new optional package,
  `parrotfish-keyboard-voice` (aarch64). Hold the spacebar and lift the
  finger on the microphone: the text appears phrase by phrase as you speak,
  and ✓ types it. Tap or drag over words and say the replacement; undo
  takes back the last change, and shows what it would change while you hold
  it. The mic button pauses and resumes.
- The speech model (NVIDIA Parakeet TDT 0.6B v3 as post-trained by
  Moondream, 670 MB, CC BY 4.0) is downloaded once from the new *Voice
  input* settings page, with a warning on mobile data. This download is the
  only network use in Parrotfish: the recognizer itself can't use the
  network, and the audio is neither sent nor saved.

### Improved

- **Automatic capitals can be turned off,** in *Typing aids*. Off, the
  next-word suggestions at the start of a sentence keep their usual case
  too.

The changes are in `parrotfish-keyboard` and the new
`parrotfish-keyboard-voice`; the language packages are the same as 1.2.2's
apart from the version. The new settings texts were translated without
native speakers: corrections are welcome.

## 1.2.2 (2026-11-14)

### Improved

- **A Layout page in the settings,** between Typing and Look & feel. The
  number row, the language keys and the sticky key move there from Look &
  feel, as they change which keys the keyboard has; your settings are
  kept.
- With language keys on but none of your typing languages using any, the
  setting now says so, instead of seeming to do nothing.

### Fixed

- After rotating the phone, the keys could keep the wrong widths until a
  size setting was changed (when portrait and landscape had the same key
  height).
- 1.2.1's notes said that Harpoon installs all three packages: for now it
  installs only the keyboard. Install the language packages as the README
  says.

The changes are in `parrotfish-keyboard`; the language packages are the
same as 1.2.1's apart from the version. The new settings texts were
translated without native speakers: corrections are welcome.

## 1.2.1 (2026-11-13)

### Improved

- **The language packages are renamed** `parrotfish-keyboard-languages-latin`
  and `parrotfish-keyboard-languages-latin-experimental`, so that
  installers that take a release's packages together, such as
  [Harpoon](https://github.com/JuhaniLehtimaeki/Harpoon), install and update
  all three. Installing them replaces the packages with the old names.

### Fixed

- The package description no longer lists the QWERTY ÅÖÄ layout, gone
  since 1.1.

Install all three RPMs this time; your settings and learned words are kept.

## 1.2.0 (2026-11-13)

### New

- **Emoji:** the button at the right end of the suggestion bar opens an
  emoji panel in place of the keys, and the same button (then a keyboard)
  goes back; split landscape, which has no bar, gets an emoji key. The
  panel scrolls sideways through the groups, with the recent emoji first,
  in colour. A long press offers skin tones and gender forms (the one
  picked is remembered), or removes a recent emoji. Backspace deletes a
  whole emoji, even one made of several characters. How emoji look in an
  app is up to the app.
- **Emoticons:** after typing one such as `:-)`, `<3` or `\o/`, the emoji
  button offers its emoji, and a tap puts it in place. *Replace emoticons*
  (off by default) does it on Space instead; Backspace straight after
  brings the emoticon back.
- **Typing aids:** a new page in Typing for the helpers you can turn on
  or off. New among them, and on by default: **period on double space**,
  Space twice after a word types ". " and capitalises the next word
  (Backspace straight after goes back to one space). Also there: space
  before ! ? : ; and replace emoticons.
- **Space key width,** in Look & feel: from 82% to 118% of Jolla's
  spacebar; ?123 and Enter take the difference, and are never narrower
  than Shift.

### Improved

- **Bottom row:** comma and period are as wide as the letter keys (?123
  and Enter a little narrower), and the row stays the same with language
  keys on, so that comma and period stay easy to hit.
- **Autocorrect at the start of a text:** while the keyboard isn't sure
  of the language yet, it now fixes obvious slips (what Gentle fixes),
  instead of nothing.
- Words typed before the keyboard is sure of the language are learned in
  the language it settles on, not in its first guess.
- Words and emoji typed in the settings' preview are not kept, and a line
  under it says so.

### Fixed

- **Password fields in some apps** could be typed in as normal text
  fields (the whole word underlined) until the keyboard was switched.
- Dots typed after a picked suggestion stay together (`word...`,
  `word?!`), instead of getting a space after the first one.
- With language keys on, Danish, Finnish, Norwegian and Swedish no longer
  get an é key next to M. That place gets a language key only if one of
  your languages has a letter for it.

The changes are in `parrotfish-keyboard`; the language packages are the
same as 1.1's apart from the version, so installing all three together
keeps them in step. The new settings texts were translated without native
speakers: corrections are welcome.

## 1.1.0 (2026-11-10)

- **Language keys:** the most used accented letters of the language you
  are typing get keys of their own (å ö ä for Swedish, ł ę ż for Polish,
  é è à for French), and change with the language. Off by default, as
  they make the letters narrower (on QWERTY and AZERTY, rows of 11 keys
  instead of 10): turn them on in Look & feel, on the right or the left.
- **Auto (QWERTZ) without language keys** has no ü ö ä keys any more, and
  wider letters instead; ü ö ä are on long press, and autocorrect often
  puts them back when typed plain. Turn Language keys on for 1.0's keys.
- **The Auto (QWERTY ÅÖÄ) layout is gone:** with Language keys on and
  Swedish or Finnish typed, Auto (QWERTY) has å ö ä in the same places, and
  Danish and Norwegian get their own å æ ø there. After the update, a phone
  that had it on switches to the next keyboard in its list; if it was the
  only one, no keyboard opens until you pick one. Either way, turn on Auto
  (QWERTY) in Settings > Text input > Keyboards, and Language keys in
  Parrotfish's Look & feel.
- **New languages:** Czech, Polish and Slovenian, and Croatian as
  experimental, with their letters on long press and the settings
  translated. The Slovenian dictionary comes from the Sloleks lexicon and
  the Kres corpus (CC BY-SA 4.0), so `parrotfish-languages-latin` now
  includes CC BY-SA 4.0 data (see THIRD-PARTY.md).
- The Typing settings page has the live preview too, and both previews
  have a clear button.
- Picking a suggestion now does everything Space does: the word counts
  towards the language the keyboard follows, and the next word is
  capitalised when it should be.
- Data fixes: the word-pair counts had included the benchmarks' test
  sentences, so the next-word numbers published for 1.0 were slightly too
  high (by 0.1–0.4 points for the main languages, 2–4 for the experimental
  ones); prediction on other text is unchanged. The word lists of every
  language were regenerated, after a fix that had dropped real words also
  used in another language.

All three packages have changed: install the new keyboard and language
RPMs together. Native speakers of the new languages: corrections to the
dictionaries, the language keys and the translations are welcome.

## 1.0.0 (2026-11-08)

The first release.

- Word suggestions, next-word prediction and autocorrect with undo, in
  several languages at once, following the language word by word: Dutch,
  English, French, German, Italian, Portuguese (Brazil and Portugal) and
  Spanish; Danish, Finnish, Norwegian Bokmål, Romanian and Swedish as
  experimental. Four autocorrect strengths: Strong, Normal (the default),
  Gentle, Off. Chat shorthands (idk, btw) and abbreviations typed in
  lower case (ok, sms) are left as typed.
- Learning on the phone: your words, the words after them, and corrections
  you undo. Learned words can be seen and forgotten, per language.
- Four layouts in Jolla's list: Auto (QWERTY), Auto (QWERTZ), Auto (AZERTY)
  and Auto (QWERTY ÅÖÄ), each for any language; long-press menus with your
  languages' accents first, and a sticky key.
- Settings in Text input, translated into all the keyboard's languages:
  typing languages, autocorrect, learning, and the look of the keys with a
  live preview.
- Three packages: `parrotfish-keyboard` for your device, and the
  Latin-script languages in `parrotfish-languages-latin` and
  `parrotfish-languages-latin-experimental` (the same files for every
  device). See the README for installing.

Tested on Sailfish OS 5.1 and 5.2 (aarch64). The armv7hl build is untested:
reports are welcome. So are corrections from native speakers to the
translations and to the lists of chat shorthands (`data/rules/*.shorthands`). To report a bug: double-tap the version in Parrotfish's settings,
then *Report a bug* (it fills in diagnostics, never words you typed).
