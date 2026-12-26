#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# The data scripts (tools/data) on small made-up archives and lists:
# test-corpus-tools.py SOURCE_DIR
import gzip
import importlib.util
import io
import os
import pathlib
import re
import subprocess
import sys
import tarfile
import tempfile
import unittest

SOURCE = pathlib.Path(sys.argv.pop(1))
TOOLS = SOURCE / "tools" / "data"
sys.path.insert(0, str(TOOLS))
import corpustext  # noqa: E402

ROOT = """<teiCorpus><teiHeader><profileDesc><langUsage>
<language ident="nb" xml:lang="nb">Norsk bokmål</language>
<language ident="nb" xml:lang="en">Norwegian bokmål</language>
<language ident="nn" xml:lang="nb">Norsk nynorsk</language>
</langUsage></profileDesc></teiHeader></teiCorpus>"""
META = "Text_ID\tID\tTitle\tLang\n"


def archive(path, files):
    with tarfile.open(path, "w:gz") as tar:
        for name, text in files.items():
            data = text.encode("utf-8")
            info = tarfile.TarInfo(name)
            info.size = len(data)
            tar.addfile(info, io.BytesIO(data))


def wordlist(path, words):
    """An AOSP wordlist of {word: f}."""
    with gzip.open(path, "wt", encoding="utf-8") as fh:
        fh.write("dictionary=main:xx\n")
        for w, f in words.items():
            fh.write(f" word={w},f={f},flags=,originalFreq={f}\n")


def words(path):
    with open(path, encoding="utf-8") as fh:
        return {l.split("\t")[0]: int(l.split("\t")[1]) for l in fh}


def pairs(path):
    with open(path, encoding="utf-8") as fh:
        return {l.split("\t")[0] for l in list(fh)[1:]}


class CorpusText(unittest.TestCase):
    def test_words(self):
        self.assertEqual(corpustext.TOKEN.findall("Un po' d'acqua, col·legi, a·b 3 x-y_"),
                         ["Un", "po'", "d'acqua", "col·legi", "a", "b", "x-y"])
        self.assertEqual(corpustext.WORD.findall("un po' d'acqua"), ["un", "po", "d'acqua"])

    def test_sentence_end(self):
        split = corpustext.SENTENCE_END.split
        self.assertEqual(split("Τι κάνεις; Καλά."), ["Τι κάνεις", "Καλά."])
        self.assertEqual(split("One; two. (Three!) Four"), ["One; two", "(Three", "Four"])

    def test_normalise(self):
        self.assertEqual(corpustext.normalise("мʼясо за\u0301мок coŀlegi e\u0301"), "м'ясо замок col·legi é")

    def test_fold(self):
        self.assertEqual(corpustext.fold("Świętą Łódź øre Straße"), "swieta lodz øre strasse")
        self.assertEqual(corpustext.fold("Øre œuf", strokes=corpustext.BASE_EXTRA), "ore ouf")
        self.assertEqual(corpustext.fold("свой её", own="й"), "свой ее")
        self.assertEqual(corpustext.strip_accents("Großé"), "große")

    def test_rules(self):
        with tempfile.TemporaryDirectory() as d:
            pathlib.Path(d, "xx.rules").write_text(
                "# comment\nown-letters Й   # letters\nno-misspellings\nmin-freq 40\nrespell ôo oo always\n", encoding="utf-8")
            rules = corpustext.read_rules(d, "xx")
            self.assertEqual(corpustext.read_rules(d, "yy"), [])
        self.assertEqual(corpustext.own_letters(rules), "й")
        self.assertEqual(corpustext.distinct_letters(rules), "й" + corpustext.OWN_LETTERS)
        self.assertIsNone(corpustext.letters_setting(rules, "letters"))
        self.assertEqual(corpustext.min_freq(rules), 40)
        (pattern, new, flags), = corpustext.respell_rules(rules)
        self.assertEqual((pattern.sub(new, "enjôo"), flags), ("enjoo", {"always"}))

    def test_write_gz(self):
        with tempfile.TemporaryDirectory() as d:
            path = pathlib.Path(d, "a.gz")
            corpustext.write_gz(path, "è\n")
            made = path.read_bytes()
            self.assertEqual(gzip.decompress(made).decode(), "è\n")
            self.assertEqual(made[4:8], bytes(4))   # no date
            # Packed differently, the same text: left alone.
            other = gzip.compress("è\n".encode(), compresslevel=1, mtime=5)
            path.write_bytes(other)
            corpustext.write_gz(path, "è\n")
            self.assertEqual(path.read_bytes(), other)
            corpustext.write_gz(path, "é\n")
            self.assertEqual(gzip.decompress(path.read_bytes()).decode(), "é\n")
            path.write_bytes(made[:10] + b"\xff\xff" + made[12:])   # broken
            corpustext.write_gz(path, "è\n")
            self.assertEqual(path.read_bytes(), made)


def load(name):
    spec = importlib.util.spec_from_file_location(name, TOOLS / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class CorpusNgrams(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = pathlib.Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def ngrams(self, *args):
        subprocess.run([sys.executable, "-I", str(TOOLS / "corpus-ngrams.py"), str(self.dir / "out"), *map(str, args)],
                       check=True, capture_output=True)
        return self.dir / "out"

    def test_speech_lang(self):
        a = self.dir / "ParlaMint-NO.tgz"
        archive(a, {"ParlaMint-NO.TEI/ParlaMint-NO.xml": ROOT,
                    "ParlaMint-NO.txt/2020/d-meta.tsv": META + "d\td.u1\tt\tNorsk bokmål\nd\td.u2\tt\tNorsk nynorsk\n",
                    "ParlaMint-NO.txt/2020/d.txt": "d.u1\tVi kan ikke vente.\nd.u2\tEg kan ikkje vente.\n"})
        out = self.ngrams(a, "--speech-lang", "nb")
        self.assertEqual(set(words(out / "words.tsv")), {"vi", "kan", "ikke", "vente"})
        self.assertEqual(words(out / "other-words.tsv"), {"eg": 1, "kan": 1, "ikkje": 1, "vente": 1})

    def test_comma_below(self):
        a = self.dir / "ron_news_1M.tar.gz"
        archive(a, {"ron_news_1M/ron_news_1M-sentences.txt": "1\tŞi ţara şi oraşul.\n2\tAici e casa.\n"})
        test = self.dir / "test.txt"
        test.write_text("Aici e casa.\n", encoding="utf-8")
        out = self.ngrams(a, "--fix", "comma-below", "--exclude", test)
        self.assertEqual(set(words(out / "words.tsv")), {"și", "țara", "orașul"})
        # A test sentence written with the cedilla is left out too.
        test.write_text("Şi ţara şi oraşul.\n", encoding="utf-8")
        out = self.ngrams(a, "--fix", "comma-below", "--exclude", test)
        self.assertEqual(set(words(out / "words.tsv")), {"aici", "e", "casa"})

    def test_old_tones(self):
        a = self.dir / "vie_news_1M.tar.gz"
        archive(a, {"vie_news_1M/vie_news_1M-sentences.txt": "1\tHoà bình của tôi.\n2\tCuả tôi thuỷ.\n"})
        test = self.dir / "test.txt"
        test.write_text("Cuả tôi thuỷ.\n", encoding="utf-8")
        out = self.ngrams(a, "--fix", "old-tones", "--exclude", test)
        self.assertEqual(set(words(out / "words.tsv")), {"hòa", "bình", "của", "tôi"})

    def test_greek_question_mark(self):
        a = self.dir / "ell_news_1M.tar.gz"
        archive(a, {"ell_news_1M/ell_news_1M-sentences.txt": "1\tΤι κάνεις; Καλά είμαι.\n2\tΤι κάνεις; Καλά είμαι!\n"})
        self.assertNotIn("κάνεις καλά", pairs(self.ngrams(a) / "pairs.tsv"))

    def test_pairs_in_parts(self):
        ngrams = load("corpus-ngrams")
        text = [["a", "b", "c", "a", "b"], ["b", "c", "a"], ["c", None, "a", "b"]] * 3
        out = {}
        for limit in (1, 100):
            ngrams.PART_PAIRS = limit
            d = self.dir / str(limit)
            counts = ngrams.count(iter(text), d / "parts")
            if limit == 1:
                self.assertGreater(len(counts[4]), 1)
            ngrams.write(d, *counts)
            out[limit] = (d / "pairs.tsv").read_bytes()
        self.assertEqual(out[1], out[100])
        self.assertIn(b"a b\t9\t9\n", out[1])


class Vietnamese(unittest.TestCase):
    vi = load("vietnamese")

    def test_old_tones(self):
        self.assertEqual(self.vi.old_tones("Hoà, thuỷ, khoẻ; HOÀ cuả qúa ngừơi Ngoaì"),
                         "Hòa, thủy, khỏe; HÒA của quá người Ngoài")
        # Already in place: qu, gi, a final consonant, marked vowels; not syllables.
        same = "quý gì giá hoàn hoặc huỳnh khuỷu rượu thuở Rosé café año"
        self.assertEqual(self.vi.old_tones(same), same)

    def test_is_syllable(self):
        for w in ("người", "Nguyễn", "boong", "voọc", "cứu", "quả", "gì"):
            self.assertTrue(self.vi.is_syllable(w), w)
        for w in ("car", "teen", "ddi", "vieetj", "covid", "Đắk", "km", "año", "ça"):
            self.assertFalse(self.vi.is_syllable(w), w)

    def test_read_telex(self):
        with open(SOURCE / "tests" / "data" / "telex.tsv", encoding="utf-8") as fh:
            cases = [l.rstrip("\n").split("\t") for l in fh if l.strip() and not l.startswith("#")]
        self.assertGreater(len(cases), 30)
        for typed, word in cases:
            self.assertEqual(self.vi.read_telex(typed), None if word == "-" else self.vi.tone_key(word), typed)


class Serbian(unittest.TestCase):
    sr = load("serbian")

    def test_to_latin(self):
        self.assertEqual(self.sr.to_latin("Љубав ЉУБАВ УЊ Њ. Џон, човек, ђак и ћао web"),
                         "Ljubav LJUBAV UNJ Nj. Džon, čovek, đak i ćao web")

    def test_to_cyrillic(self):
        self.assertEqual(self.sr.to_cyrillic("Ljubav LJUBAV Njegoš, džep, đak; Washington i Müller"),
                         "Љубав ЉУБАВ Његош, џеп, ђак; Washington и Müller")
        two = "инјекција Инјектирати Танјуг конјункција надживети поджанр оджалити"
        self.assertEqual(self.sr.to_cyrillic(self.sr.to_latin(two)), two)
        one = "оџачар наџак Џаџ књига подњети коњушница пањеви"
        self.assertEqual(self.sr.to_cyrillic(self.sr.to_latin(one)), one)

    def test_web_corpus(self):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "x.xml.gz")
            with gzip.open(path, "wt", encoding="utf-8") as fh:
                fh.write('<corpus id="x" lang="sr" n="1">\n<p url="a?lang=hr" lang="sr" langdistr="sr:-0.4">\n<s>\n'
                         'Dobar\tdobar\tX\ndan\tdan\tX\n<g/>\n,\t,\tZ\nR\tr\tX\n<g/>\n&amp;\t&amp;\tZ\n<g/>\n'
                         'D\td\tX\n</s>\n</p>\n<p url="b" lang="hr">\n<s>\nTko\ttko\tX\n</s>\n</p>\n</corpus>\n')
            self.assertEqual(list(corpustext.archive_texts(path)), [(None, "Dobar dan, R&D")])

    def test_wordlists(self):
        with tempfile.TemporaryDirectory() as d:
            d = pathlib.Path(d)
            wordlist(d / "aosp.gz", {"насеље": 200, "зашто": 90, "ретко": 80, "анјон": 60, "Гугл": 50,
                                      "Шенјанг": 45, "Шењанг": 40, "ињекција": 44, "инјекција": 30})
            counts = {"je": 4000, "naselje": 200, "Google": 300, "web": 300, "kupiš": 100, "retka": 5, "g": 900, "je2": 7,
                      "John": 120, "Ćosić": 110, "online": 95, "Zoki": 90, "zoki": 8, "kockica": 85,
                      "možda": 2200, "baš": 150, "bas": 20, "nađe": 105, "nadje": 15,
                      "neću": 11, "necu": 12, "zao": 13, "žao": 700}
            wordlist(d / "english.gz", {"online": 100})
            with gzip.open(d / "srlex.gz", "wt", encoding="utf-8") as fh:
                fh.write("je\tbiti\tV\t_\tAUX\t_\t1000\t0\n")   # two readings: added up
                for w, n in counts.items():
                    fh.write(f"{w}\tx\tV\t_\tX\t_\t{n}\t0\n")
            (d / "sr_Latn.keep").write_text("# evil\nzao\n", encoding="utf-8")
            (d / "words.tsv").write_text(
                "je\t2500\t0\t0\t\nzašto\t400\t0\t0\t\nnaselje\t100\t0\t0\t\nretko\t1\t0\t0\t\n"
                "neću\t2000\t0\t0\t\nnecu\t200\t0\t0\t\nzao\t200\t0\t0\t\nmožda\t1100\t0\t0\t\n"
                "google\t150\t0\t0\t\nweb\t150\t0\t0\t\nmozda\t210\t0\t0\t\nkovid\t300\t200\t10\tKovid\n"
                "borić\t290\t200\t190\tBorić\nonline\t280\t0\t0\t\nrano\t199\t0\t0\t\n", encoding="utf-8")
            subprocess.run([sys.executable, "-I", str(TOOLS / "serbian-wordlist.py")] + [
                str(d / f) for f in ("srlex.gz", "aosp.gz", "english.gz", "words.tsv", "sr_Latn.keep", "latin.gz", "cyrillic.gz")],
                check=True, capture_output=True)

            def order(f):
                return [e["word"] for e in corpustext.wordlist_entries(str(d / f))]
            # Without mozda, nadje and necu; bas (bass) is a word of srLex, zao of
            # sr_Latn.keep. neću, hardly counted in srLex, has a tenth of its corpus count.
            self.assertEqual(order("latin.gz"),
                             ["je", "možda", "zašto", "žao", "kovid", "Borić", "neću", "Google", "web", "naselje", "baš", "John",
                              "Ćosić", "nađe", "kupiš", "online", "Zoki", "kockica", "zao", "bas", "Gugl", "anjon", "injekcija",
                              "retko", "Šenjang"])
            self.assertEqual(order("cyrillic.gz"), ["је", "можда", "зашто", "жао", "ковид", "Борић", "нећу", "насеље", "баш",
                                                    "Ћосић", "нађе", "купиш", "коцкица", "зао", "бас", "Гугл", "анјон",
                                                    "инјекција", "ретко", "Шенјанг"])
            self.assertEqual([e["f"] for e in corpustext.wordlist_entries(str(d / "latin.gz"))][:3], [200, 90, 80])


class LeipzigVietnamese(unittest.TestCase):
    def test_syllables(self):
        with tempfile.TemporaryDirectory() as tmp:
            d = pathlib.Path(tmp)
            text = (["Tên tôi là Lan, đi."] * 6 + ["Teen Lee covid ddi lê lê lê."] * 3 + ["Đắk hoà Mátxcơva tôi."] * 2
                    + ["Bar bả."])
            archive(d / "vie_news_1M.tar.gz", {"vie_news_1M/vie_news_1M-sentences.txt":
                                               "".join(f"{i}\t{s} {i}\n" for i, s in enumerate(text))})
            (d / "vi.keep").write_text("# loanwords\nMátxcơva\n", encoding="utf-8")
            subprocess.run([sys.executable, "-I", str(TOOLS / "leipzig-wordlist.py"), "vi", "log", str(d / "vi.gz"),
                            str(d / "vie_news_1M.tar.gz"), "--min-count", "1", "--loanword-min", "3",
                            "--keep", str(d / "vi.keep")], check=True, capture_output=True)
            with gzip.open(d / "vi.gz", "rt", encoding="utf-8") as fh:
                found = dict(re.findall(r"^ word=([^,]+),f=(\d+)", fh.read(), re.M))
        # No syllables: teen, ddi, Lee (Telex for the commoner tên, đi, lê), Bar
        # (for bả, as common), Đắk (seen twice) left out; covid (seen 3 times)
        # and Mátxcơva (vi.keep) kept.
        self.assertEqual(set(found), {"tên", "tôi", "là", "Lan", "đi", "lê", "covid", "hòa", "Mátxcơva", "bả"})
        self.assertGreater(int(found["tôi"]), int(found["tên"]))
        self.assertGreater(int(found["tên"]), int(found["hòa"]))


class CorpusForms(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = pathlib.Path(self.tmp.name)
        wordlist(self.dir / "list.gz", {"râu": 150, "casa": 200, "mare": 120, "ikke": 180})
        (self.dir / "rules").mkdir()
        (self.dir / "rules" / "xx.rules").write_text(
            "respell (?<=[a-zăâîșț])î(?=[a-zăâîșț]) â lower list\n", encoding="utf-8")
        counts = {"casa": 9000, "mare": 3000, "râu": 5000, "ikke": 8000, "rîu": 400, "înger": 300,
                  "ikkje": 300, "byane": 200, "vegen": 250}
        with open(self.dir / "words.tsv", "w", encoding="utf-8") as fh:
            for w, c in counts.items():
                fh.write(f"{w}\t{c}\t{c}\t0\t\n")

    def tearDown(self):
        self.tmp.cleanup()

    def forms(self, *args):
        out = self.dir / "xx.forms"
        subprocess.run([sys.executable, "-I", str(TOOLS / "corpus-forms.py"), str(self.dir / "words.tsv"),
                        str(self.dir / "list.gz"), str(self.dir / "rules"), "xx", str(out), *map(str, args)],
                       check=True, capture_output=True)
        return {l.split("\t")[0] for l in out.read_text(encoding="utf-8").splitlines() if not l.startswith("#")}

    def test_old_spelling(self):
        found = self.forms()
        self.assertNotIn("rîu", found)
        self.assertIn("înger", found)

    def test_other_text(self):
        (self.dir / "other.tsv").write_text("ikkje\t5000\nikke\t20\nvegen\t30\nbyane\t2000\ncasa\t10\n", encoding="utf-8")
        found = self.forms("--other-text", self.dir / "other.tsv")
        self.assertEqual(found & {"ikkje", "byane", "vegen"}, {"vegen"})


class CompleteParadigms(unittest.TestCase):
    def test_same_output_every_run(self):
        """A form of two tenses (the Italian -aste) is labelled by the first,
        whatever Python's hash seed."""
        with tempfile.TemporaryDirectory() as tmp:
            d = pathlib.Path(tmp)
            wordlist(d / "list.gz", {"parlare": 150, "parlando": 120, "parlai": 90, "parlò": 110, "parlassi": 80,
                                     "parlasse": 85})
            (d / "it.supplement").write_text("", encoding="utf-8")
            (d / "it.paradigms").write_text("class are are ando\n"
                                            "tense past: ai asti ò ammo aste arono\n"
                                            "tense subjunctive-past: assi asse assimo aste assero\n", encoding="utf-8")
            (d / "counts.tsv").write_text("parlare\t50\tparlare\t50\t50\nparlò\t9\tparlò\t9\t9\n", encoding="utf-8")
            for seed in range(6):
                # Without -I, which ignores PYTHONHASHSEED.
                subprocess.run([sys.executable, str(TOOLS / "complete-paradigms.py"), "it", *(str(d / f) for f in (
                    "list.gz", "it.supplement", "counts.tsv")), str(d), str(d / "it.forms")],
                    check=True, capture_output=True, env={**os.environ, "PYTHONHASHSEED": str(seed)})
                self.assertIn("parlaste\t1\tparlare past (are)", (d / "it.forms").read_text(encoding="utf-8"))


class LeipzigWordlist(unittest.TestCase):
    """leipzig-wordlist.py ca, from a Leipzig archive and a ParlaMint one."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = pathlib.Path(self.tmp.name)
        # Different sentences: a repeated one counts once.
        fill = ["El col·legi", "La feina d'Europa", "Va dir Barcelona", "Un cotxe soooo gran"]
        tests = [f"Una frase secreta {chr(97 + i)}b." for i in range(6)]
        text = [f"{s} de {chr(97 + i)}{chr(97 + j)}b." for s in fill for i in range(3) for j in range(4)]
        archive(self.dir / "cat_news.tar.gz",
                {"cat_news/cat_news-sentences.txt": "".join(f"{i}\t{s}\n" for i, s in enumerate(
                    text + ["Una pàgina repetida."] * 9 + tests))})
        seg = "".join(f'<seg xml:id="s{i}" xml:lang="{lang}">{s}</seg>' for i, (lang, s) in enumerate(
            [("ca", f"Moció aprovada {chr(97 + i)}q. Moltes gràcies.") for i in range(6)]
            + [("es", f"Moción aprobada {chr(97 + i)}q.") for i in range(6)]))
        archive(self.dir / "ParlaMint-ES-CT.tgz",
                {"ParlaMint-ES-CT.TEI/2020/d.xml": f"<TEI>{seg}</TEI>",
                 "ParlaMint-ES-CT.txt/2020/d.txt": "".join(f"u{i}\tTextpla {chr(97 + i)}.\n" for i in range(9))})
        wordlist(self.dir / "scale.gz", {f"w{f}": f for f in range(200, 100, -1)})
        (self.dir / "test.txt").write_text("\n".join(tests), encoding="utf-8")

    def tearDown(self):
        self.tmp.cleanup()

    def made(self):
        out = self.dir / "ca.gz"
        subprocess.run([sys.executable, "-I", str(TOOLS / "leipzig-wordlist.py"), "ca", str(self.dir / "scale.gz"),
                        str(out), str(self.dir / "cat_news.tar.gz"), str(self.dir / "ParlaMint-ES-CT.tgz"),
                        "--exclude", str(self.dir / "test.txt")], check=True, capture_output=True)
        return corpustext.read_wordlist(str(out))

    def test_words(self):
        found = self.made()
        self.assertLessEqual({"col·legi", "d'Europa", "Barcelona", "feina", "moció"}, set(found))
        # Stretched; in another language's segments; in ParlaMint's plain text;
        # in test sentences; in repeated sentences (also within segments).
        self.assertFalse({"soooo", "aprobada", "textpla", "secreta", "repetida", "gràcies"} & set(found))

    def test_frequencies_by_rank(self):
        found = self.made()
        self.assertEqual(max(found, key=found.get), "de")
        self.assertEqual(found["de"], 200)


class CountPairs(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = pathlib.Path(self.tmp.name)
        wordlist(self.dir / "list.gz", {"том": 100, "первый": 150, "и": 200, "знает": 120})
        (self.dir / "xx.supplement").write_text("", encoding="utf-8")
        (self.dir / "xx.stop").write_text("том\n", encoding="utf-8")
        (self.dir / "text.txt").write_text("Первый том и Том знает.\n" * 3, encoding="utf-8")

    def tearDown(self):
        self.tmp.cleanup()

    def rows(self, *args):
        out = self.dir / "xx.tsv.gz"
        subprocess.run([sys.executable, "-I", str(TOOLS / "count-pairs.py"), str(out), str(self.dir / "list.gz"),
                        str(self.dir / "xx.supplement"), str(self.dir), str(self.dir / "text.txt"), *map(str, args)],
                       check=True, capture_output=True)
        with gzip.open(out, "rt", encoding="utf-8") as fh:
            return {tuple(l.split("\t")[:2]) for l in fh}

    def test_names(self):
        self.assertIn(("и", "том"), self.rows())
        found = self.rows("--names", self.dir / "xx.stop")
        self.assertIn(("первый", "том"), found)      # the word stays
        self.assertNotIn(("и", "том"), found)        # the name goes
        self.assertNotIn(("и", "знает"), found)      # no pair across it
        self.assertNotIn(("том", "знает"), found)

    def test_bracket_ends_a_sentence(self):
        (self.dir / "text.txt").write_text("[Первый том.] И знает.\n" * 3, encoding="utf-8")
        found = self.rows()
        self.assertIn(("<s>", "и"), found)
        self.assertNotIn(("том", "и"), found)


class Offensive(unittest.TestCase):
    def test_entries_that_lead_to_a_word(self):
        build = load("build-dict")
        words = {"fuck": {"f": 90, "attrs": 0, "target": None},
                 "fukc": {"f": 0, "attrs": build.ATTR_MISSPELLING, "target": "fuck"},
                 "eff": {"f": 80, "attrs": build.ATTR_SHORTCUT, "target": "fuck"},
                 "teh": {"f": 0, "attrs": build.ATTR_MISSPELLING, "target": "the"},
                 "the": {"f": 200, "attrs": 0, "target": None}}
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "xx.offensive")
            pathlib.Path(path).write_text("fuck\n", encoding="utf-8")
            build.mark_offensive(words, path)
        self.assertTrue(words["fuck"]["attrs"] & words["fukc"]["attrs"] & build.ATTR_OFFENSIVE)
        self.assertEqual((words["eff"]["attrs"], words["eff"]["target"]), (0, None))
        self.assertEqual(words["teh"]["attrs"], build.ATTR_MISSPELLING)


if __name__ == "__main__":
    unittest.main()
