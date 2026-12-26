# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""What the data scripts share: corpus text (words, sentences, archives),
letters and their accents, and the files they read (wordlists, word counts,
RULES_DIR/LANG.*). build-dict.py reads it too: a change here rebuilds every
dictionary.
"""

import bz2
import gzip
import html
import io
import re
import sys
import tarfile
import unicodedata
import zlib

# A word: letters with inner ' or -; Catalan's punt volat joins l·l (col·legi).
WORD = re.compile(r"[^\W\d_]+(?:(?:['\-]|(?<=[lL])·(?=[lL]))[^\W\d_]+)*")
# The same with a final apostrophe (Italian po', perche').
TOKEN = re.compile(WORD.pattern + "'?")
# A letter three times in a row (sooo).
STRETCHED = re.compile(r"([^\W\d_])\1\1")
# Also the Greek question mark (;, or the ; it normalises to) after a Greek letter.
SENTENCE_END = re.compile(r"(?:[.!?…]+|(?<=[\u0370-\u03ff\u1f00-\u1fff])[;\u037e])[\"'»”)\]]*\s+(?=\S)")

SUBST = str.maketrans({"’": "'", "ʼ": "'", "‘": "'", "`": "'", "‐": "-", "‑": "-", "ŀ": "l·", "Ŀ": "L·"})
APOSTROPHES = str.maketrans("’ʼ", "''")

# Letters without a Unicode decomposition that are typed as a plain letter
# when the keyboard lacks them or the writer skips them (Danish/Norwegian
# ø, æ; French œ; Polish ł, Croatian đ); a Greek final sigma typed inside a
# word is a slip for σ.
BASE_EXTRA = {"ø": "o", "æ": "a", "œ": "o", "ł": "l", "đ": "d", "ς": "σ"}
# Those the generated lists fold: never ø, æ, œ.
STROKE = {c: BASE_EXTRA[c] for c in "łđ"}
# Letters of their own in the languages with `no-misspellings` (sv, da, nb, fi).
OWN_LETTERS = "åäöæø"


# Letters

def strip_marks(text):
    """`text` (NFC) without the marks no letter composes with: stress marks."""
    return text if text.isascii() else "".join(c for c in text if unicodedata.category(c) != "Mn")


def normalise(text):
    """`text` with one kind of apostrophe, hyphen and l·l, NFC, without
    stress marks."""
    return strip_marks(unicodedata.normalize("NFC", text.translate(SUBST)))


def strip_accents(word, own="", strokes=STROKE):
    """`word` in lowercase, without accents; the letters in `own` stay as
    they are. As many letters as `word`."""
    s = "".join(c if c in own else unicodedata.normalize("NFD", strokes.get(c, c)) for c in word.lower())
    return "".join(c for c in s if unicodedata.category(c) != "Mn")


def accents(word, own=""):
    """How many letters of `word` strip_accents() changes."""
    return sum(1 for a, b in zip(word.lower(), strip_accents(word, own)) if a != b)


def fold(word, own="", strokes=STROKE):
    """strip_accents(), and ß as ss."""
    return strip_accents(word, own, strokes).replace("ß", "ss")


# Corpus text

def lines(path):
    """The lines of a plain text file (one sentence per line) or the
    sentences of a Tatoeba export (`id<TAB>lang<TAB>sentence`, .tsv,
    optionally .bz2)."""
    opener = bz2.open if path.endswith(".bz2") else open
    with opener(path, "rt", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            if path.endswith((".tsv", ".tsv.bz2")):
                parts = line.rstrip("\n").split("\t")
                if len(parts) < 3:
                    continue
                line = parts[2]
            yield line


def test_sentences(paths):
    """The sentences of the test sets (tests/data), left out of every count."""
    out = set()
    for path in paths:
        with open(path, encoding="utf-8") as fh:
            out.update(l.strip() for l in fh if l.strip() and not l.startswith("#"))
    return out


TEI_SEGMENT = re.compile(r'<seg [^>]*xml:lang="([^"]+)"[^>]*>(.*?)</seg>', re.S)
TEI_FILE = re.compile(r"\.TEI/\d{4}/[^/]+\.xml$")
PARLAMINT_TEXT = re.compile(r"/\d{4}/[^/]+\.txt$")


def web_sentences(path):
    """The sentences of a web corpus one word a line (srWaC's .xml.gz), of
    its paragraphs in the corpus's own language."""
    lang, own, words, glue = None, False, [], False
    with gzip.open(path, "rt", encoding="utf-8", errors="replace") as fh:
        for line in fh:
            if line.startswith("</s>"):
                if own and words:
                    yield html.unescape("".join(words))
                words = []
            elif line.startswith("<g/>"):
                glue = True
            elif line.startswith(("<corpus ", "<p ")):
                found = re.search(r' lang="([^"]*)"', line)
                if line.startswith("<corpus "):
                    lang = found.group(1)
                own = found is not None and found.group(1) == lang
            elif own and "\t" in line:
                if words and not glue:
                    words.append(" ")
                words.append(line.split("\t", 1)[0])
                glue = False


def archive_texts(path, segment_lang=None):
    """(speech, text) of a .tar.gz of the Leipzig Corpora Collection (its
    *-sentences.txt: one sentence each, speech None) or of ParlaMint: its
    plain-text speeches with their ID or, with `segment_lang`, its TEI speech
    segments in that language (speech ""); of a web corpus's .xml.gz,
    web_sentences() (speech None)."""
    if path.endswith(".xml.gz"):
        for sentence in web_sentences(path):
            yield None, sentence
        return
    with tarfile.open(path, "r:gz") as tar:
        for member in tar:
            if not member.isfile():
                continue
            if member.name.endswith("-sentences.txt"):
                for raw in io.TextIOWrapper(tar.extractfile(member), encoding="utf-8", errors="replace"):
                    yield None, raw.rstrip("\n").split("\t")[-1]
            elif not segment_lang and PARLAMINT_TEXT.search(member.name):
                for raw in io.TextIOWrapper(tar.extractfile(member), encoding="utf-8", errors="replace"):
                    fields = raw.rstrip("\n").split("\t")
                    yield fields[0], fields[-1]
            elif segment_lang and TEI_FILE.search(member.name):
                xml = tar.extractfile(member).read().decode("utf-8", errors="replace")
                for lang, text in TEI_SEGMENT.findall(xml):
                    if lang == segment_lang:
                        yield "", html.unescape(text)


def write_gz(path, text):
    """Writes `text` to a .gz without a date. A file that holds it already
    stays as it is: another zlib packs the same text differently."""
    data = text.encode("utf-8")
    try:
        with gzip.open(path, "rb") as fh:
            if fh.read() == data:
                return
    except (OSError, EOFError, zlib.error):   # none yet, or a broken one
        pass
    with open(path, "wb") as raw, gzip.GzipFile(fileobj=raw, mode="wb", filename="", mtime=0) as out:
        out.write(data)


def write_wordlist(path, lang, description, entries, scale):
    """Writes [(word, flags)], the commonest first, as an AOSP list: their f
    are those of `scale` (highest first) by rank."""
    lines = [f"dictionary=main:{lang},locale={lang},description={description},date=0,version=1\n"]
    for i, (word, flags) in enumerate(entries):
        f = scale[min(i, len(scale) - 1)]
        lines.append(f" word={word},f={f},flags={flags},originalFreq={f}\n")
    write_gz(path, "".join(lines))


# Wordlists and counts

def wordlist_entries(path):
    """The fields of each word of an AOSP wordlist (.gz or plain), `f` as a
    number, `not_a_word` as a truth value."""
    with (gzip.open if path.endswith(".gz") else open)(path, "rt", encoding="utf-8") as fh:
        for line in fh:
            if line.startswith(" word="):
                fields = dict(kv.split("=", 1) for kv in line.strip().split(","))
                fields["f"] = int(fields["f"])
                fields["not_a_word"] = fields.get("not_a_word") == "true"
                yield fields


def read_wordlist(path, misspellings=False):
    """{word: highest f} of an AOSP wordlist, its own misspellings
    (not_a_word) only if asked for."""
    words = {}
    for e in wordlist_entries(path):
        if misspellings or not e["not_a_word"]:
            words[e["word"]] = max(e["f"], words.get(e["word"], 0))
    return words


def in_lowercase(words):
    """{lowercase word: highest f} of {word: f}."""
    out = {}
    for w, f in words.items():
        out[w.lower()] = max(f, out.get(w.lower(), 0))
    return out


def read_counts(path):
    """{word: (count, spelling, its count, inner count)} of count-words.py."""
    counts = {}
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            w, c, cased, cased_count, inner = line.rstrip("\n").split("\t")
            counts[w] = (int(c), cased, int(cased_count), int(inner))
    return counts


def fit_line(points):
    """(base, slope) of the least-squares line y = base + slope x."""
    mx = sum(x for x, _ in points) / len(points)
    my = sum(y for _, y in points) / len(points)
    slope = sum((x - mx) * (y - my) for x, y in points) / sum((x - mx) ** 2 for x, _ in points)
    return my - slope * mx, slope


# RULES_DIR/LANG.*

def read_list(path):
    """The lines of a list without # comments and blank lines; [] if there
    is no such file."""
    try:
        with open(path, encoding="utf-8") as fh:
            return [l for l in (line.split("#", 1)[0].strip() for line in fh) if l]
    except FileNotFoundError:
        return []


def read_rules(rules_dir, lang):
    """The lines of LANG.rules, each split into its words."""
    path = f"{rules_dir}/{lang}.rules"
    rules = [l.split() for l in read_list(path)]
    for r in rules:
        if (r[0] == "respell" and len(r) < 3) or (r[0] == "respell-accent" and len(r) != 3):
            sys.exit(f"{path}: bad rule {' '.join(r)!r}")
    return rules


def has_setting(rules, name):
    return any(r[0] == name for r in rules)


def letters_setting(rules, name):
    """The letters of the `NAME LETTERS...` lines, in lowercase, or None if
    there are none."""
    return "".join("".join(r[1:]) for r in rules if r[0] == name).lower() if has_setting(rules, name) else None


def own_letters(rules):
    """The letters of `own-letters`: letters of their own, not accented ones
    (Russian й)."""
    return letters_setting(rules, "own-letters") or ""


def distinct_letters(rules):
    """own_letters(), and OWN_LETTERS with `no-misspellings`."""
    return own_letters(rules) + (OWN_LETTERS if has_setting(rules, "no-misspellings") else "")


def number_setting(rules, name, default=0):
    """The highest N of the `NAME N` lines, or `default` if there are none."""
    return max([int(r[1]) for r in rules if r[0] == name] or [default])


def min_freq(rules):
    """The `min-freq N` setting, or 0: build-dict.py leaves rarer entries out."""
    return number_setting(rules, "min-freq")


def respell_rules(rules):
    """[(compiled pattern, replacement, flags)] of the `respell` lines
    (find-respellings.py)."""
    return [(re.compile(r[1]), r[2], set(r[3:])) for r in rules if r[0] == "respell"]


def apply_respellings(words, rules_dir, lang):
    """{word: f} as build-dict.py makes it with LANG.respellings
    (find-respellings.py): current spellings in, with at least the old
    one's frequency; old ones out (kind `old`, not `both`)."""
    for line in read_list(f"{rules_dir}/{lang}.respellings"):
        old, new, kind = line.split("\t")[:3]
        f = words.pop(old, 0) if kind == "old" else words.get(old, 0)
        if f or new in words:
            words[new] = max(f, words.get(new, 0))
    return words
