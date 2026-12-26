// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

// Unit tests for the engine. Run with ctest; needs the built dictionaries.
//   engine-test DICT_DIR LAYOUT_DIR [SCRIPT_DICT_DIR [TELEX_CASES]]
// SCRIPT_DICT_DIR: the Greek and Russian test dictionaries (unit/scripts).
// TELEX_CASES: tests/data/telex.tsv.

#include "parrotfish/engine.h"
#include "parrotfish/learned.h"
#include "parrotfish/utf8.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <limits>
#include <functional>
#include <sstream>
#include <string>
#include <vector>

using namespace parrotfish;

namespace {

int failures = 0;
std::string dictDir, layoutDir, scriptDir, telexCases;

#define CHECK(cond) check((cond), #cond, __FILE__, __LINE__)
#define CHECK_EQ(a, b) checkEq((a), (b), #a, __FILE__, __LINE__)

void check(bool ok, const char *what, const char *file, int line)
{
    if (!ok) {
        std::printf("%s:%d: FAILED: %s\n", file, line, what);
        ++failures;
    }
}

void checkEq(const std::string &a, const std::string &b, const char *what, const char *file, int line)
{
    if (a != b) {
        std::printf("%s:%d: FAILED: %s is \"%s\", expected \"%s\"\n", file, line, what, a.c_str(), b.c_str());
        ++failures;
    }
}

std::u32string u(const std::string &s) { return utf8::decode(s); }
std::string s8(const std::u32string &s) { return utf8::encode(s); }

// The phone's geometry of the language's arrangement (QWERTZ for German,
// ЯВЕРТЪ for Bulgarian).
KeyModel layout(const std::string &lang)
{
    std::ifstream in(layoutDir + (lang == "de" ? "/phone-qwertz.layout"
                                  : lang == "bg" ? "/phone-yavert.layout"
                                  : lang == "sr" ? "/phone-ljnjertz.layout" : "/phone-qwerty.layout"));
    std::stringstream ss;
    ss << in.rdbuf();
    return KeyModel::parse(ss.str());
}

// An engine with the given languages (first = most likely) on a layout.
struct Setup {
    Engine engine;
    explicit Setup(const std::vector<std::string> &langs, const std::string &layoutLang = "")
    {
        for (const std::string &l : langs) {
            std::string error;
            if (!engine.addLanguage(dictDir + "/" + l + ".pfd", &error))
                std::printf("cannot load %s: %s\n", l.c_str(), error.c_str());
        }
        engine.setLayout(layout(layoutLang.empty() ? langs[0] : layoutLang));
        std::vector<double> prior(langs.size(), 0.01);
        prior[0] = 1.0;
        engine.startText({}, prior);
    }
    // The phone's defaults.
    void normal()
    {
        EngineParams p;
        p.strength = Strength::Normal;
        p.corrector.completions = true;
        engine.setParams(p);
        engine.startText();
    }
    Result type(const std::string &typed) { return engine.process(tapsFor(u(typed))); }
    // What Space would commit.
    std::string space(const std::string &typed)
    {
        const Result r = type(typed);
        return r.autocorrect >= 0 ? s8(r.suggestions[r.autocorrect].word) : typed;
    }
    std::string first(const std::string &typed)
    {
        const Result r = type(typed);
        return r.suggestions.empty() ? std::string() : s8(r.suggestions[0].word);
    }
};

void testUtf8()
{
    CHECK_EQ(s8(u("perché città Straße")), "perché città Straße");
    CHECK(utf8::toLower(U'À') == U'à');
    CHECK(utf8::toUpper(U'ü') == U'Ü');
    CHECK(utf8::toLower(U'ß') == U'ß');
    CHECK(utf8::toUpper(U'ß') == U'ß');
    CHECK(utf8::isUpper(U'É'));
    CHECK(utf8::latinBase(U'ù') == U'u');
    CHECK(utf8::latinBase(U'ø') == U'o');
    CHECK(utf8::latinBase(U'ł') == U'l');
    CHECK(utf8::latinBase(U'đ') == U'd');
    CHECK(utf8::latinBase(U'ß') == U'ß');
    CHECK(utf8::latinBase(U'u') == U'u');
    const std::u32string pairs[] = {U"Ơơ", U"Ưư", U"Ạạ", U"Ấấ", U"Ệệ", U"Ợợ", U"Ỹỹ"};
    for (const std::u32string &p : pairs)
        CHECK(utf8::toLower(p[0]) == p[1] && utf8::toUpper(p[1]) == p[0]);
    CHECK(utf8::latinBase(U'ơ') == U'o' && utf8::latinBase(U'ữ') == U'u' && utf8::latinBase(U'ặ') == U'a');
}

// The syllable's letters without its tone, and the tone apart: it may be on any vowel.
std::string spelled(const telex::Spelling &s)
{
    std::string out;
    for (const telex::Letter &l : s.letters)
        out += s8(std::u32string(1, l.base)) + std::to_string(static_cast<int>(l.mark));
    return out + "/" + std::to_string(static_cast<int>(s.tone));
}

void testTelexReader()
{
    std::ifstream in(telexCases);
    int cases = 0;
    for (std::string line; std::getline(in, line);) {
        const size_t tab = line.find('\t');
        if (line.empty() || line[0] == '#' || tab == std::string::npos)
            continue;
        ++cases;
        const std::string typed = line.substr(0, tab), word = line.substr(tab + 1);
        telex::Reading r;
        telex::Spelling s;
        const bool marks = telex::read(u(typed), &r) && r.spelling.marked();
        if (word == "-")
            CHECK_EQ(typed + (marks ? " is read" : ""), typed);
        else
            CHECK_EQ(typed + " " + (marks ? spelled(r.spelling) : "-"),
                     typed + " " + (telex::spell(u(word), &s) ? spelled(s) : "?"));
        CHECK(!marks || r.from.size() == r.spelling.letters.size());
    }
    CHECK(cases > 30);
}

void testTelexMarks()
{
    const auto compare = [](const std::string &typed, const std::string &word, bool prefix = false) {
        telex::Reading r;
        telex::Spelling s;
        telex::read(u(typed), &r);
        telex::spell(u(word), &s);
        const telex::Difference d = telex::compare(r.spelling, s, prefix);
        return std::to_string(d.wrong) + std::to_string(d.missing) + (d.missingTone ? "t" : "");
    };
    CHECK_EQ(compare("vieetj", "việt"), "00");
    CHECK_EQ(compare("vieet", "việt"), "00t");
    CHECK_EQ(compare("viet", "việt"), "01t");
    CHECK_EQ(compare("vieets", "việt"), "10");
    CHECK_EQ(compare("nguwowi", "ngươi"), "00");
    CHECK_EQ(compare("ddo", "do"), "10");
    CHECK_EQ(compare("ngu", "người", true), "00");    // still to come
    CHECK_EQ(compare("nguw", "ngu", true), "10");
    CHECK(telex::compose({U'u', telex::Mark::Horn}, telex::Tone::Huyen) == U'ừ');
    CHECK(telex::compose({U'd', telex::Mark::Stroke}) == U'đ');
    CHECK(telex::compose({U'b', telex::Mark::None}) == U'b');
}

void testTonePlacement()
{
    using telex::ToneStyle;
    // Old style, new style.
    const char *pairs[][2] = {{"hòa", "hoà"}, {"khỏe", "khoẻ"}, {"thủy", "thuỷ"}, {"úy", "uý"}, {"Hóa", "Hoá"},
                              {"HÒA", "HOÀ"}, {"Ủy", "Uỷ"}, {"lòe", "loè"}};
    for (const auto &p : pairs) {
        CHECK_EQ(s8(telex::placeTone(u(p[0]), ToneStyle::New)), p[1]);
        CHECK_EQ(s8(telex::placeTone(u(p[1]), ToneStyle::Old)), p[0]);
        CHECK_EQ(s8(telex::placeTone(u(p[0]), ToneStyle::Old)), p[0]);
        CHECK_EQ(s8(telex::placeTone(u(p[1]), ToneStyle::New)), p[1]);
    }
    for (const char *same : {"quý", "quỳ", "hoàn", "mùa", "của", "ngoài", "ngoéo", "cioè", "khuỷu", "thuở", "hoa",
                             "tuần", "đi", "à", "", "o'à", "Goethe"})
        for (ToneStyle style : {ToneStyle::Old, ToneStyle::New})
            CHECK_EQ(s8(telex::placeTone(u(same), style)), same);
}

std::string swiped(Setup &s, const std::string &text, const std::string &letters);

void testNewTones()
{
    if (!std::ifstream(dictDir + "/vi.pfd"))
        return;
    EngineParams p;
    p.strength = Strength::Normal;
    p.corrector.completions = true;
    Setup vi({"vi"});
    vi.engine.setParams(p);
    vi.engine.startText(U"rất ");
    CHECK_EQ(vi.space("hoaf"), "hòa");
    CHECK_EQ(vi.space("khoer"), "khỏe");
    // The other style in the text: the same words, left as they are.
    CHECK(vi.type("hoà").typedIsWord);
    CHECK_EQ(vi.space("hoà"), "hoà");
    CHECK_EQ(vi.space("Thuỷ"), "Thuỷ");
    const auto bar = [&vi](const std::string &typed) {
        std::string out;
        for (const Suggestion &s : vi.type(typed).suggestions)
            out += s8(s.word) + " ";
        return out;
    };
    CHECK_EQ(bar("hoà"), bar("hòa"));
    const auto next = [&vi](const std::u32string &before) {
        std::string out;
        for (const Suggestion &s : vi.engine.predict(before))
            out += s8(s.word) + " ";
        return out;
    };
    CHECK_EQ(next(U"sức khoẻ "), next(U"sức khỏe "));
    CHECK(next(U"sức ").find("khỏe ") != std::string::npos);
    const auto after = [&vi](const std::u32string &before) {
        vi.engine.startText(before);
        std::string out;
        for (const Suggestion &s : vi.type("m").suggestions)
            out += s8(s.word) + " " + std::to_string(s.cost) + " ";
        return out;
    };
    CHECK_EQ(after(U"sức khoẻ "), after(U"sức khỏe "));
    Setup both({"en", "vi"});
    const auto weight = [&both](const std::u32string &text) {
        both.engine.startText(text);
        return both.engine.tracker().weights()[1];
    };
    CHECK(weight(U"hoá khoẻ thuỷ ") == weight(U"hóa khỏe thủy ") && weight(U"hoá khoẻ thuỷ ") > 0.9);
    vi.engine.startText(U"rất ");
    // Learned as one word, whatever the style.
    Learned learned;
    vi.engine.learn(learned, U"rất ", U"khoẻ");
    vi.engine.learn(learned, U"rất ", U"khỏe");
    CHECK(learned.language("vi")->words.size() == 1);
    vi.engine.learn(learned, U"sức khoẻ ", U"tốt");
    CHECK(learned.language("vi")->next.count(U"khỏe") == 1);
    CHECK(!learned.isLearnedNew(U"khoẻ"));
    for (int i = 0; i < 20; ++i)
        vi.engine.learn(learned, U"rất ", U"khoẻ");

    p.newTones = true;
    vi.engine.setParams(p);
    vi.engine.setLearned(&learned);
    vi.engine.startText(U"rất ");
    CHECK_EQ(vi.space("hoaf"), "hoà");
    CHECK_EQ(vi.space("Khoer"), "Khoẻ");
    CHECK_EQ(vi.space("quys"), "quý");
    CHECK_EQ(vi.space("hoangf"), "hoàng");
    CHECK_EQ(vi.space("hòa"), "hòa");   // typed so, or in the text already
    CHECK(next(U"sức ").find("khoẻ ") != std::string::npos);
    CHECK_EQ(next(U"rất ").substr(0, 7), "khoẻ ");   // ẻ: three bytes
    CHECK_EQ(swiped(vi, "rất ", "khoe"), "khoẻ");
    vi.engine.setLearned(nullptr);
    vi.engine.startText(U"rất ");
    CHECK_EQ(vi.space("ban"), "ban");
    vi.engine.typedAs(U"khoe", U"khoẻ");   // no tones typed, twice
    vi.engine.typedAs(U"khoe", U"khoẻ");
    CHECK_EQ(vi.space("ban"), "bận");

    // Another language's words are not Vietnamese ones.
    Setup fr({"fr", "vi"});
    fr.engine.setParams(p);
    fr.engine.startText({}, {1.0, 0.1});
    CHECK_EQ(fr.space("Noé"), "Noé");
    CHECK(fr.type("Noé").typedIsWord);
    Setup es({"es", "vi"});
    es.engine.setParams(p);
    const auto typedIn = [&es](const std::vector<double> &prior) {
        es.engine.startText({}, prior);
        const Result r = es.type("toé");
        for (const Suggestion &s : r.suggestions)
            CHECK(s.word != U"toé");
        CHECK(r.autocorrect < 0);
        return s8(r.typed);
    };
    CHECK_EQ(typedIn({1.0, 0.1}), "toé");
    CHECK_EQ(typedIn({0.1, 1.0}), "tóe");
    Setup pt({"pt_BR", "vi"});
    pt.engine.setParams(p);
    pt.engine.startText(U"ele ", {1.0, 0.1});
    CHECK_EQ(pt.space("compoe"), "compõe");      // no Vietnamese tone to move
    learned = Learned();
    fr.engine.learn(learned, {}, U"Chloé");
    fr.engine.learn(learned, {}, U"Xoé");       // no word in either style
    CHECK(learned.language("fr")->words.count(U"chloé") && learned.language("fr")->words.count(U"xoé"));
}

void testTelex()
{
    if (!std::ifstream(dictDir + "/vi.pfd"))
        return;   // built without it
    {
        Setup vi({"vi"});
        vi.normal();
        CHECK_EQ(vi.space("vieetj"), "Việt");
        CHECK_EQ(vi.space("Vieetj"), "Việt");
        CHECK_EQ(vi.space("VIEETJ"), "VIỆT");
        CHECK_EQ(vi.space("Ddaay"), "Đây");
        CHECK_EQ(vi.space("nguowif"), "người");
        CHECK_EQ(vi.space("vietej"), "Việt");
        CHECK_EQ(vi.space("cos"), "có");
        CHECK_EQ(vi.space("viêtj"), "Việt");      // ê on a key
        CHECK_EQ(vi.space("khoong"), "không");
        CHECK_EQ(vi.space("nguoi"), "người");      // no word without its marks
        CHECK_EQ(vi.space("khoomg"), "không");     // m for n
        // Plain syllables are words of their own; their other forms are in the bar.
        CHECK_EQ(vi.space("ban"), "ban");
        CHECK_EQ(vi.first("ban"), "bạn");
        CHECK_EQ(vi.space("video"), "video");
        // The letters typed so far begin a longer word.
        CHECK_EQ(vi.first("nguw"), "người");
        vi.engine.setStrength(Strength::Gentle);
        CHECK_EQ(vi.space("vieetj"), "Việt");
        CHECK_EQ(vi.space("cos"), "có");
        vi.engine.setStrength(Strength::Off);
        CHECK_EQ(vi.space("vieetj"), "vieetj");
        CHECK_EQ(vi.first("vieetj"), "Việt");
    }
    {   // The user leaves the tones out, then types them again.
        Setup vi({"vi"});
        vi.normal();
        CHECK_EQ(vi.space("di"), "di");
        vi.engine.typedAs(U"nguoi", U"người");
        vi.engine.typedAs(U"nguoi", U"ngươi");     // no tone in the word: says nothing
        CHECK_EQ(vi.space("ban"), "ban");
        vi.engine.typedAs(U"khong biet", U"biết");   // letters that can't be read: neither
        CHECK_EQ(vi.space("ban"), "ban");
        vi.engine.typedAs(U"ngu", U"người");       // a longer word picked in the bar: nor this
        CHECK_EQ(vi.space("ban"), "ban");
        vi.engine.typedAs(U"biet", U"biết");
        CHECK_EQ(vi.space("ban"), "bạn");
        vi.engine.typedAs(U"biết", U"biết");       // a word gone back into
        CHECK_EQ(vi.space("ban"), "bạn");
        CHECK_EQ(vi.space("y"), "y");              // a single letter stays
        CHECK_EQ(vi.space("dduong"), "đường");
        CHECK_EQ(vi.space("bans"), "bán");         // a tone typed still counts
        CHECK_EQ(vi.space("long"), "lòng");
        CHECK_EQ(vi.space("cho"), "cho");          // likelier than chó
        vi.engine.typedAs(U"bieets", U"biết");
        vi.engine.typedAs(U"nguowif", U"người");
        CHECK_EQ(vi.space("ban"), "ban");
    }
    {   // English beside it: its words stay in English text.
        Setup en({"en", "vi"});
        for (const char *w : {"has", "see", "car", "cos", "too", "is", "for"})
            CHECK_EQ(en.space(w), w);
        en.engine.typedAs(U"nguoi", U"người");     // not Vietnamese text
        en.engine.typedAs(U"biet", U"biết");
        Setup vi({"vi", "en"});
        CHECK_EQ(vi.space("cos"), "có");
        CHECK_EQ(vi.space("car"), "cả");           // English, but in Vietnamese text
        CHECK_EQ(vi.space("vieetj"), "Việt");
        vi.normal();
        CHECK_EQ(vi.space("own"), "own");          // ơn is hardly likelier
        vi.engine.startText(U"người được bạn ");
        CHECK_EQ(vi.space("has"), "has");          // há is rare
        Setup fr({"fr", "vi"});
        fr.normal();
        fr.engine.startText({}, {1.0, 0.01});
        fr.engine.typedAs(U"la", U"là");           // an accent left out, but in French
        fr.engine.typedAs(U"la", U"là");
        fr.engine.startText({}, {0.01, 1.0});
        CHECK_EQ(fr.space("nhung"), "nhung");
        // An uncertain tap: a key that Telex reads there.
        CHECK(vi.engine.resolveTap(U"vie", U'e', U'r') == U'e');
        CHECK(vi.engine.resolveTap(U"ngươ", U'k', U'i') == U'i');
        CHECK(vi.engine.resolveTap(U"nguw", U'i', U'o') == U'o');
        CHECK(vi.engine.resolveTap(U"nguwow", U'd', U'f') == U'f');   // the tone before the last letter
    }
    {   // Telex kept as typed is no new word.
        Setup vi({"vi"});
        Learned learned;
        for (int text = 0; text < 5; ++text) {
            vi.engine.learn(learned, {}, U"vieetj");
            vi.engine.learn(learned, {}, U"sapa");
            learned.endText();
        }
        CHECK(!learned.isLearnedNew(U"vieetj"));
        CHECK(learned.isLearnedNew(U"sapa"));
    }
}

void testForms()
{
    Setup en({"en"});
    std::vector<std::string> found;
    for (const Dictionary::Form &f : en.engine.dictionary(0).forms(U"cafe"))
        found.push_back(s8(f.word));
    CHECK(std::find(found.begin(), found.end(), "café") != found.end());
    CHECK(en.engine.dictionary(0).forms(U"xqzj").empty());
    CHECK(en.engine.dictionary(0).forms(U"recei").empty());
    CHECK(!en.engine.dictionary(0).forms(U"recei", true).empty());
    CHECK(!en.engine.dictionary(0).telex());
}

void testScriptCase()
{
    // Pairs checked against Python's str.lower/str.upper (Unicode 16).
    const std::u32string pairs[] = {
        U"Άά", U"Έέ", U"Ήή", U"Ίί", U"Όό", U"Ύύ", U"Ώώ", U"Ϊϊ", U"Ϋϋ", U"Αα", U"Σσ", U"Ωω",
        U"Ёё", U"Йй", U"Її", U"Ўў", U"Ґґ", U"Ѣѣ", U"Ѵѵ", U"Ҋҋ", U"Әә", U"Ғғ", U"Ққ", U"Ңң",
        U"Өө", U"Ұұ", U"Үү", U"Һһ", U"Җҗ", U"Ӏӏ", U"Ӂӂ", U"Ӎӎ", U"Ӑӑ", U"Ӹӹ", U"Ԁԁ", U"Ԯԯ",
    };
    for (const std::u32string &p : pairs) {
        CHECK_EQ(s8(std::u32string(1, utf8::toLower(p[0]))), s8(p.substr(1)));
        CHECK_EQ(s8(std::u32string(1, utf8::toUpper(p[1]))), s8(p.substr(0, 1)));
        CHECK(utf8::isUpper(p[0]) && !utf8::isUpper(p[1]));
    }
    CHECK(utf8::toUpper(U'ς') == U'Σ' && utf8::toLower(U'Σ') == U'σ' && !utf8::isUpper(U'ς'));
    CHECK(utf8::toUpper(U'ΐ') == U'ΐ' && utf8::toUpper(U'ΰ') == U'ΰ');   // no capital of their own
    CHECK(utf8::toLower(U'҂') == U'҂' && utf8::toUpper(U'҂') == U'҂');
    // Every pair both ways (ς apart).
    for (char32_t c = 0x370; c <= 0x52F; ++c) {
        const char32_t l = utf8::toLower(c), up = utf8::toUpper(c);
        if (l != c && utf8::toUpper(l) != c)
            CHECK_EQ(s8(std::u32string(1, utf8::toUpper(l))), s8(std::u32string(1, c)));
        if (up != c && c != U'ς' && utf8::toLower(up) != c)
            CHECK_EQ(s8(std::u32string(1, utf8::toLower(up))), s8(std::u32string(1, c)));
    }
}

void testScriptWords()
{
    auto split = [](const std::string &text) {
        std::vector<std::string> got;
        for (const auto &x : words(u(text)))
            got.push_back(s8(x));
        return got;
    };
    // ; ; · ΄ ΅ are no letters; ΐ ΰ ς are.
    CHECK(split("Τι κάνεις; Καλά· εσύ;ναι ΐ ΰ πρωτεΐνη ΄ ΅ σ' ") ==
          (std::vector<std::string>{"Τι", "κάνεις", "Καλά", "εσύ", "ναι", "ΐ", "ΰ", "πρωτεΐνη", "σ"}));
    CHECK(split("м'ясо м’ясо мʼясо, ґанок Їжак қазақ ӏ") ==
          (std::vector<std::string>{"м'ясо", "м'ясо", "м'ясо", "ґанок", "Їжак", "қазақ", "ӏ"}));
    CHECK(split("καὶ τῶν") == (std::vector<std::string>{"καὶ", "τῶν"}));
}

void testScriptSentences()
{
    // The Greek question mark ends a sentence after a Greek letter; the
    // ano teleia (·) and a Latin ; don't.
    CHECK_EQ(s8(Engine::previousWord(u("Τι κάνεις; "))), "");
    CHECK_EQ(s8(Engine::previousWord(u("Τι κάνεις\u037E "))), "");
    CHECK_EQ(s8(Engine::previousWord(u("Τι κάνεις;"))), "");
    CHECK_EQ(s8(Engine::previousWord(u("Καλά· "))), "Καλά");
    CHECK_EQ(s8(Engine::previousWord(u("Fine; "))), "Fine");
    CHECK_EQ(s8(Engine::previousWord(u("2; "))), "");
}

void testScriptApplyCase()
{
    auto cased = [](const std::string &word, const std::string &typed) {
        return s8(applyCase(u(word), tapsFor(u(typed))));
    };
    // In capitals Greek drops the tonos, keeps the dialytika.
    CHECK_EQ(cased("καλά", "ΚΑΛΑ"), "ΚΑΛΑ");
    CHECK_EQ(cased("οδός", "ΟΔΟΣ"), "ΟΔΟΣ");
    CHECK_EQ(cased("Άλλος", "ΑΛΛΟΣ"), "ΑΛΛΟΣ");
    CHECK_EQ(cased("πρωτεΐνη", "ΠΡΩΤΕΙΝΗ"), "ΠΡΩΤΕΪΝΗ");
    CHECK_EQ(cased("ΰύώ", "ΥΥΩ"), "ΫΥΩ");
    CHECK_EQ(cased("ϊϋ", "ΙΥ"), "ΪΫ");
    // A capital first letter keeps it.
    CHECK_EQ(cased("άλλος", "Αλλος"), "Άλλος");
    CHECK_EQ(cased("ґанок", "ГАНОК"), "ҐАНОК");
    CHECK_EQ(cased("città", "CITTA"), "CITTÀ");
}

// An engine with one test dictionary of SCRIPT_DICT_DIR on `rows`
// (KeyModel::parse), at Normal.
struct ScriptSetup {
    Engine engine;
    ScriptSetup(const std::string &lang, const std::string &rows)
    {
        std::string error;
        if (!engine.addLanguage(scriptDir + "/" + lang + ".pfd", &error))
            std::printf("cannot load %s: %s\n", lang.c_str(), error.c_str());
        engine.setLayout(KeyModel::parse(rows));
        engine.setStrength(Strength::Normal);
        engine.startText({}, {1.0});
    }
    std::string space(const std::string &typed)
    {
        const Result r = engine.process(tapsFor(u(typed)));
        return r.autocorrect >= 0 ? s8(r.suggestions[r.autocorrect].word) : typed;
    }
    std::string first(const std::string &typed)
    {
        const Result r = engine.process(tapsFor(u(typed)));
        return r.suggestions.empty() ? std::string() : s8(r.suggestions[0].word);
    }
};

const char *GreekRows = "0 1 ;ςερτυθιοπ\n0.5 1 ασδφγηξκλ\n1.5 1 ζχψωβνμ\n";
const char *CyrillicRows = "0 1 йцукенгшщзх\n0 1 фывапролджэ\n0.5 1 ячсмитьбю\n";

char32_t baseOf(const Dictionary &d, char32_t c)
{
    for (uint32_t i = 0; i < d.alphabetSize(); ++i)
        if (d.letter(i).cp == c)
            return d.letter(i).base;
    return 0;
}

void testGreekDictionary()
{
    Dictionary el;
    const bool opened = el.open(scriptDir + "/el.pfd");
    CHECK(opened);
    if (!opened)
        return;
    // `letters` in el.rules: polytonic forms and a Latin s are left out.
    CHECK(el.find(u("οδός")) != 0);
    CHECK(el.find(u("καὶ")) == 0 && el.find(u("τῶν")) == 0 && el.find(u("οδόs")) == 0);
    CHECK(baseOf(el, U'ς') == U'σ' && baseOf(el, U'ά') == U'α' && baseOf(el, U'ΐ') == U'ι');
    // A word in capitals without its tonos and final sigma is the word; a
    // capital first letter keeps the tonos.
    CHECK(el.find(u("ΚΑΛΑ")) != 0 && el.find(u("ΟΔΟΣ")) != 0 && el.find(u("ΠΡΩΤΕΪΝΗ")) != 0);
    CHECK(el.find(u("Άλλος")) != 0 && el.find(u("ΆΛΛΟΣ")) != 0);
    CHECK(el.find(u("Αλλος")) == 0 && el.find(u("καλα")) == 0 && el.find(u("ΟΔΟσ")) == 0);

    // `σ ς final`: a word-final σ is ς; elsewhere σ stays.
    ScriptSetup g("el", GreekRows);
    CHECK_EQ(g.space("τησ"), "της");
    CHECK_EQ(g.space("τουσ"), "τους");
    CHECK_EQ(g.space("οδοσ"), "οδός");
    CHECK_EQ(g.space("κοσμοσ"), "κόσμος");
    CHECK_EQ(g.space("κοςμος"), "κόσμος");   // ς inside a word: a slip for σ
    CHECK_EQ(g.space("Οδοσ"), "Οδός");
    CHECK_EQ(g.space("ΟΔΟΣ"), "ΟΔΟΣ");
    CHECK_EQ(g.space("ΚΟΣΜΟΣ"), "ΚΟΣΜΟΣ");
    CHECK_EQ(g.first("καλα"), "καλά");   // the tonos left out
    CHECK_EQ(g.space("καλα"), "καλά");
    CHECK_EQ(g.space("ΚΑΛΑ"), "ΚΑΛΑ");
    CHECK(g.engine.process(tapsFor(u("ΚΑΛΗ"))).typedIsWord);
    CHECK(g.engine.isKnown(u("ΤΟΥΣ")));
    CHECK_EQ(g.space("Αλλος"), "Άλλος");
    CHECK_EQ(g.space("πρωτεινη"), "πρωτεΐνη");
}

void testOwnLetters()
{
    // ru.rules: `own-letters й`; xx is the same list without it.
    Dictionary ru, xx;
    const bool opened = ru.open(scriptDir + "/ru.pfd") && xx.open(scriptDir + "/xx.pfd");
    CHECK(opened);
    if (!opened)
        return;
    CHECK(baseOf(ru, U'й') == U'й' && baseOf(xx, U'й') == U'и');
    CHECK(baseOf(ru, U'ё') == U'е' && baseOf(xx, U'ё') == U'е');

    // й is not и with an accent: мои isn't мой with the accent left out.
    ScriptSetup r("ru", CyrillicRows), x("xx", CyrillicRows);
    CHECK_EQ(x.space("мои"), "мой");
    CHECK_EQ(r.space("мои"), "мои");
    CHECK_EQ(r.space("свои"), "свои");
    CHECK_EQ(r.space("елка"), "ёлка");
}

void testBulgarian()
{
    // bg.rules: `own-letters йѝ`: ѝ (her) is not и (and) with a mark.
    Dictionary bg;
    const bool opened = bg.open(dictDir + "/bg.pfd");
    CHECK(opened);
    if (!opened)
        return;
    CHECK(baseOf(bg, U'ѝ') == U'ѝ' && baseOf(bg, U'й') == U'й');
    Setup s({"bg"});
    CHECK_EQ(s.space("мои"), "мои");
    CHECK_EQ(s.space("ѝ"), "ѝ");
}

void testWords()
{
    const auto w = words(u("L'anno scorso, don't E-Mail perché’ -- 42 fine."));
    std::vector<std::string> got;
    for (const auto &x : w) got.push_back(s8(x));
    const std::vector<std::string> want = {"L'anno", "scorso", "don't", "E-Mail", "perché", "fine"};
    CHECK(got == want);
}

void testCatalan()
{
    // A middle dot between two l is part of the word (col·legi); elsewhere a sign.
    std::vector<std::string> got;
    for (const auto &x : words(u("El col·legi, COL·LEGI; Καλά· l· ·l")))
        got.push_back(s8(x));
    CHECK(got == (std::vector<std::string>{"El", "col·legi", "COL·LEGI", "Καλά", "l", "l"}));
    CHECK_EQ(s8(Engine::previousWord(u("al col·legi "))), "col·legi");

    // Typed without its dot, as an apostrophe left out (Normal fixes it);
    // typed with it, a word.
    Setup ca({"ca", "es", "en"});
    CHECK_EQ(ca.first("collegi"), "col·legi");
    CHECK_EQ(ca.space("col·legi"), "col·legi");
    CHECK(ca.type("col·legi").typedIsWord);
    EngineParams p;
    p.strength = Strength::Normal;
    ca.engine.setParams(p);
    ca.engine.startText({}, {1.0, 0.01, 0.01});
    CHECK_EQ(ca.space("collegi"), "col·legi");
    CHECK_EQ(ca.space("pellicula"), "pel·lícula");
    // A Spanish word keeps its typed accents in Catalan text (not està,
    // màquina); a missing accent is still added.
    ca.engine.startText(u("Avui he anat al mercat amb la meva mare. "), {1.0, 0.01, 0.01});
    CHECK_EQ(ca.space("está"), "está");
    CHECK_EQ(ca.space("máquina"), "máquina");
    CHECK_EQ(ca.space("Él"), "Él");
    CHECK_EQ(ca.space("tambe"), "també");
}

void testDictionary()
{
    Dictionary it;
    CHECK(it.open(dictDir + "/it.pfd"));
    CHECK_EQ(it.language(), "it");
    CHECK(it.find(u("perché")) != 0);
    CHECK(it.find(u("PERCHÉ")) != 0);
    std::u32string stored;
    CHECK(it.find(u("italia"), &stored) != 0);
    CHECK_EQ(s8(stored), "Italia");
    std::u32string target;
    const uint32_t n = it.find(u("perche"));
    CHECK(n != 0 && (it.attributes(n, &target) & format::AttrMisspelling));
    CHECK_EQ(s8(target), "perché");
    CHECK(it.find(u("uomo")) != 0);   // from the supplement

    Dictionary missing;
    std::string error;
    CHECK(!missing.open(dictDir + "/none.pfd", &error));
    CHECK(!error.empty());
}

void testKeyModel()
{
    // Square keys, the middle row half a key in.
    const KeyModel k = KeyModel::parse("0 1 qwertyuiop\n0.5 1 asdfghjkl\n1.5 1 zxcvbnm\n");
    CHECK(k.keys().size() == 26);
    for (size_t intended = 0; intended < k.keys().size(); ++intended) {
        double sum = 0;
        for (size_t tapped = 0; tapped < k.keys().size(); ++tapped)
            sum += k.probability(static_cast<int>(tapped), static_cast<int>(intended));
        CHECK(std::fabs(sum - 1.0) < 1e-4);
    }
    const int g = k.indexOf(U'g');
    std::string near;
    for (int n : k.neighbours(g)) near.push_back(static_cast<char>(k.keys()[n].ch));
    for (char c : std::string("tyfhv"))
        CHECK(near.find(c) != std::string::npos);
    CHECK(near.find('a') == std::string::npos);
    CHECK(k.probability(g, g) > k.probability(k.indexOf(U'h'), g));

    // Tall keys (`pitch`): up and down far less likely in key widths, as
    // likely as across in key heights.
    const std::string tall = "pitch 1.67\n0 1 qwertyuiop\n0 1 asdfghjkl'\n1.5 1 zxcvbnm\n";
    const KeyModel w = KeyModel::parse(tall), h(w.keys(), w.sigma(), 1.0f);
    const int l = w.indexOf(U'l'), o = w.indexOf(U'o'), kk = w.indexOf(U'k');
    CHECK(w.keys().size() == 27 && std::fabs(w.keys()[l].height - 1.67f) < 1e-4);
    CHECK(w.probability(o, l) < 0.1 * w.probability(kk, l));
    CHECK(std::fabs(h.probability(o, l) - h.probability(kk, l)) < 1e-4);
    auto isNear = [](const KeyModel &m, int a, int b) {
        for (int n : m.neighbours(a)) if (n == b) return true;
        return false;
    };
    CHECK(!isNear(w, l, o) && isNear(h, l, o) && isNear(w, l, kk));
}

void testCorrections()
{
    Setup en({"en"});
    CHECK_EQ(en.space("teh"), "the");
    CHECK_EQ(en.space("Teh"), "The");
    CHECK_EQ(en.first("becuase"), "because");   // offered; Gentle is not sure enough
    CHECK_EQ(en.first("dont"), "don't");
    CHECK_EQ(en.space("form"), "form");     // valid words are never replaced
    CHECK_EQ(en.space("ot"), "ot");         // Gentle leaves 2-letter input alone
    // A wrong accent, also one no loaded language has (a language key's).
    CHECK_EQ(en.first("bùt"), "but");
    CHECK_EQ(en.first("intø"), "into");

    Setup it({"it"});
    CHECK_EQ(it.space("perche"), "perché");
    CHECK_EQ(it.space("perche'"), "perché");
    CHECK_EQ(it.space("citta'"), "città");
    CHECK_EQ(it.space("e"), "e");           // e and è are both words
    CHECK_EQ(it.space("collaboro"), "collaboro");
    // An infinitive with clitics (it.rules) stands, even at Normal.
    it.engine.setStrength(Strength::Normal);
    CHECK_EQ(it.space("fidarvi"), "fidarvi");
    CHECK_EQ(it.space("impressionarle"), "impressionarle");
    CHECK(it.engine.dictionary(0).isWordForm(u("ricordarmelo")));
    CHECK(!it.engine.dictionary(0).isWordForm(u("fralo")));   // fra is no infinitive
    CHECK_EQ(it.space("sottolineo"), "sottolineo");   // present, next to sottolineò (it.forms)
    it.engine.setStrength(Strength::Gentle);

    Setup de({"de"});
    CHECK_EQ(de.space("fuer"), "für");
    CHECK_EQ(de.space("strasse"), "Straße");
    CHECK_EQ(de.space("uberhaupt"), "überhaupt");
    CHECK_EQ(de.space("haus"), "Haus");     // capitalisation fix
    CHECK_EQ(de.space("mochte"), "mochte"); // a real word: möchte is only offered
    bool offered = false;
    for (const Suggestion &s : de.type("mochte").suggestions)
        offered |= s8(s.word) == "möchte";
    CHECK(offered);
    // Compounds of dictionary words stand (de.rules: compound ... unknown),
    // unless one change from a word (compoundNearBonus).
    de.engine.setStrength(Strength::Normal);
    CHECK_EQ(de.space("Hausschlüsselbund"), "Hausschlüsselbund");
    CHECK_EQ(de.space("beziehungweise"), "beziehungsweise");
}

// Letters typed without their accents, ł included (no Unicode decomposition).
void testAccentVariants()
{
    Setup pl({"pl"});
    CHECK_EQ(pl.first("bylo"), "było");
    CHECK_EQ(pl.space("glos"), "głos");     // pl.misspellings
    CHECK_EQ(pl.first("zolw"), "żółw");
    // A valid word stays; all its accent forms come right after the first suggestion.
    CHECK_EQ(pl.space("laka"), "laka");
    const Result r = pl.type("laka");
    int variants = 0;
    for (size_t i = 0; i < r.suggestions.size() && i < 2; ++i)
        variants += s8(r.suggestions[i].word) == "łąka" || s8(r.suggestions[i].word) == "łąką";
    CHECK(variants == 2);

    Setup hr({"hr"});
    CHECK_EQ(hr.first("medu"), "među");
}

void testSerbian()
{
    Setup latin({"sr_Latn"});
    CHECK_EQ(latin.space("zelim"), "želim");
    CHECK_EQ(latin.space("takodje"), "takođe");   // sr_Latn.rules: dj for đ
    CHECK_EQ(latin.space("medjutim"), "međutim");
    CHECK_EQ(latin.space("necu"), "neću");
    // Words with a dj of their own, and real words without marks.
    for (const char *w : {"odjednom", "gdje", "podjednako", "zao", "znaci"})
        CHECK_EQ(latin.space(w), w);

    Setup cyrillic({"sr"});
    CHECK_EQ(cyrillic.space("хвалс"), "хвала");
    CHECK_EQ(cyrillic.space("љубав"), "љубав");
    CHECK_EQ(cyrillic.first("захвљујем"), "захваљујем");
}

void testLanguages()
{
    Setup s({"it", "en", "de"});
    s.engine.startText(u("Domani andiamo al mare con i bambini e poi mangiamo una pizza"));
    CHECK_EQ(s.engine.language(s.engine.tracker().leading()), "it");
    CHECK(s.engine.tracker().confidence() > 0.9);
    // One foreign word doesn't switch.
    s.engine.commit(u("meeting"));
    CHECK_EQ(s.engine.language(s.engine.tracker().leading()), "it");
    // A real switch does, within a few words.
    for (const auto &w : words(u("but then we decided to stay at home because of the weather")))
        s.engine.commit(w);
    CHECK_EQ(s.engine.language(s.engine.tracker().leading()), "en");

    // `fur` is English, so in uncertain text it is left alone; in clearly
    // German text it becomes `für` (Normal, the keyboard's default: Gentle
    // leaves it at confidence 0.89, which the benches say it should).
    Setup mix({"de", "en"});
    mix.engine.setStrength(Strength::Normal);
    mix.engine.startText(u("Ich habe heute keine Zeit, aber morgen komme ich gerne vorbei"));
    CHECK_EQ(mix.space("fur"), "für");
    mix.engine.startText(u("The cat has soft fur and the dog has long"));
    CHECK_EQ(mix.space("fur"), "fur");
}

void testNextWords()
{
    Setup s({"en", "it", "de"});
    auto first = [&](const std::string &text) {
        s.engine.startText(u(text));
        const auto p = s.engine.predict(u(text));
        return p.empty() ? std::string() : s8(p[0].word);
    };
    CHECK_EQ(first("Thank "), "you");
    CHECK_EQ(first("Vielen "), "Dank");          // German nouns keep their capital
    CHECK(s.engine.predict(u("Hello wor")).empty());   // inside a word: nothing
    s.engine.startText(u("Ciao, come stai? "));
    const auto start = s.engine.predict(u("Ciao, come stai? "));
    CHECK(!start.empty() && utf8::isUpper(start[0].word[0]));   // sentence start
    // Automatic capitals off: the dictionary's case ("I" keeps its capital).
    const auto lower = s.engine.predict(u("Ciao, come stai? "), 10, false);
    CHECK(lower.size() == start.size());
    CHECK(std::any_of(lower.begin(), lower.end(), [](const Suggestion &x) { return !utf8::isUpper(x.word[0]); }));
    for (size_t i = 0; i < lower.size() && i < start.size(); ++i) {
        std::u32string up = lower[i].word;
        up[0] = utf8::toUpper(up[0]);
        CHECK(up == start[i].word);
    }
    // A word without its own pairs falls back to frequent words.
    CHECK(!s.engine.predict(u("Thank xqzzy ")).empty());
}

void testContext()
{
    // The previous word helps: "we can akso" → "also".
    Setup en({"en", "it", "de"});
    en.engine.startText(u("I think that we can "));
    CHECK_EQ(en.space("akso"), "also");
    // Complete words only at Space: "vogkio" is "voglio", not "vogliono".
    Setup it({"it", "en", "de"});
    it.engine.startText(u("Domani andiamo al mare, io "));
    CHECK_EQ(it.space("vogkio"), "voglio");
    // Completed verb forms are words: not corrected (riuscivi ≠ riuscivo).
    it.engine.startText(u("Ieri non "));
    CHECK_EQ(it.space("riuscivi"), "riuscivi");
    CHECK_EQ(it.space("riuscivate"), "riuscivate");
}

void testOtherLanguageWords()
{
    // English text, then the Italian "Mi": a common word of a typing
    // language stays, even in Normal mode (testOtherLanguageMargin).
    EngineParams p;
    p.strength = Strength::Normal;
    Engine e(p);
    for (const char *l : {"en", "it", "de"})
        e.addLanguage(dictDir + "/" + l + ".pfd");
    e.setLayout(layout("en"));
    e.startText(u("I went to the station and waited for the train for an hour. "));
    const Result r = e.process(tapsFor(u("Mi")));
    CHECK(r.autocorrect < 0);
    // Accent fixes stay: "fur" in German text becomes "für".
    e.startText(u("Ich habe heute keine Zeit, aber morgen komme ich gerne vorbei "));
    const Result r2 = e.process(tapsFor(u("fur")));
    CHECK(r2.autocorrect >= 0 && s8(r2.suggestions[r2.autocorrect].word) == "für");
}

void testFirstWord()
{
    // A new text leans towards the language of the last text (×3, as the
    // plugin does): 0.6 of three languages, below autocorrectConfidence.
    auto space = [](const std::string &lean, Strength strength, const std::string &text,
                    const std::string &typed, const std::string &layoutLang = "en", double unsureGentle = 1) {
        EngineParams p;
        p.strength = strength;
        p.unsureGentle = unsureGentle;
        p.corrector.completions = true;
        Engine e(p);
        for (const char *l : {"en", "it", "de"})
            e.addLanguage(dictDir + "/" + l + ".pfd");
        e.setLayout(layout(layoutLang));
        std::vector<double> prior(3, 1.0);
        if (e.languageIndex(lean) >= 0)
            prior[e.languageIndex(lean)] *= 3.0;
        e.startText(u(text), prior);
        const Result r = e.process(tapsFor(u(typed)));
        return r.autocorrect >= 0 ? s8(r.suggestions[r.autocorrect].word) : typed;
    };
    // The first word is corrected when the lean is right...
    CHECK_EQ(space("en", Strength::Gentle, "", "Tje"), "The");
    CHECK_EQ(space("en", Strength::Normal, "", "Exampke"), "Example");
    CHECK_EQ(space("it", Strength::Normal, "", "Ciap", "it"), "Ciao");
    // ...not when it is another language, or there is no lean...
    CHECK_EQ(space("it", Strength::Gentle, "", "Tje", "en", 0), "Tje");
    CHECK_EQ(space("", Strength::Gentle, "", "Tje", "en", 0), "Tje");
    CHECK_EQ(space("en", Strength::Normal, "", "Ciap", "it", 0), "Ciap");
    // ...except Gentle's obvious slips (unsureGentle, the default), whatever
    // the strength.
    CHECK_EQ(space("it", Strength::Gentle, "", "Tje"), "The");
    CHECK_EQ(space("", Strength::Gentle, "", "Tje"), "The");
    CHECK_EQ(space("en", Strength::Normal, "", "Ciap", "it"), "Ciao");
    CHECK_EQ(space("en", Strength::Off, "", "Tje", "en"), "Tje");

    // Gentle: two letters, one of them the next key in the row (ub → un;
    // a slip up or down a row is rarer on the phone's tall keys).
    CHECK_EQ(space("it", Strength::Gentle, "Ho visto ", "ub", "it"), "un");
}

void testStrong()
{
    // Strong: a valid word one slip away from a much likelier one is fixed
    // after a previous word; Normal never replaces a valid word.
    auto space = [](Strength strength, const std::string &text, const std::string &typed) {
        EngineParams p;
        p.strength = strength;
        p.corrector.completions = true;
        Engine e(p);
        for (const char *l : {"en", "it", "de"})
            e.addLanguage(dictDir + "/" + l + ".pfd");
        e.setLayout(layout("en"));
        std::vector<double> prior(3, 1.0);
        prior[e.languageIndex("en")] *= 3.0;
        e.startText(u(text), prior);
        const Result r = e.process(tapsFor(u(typed)));
        return r.autocorrect >= 0 ? s8(r.suggestions[r.autocorrect].word) : typed;
    };
    const std::string text = "I went to the station and waited for the train. I think he ";
    CHECK_EQ(space(Strength::Normal, text, "wad"), "wad");
    CHECK_EQ(space(Strength::Strong, text, "wad"), "was");
    CHECK_EQ(space(Strength::Strong, text, "was"), "was");
    CHECK_EQ(space(Strength::Strong, text, "said"), "said");
    // Not the first word of a sentence: there is no previous word.
    CHECK_EQ(space(Strength::Strong, "I went to the station and waited for the train. ", "Wad"), "Wad");
    // A single letter is never replaced (t → it was).
    CHECK_EQ(space(Strength::Normal, "I think ", "t"), "t");
    CHECK_EQ(space(Strength::Strong, "I think ", "p"), "p");

    // Only within one language: an Italian word in English text is not a
    // slip for an English word (bene: been), though each dictionary lists
    // the other's word, rarely.
    CHECK_EQ(space(Strength::Strong, "When do you leave ", "bene"), "bene");
    CHECK_EQ(space(Strength::Strong, "Have you added ", "bene"), "bene");
}

void testDigits()
{
    // A number row over the top letter row, as on the phone with it on.
    std::vector<Key> keys = layout("en").keys();
    float top = keys[0].y;
    for (const Key &k : keys)
        top = std::min(top, k.y);
    std::vector<Key> row;
    for (const Key &k : keys)
        if (k.y == top)
            row.push_back(k);
    std::sort(row.begin(), row.end(), [](const Key &a, const Key &b) { return a.x < b.x; });
    for (size_t i = 0; i < row.size() && i < 10; ++i)
        keys.push_back({U"1234567890"[i], row[i].x, top - row[i].height, row[i].width, row[i].height});
    EngineParams p;
    p.strength = Strength::Normal;
    p.corrector.completions = true;
    Engine e(p);
    e.addLanguage(dictDir + "/en.pfd");
    e.setLayout(KeyModel(keys, layout("en").sigma()));
    auto process = [&](const std::string &text, const std::string &typed) {
        e.startText(u(text), {});
        return e.process(tapsFor(u(typed)));
    };
    auto space = [&](const std::string &text, const std::string &typed) {
        const Result r = process(text, typed);
        return r.autocorrect >= 0 ? s8(r.suggestions[r.autocorrect].word) : typed;
    };
    // A slip onto the digit above a letter.
    CHECK_EQ(space("This is an ", "exampl3"), "example");
    CHECK_EQ(space("I don't know ", "ab9ut"), "about");
    // The digit is a letter typed on the number row, not an extra tap: tes5
    // is test (or rest), not yes.
    const Result r = process("I think this is the ", "tes5");
    CHECK(!r.suggestions.empty() && (s8(r.suggestions[0].word) == "test" || s8(r.suggestions[0].word) == "rest"));
    CHECK(std::none_of(r.suggestions.begin(), r.suggestions.end(),
                       [](const Suggestion &s) { return s8(s.word) == "yes"; }));
    // Only a letter in the digit's place: names and codes stay, and a
    // letter and a digit is always a code (a4 was at).
    for (const char *w : {"ps4", "h2o", "win7", "b2b", "a4", "f1", "i5", "g7"})
        CHECK_EQ(space("I bought a ", w), w);
}

void testOtherLanguageMargin()
{
    // English text with Italian and German loaded: a typo that happens to be
    // a rare word of another language is fixed; a common word of another
    // language, typed on purpose, stays.
    auto space = [](const std::string &text, const std::string &typed, double margin = 12.0) {
        EngineParams p;
        p.strength = Strength::Normal;
        p.corrector.completions = true;
        p.otherLanguageMargin = margin;
        Engine e(p);
        for (const char *l : {"en", "it", "de"})
            e.addLanguage(dictDir + "/" + l + ".pfd");
        e.setLayout(layout("en"));
        std::vector<double> prior(3, 1.0);
        prior[e.languageIndex("en")] *= 3.0;
        e.startText(u(text), prior);
        const Result r = e.process(tapsFor(u(typed)));
        return r.autocorrect >= 0 ? s8(r.suggestions[r.autocorrect].word) : typed;
    };
    const std::string text = "We went to the station and waited for the train. I think ";
    CHECK_EQ(space(text, "thier"), "their");   // Thier: a German surname
    CHECK_EQ(space(text, "tp"), "to");         // TP: an abbreviation
    CHECK_EQ(space(text, "thier", std::numeric_limits<double>::infinity()), "thier");   // the old block
    CHECK_EQ(space(text, "un"), "un");
    CHECK_EQ(space(text, "ti"), "ti");
    CHECK_EQ(space(text, "problema"), "problema");
}

void testSplits()
{
    // Two words typed as one: the space left out or typed as a key above
    // the spacebar. A word of a typing language is never split.
    EngineParams p;
    p.strength = Strength::Normal;
    p.corrector.completions = true;
    Engine e(p);
    for (const char *l : {"en", "it", "de"})
        e.addLanguage(dictDir + "/" + l + ".pfd");
    e.setLayout(layout("en"));
    std::vector<double> prior(3, 1.0);
    prior[e.languageIndex("en")] *= 3.0;
    auto space = [&](const std::string &text, const std::string &typed) {
        e.startText(u(text), prior);
        const Result r = e.process(tapsFor(u(typed)));
        return r.autocorrect >= 0 ? s8(r.suggestions[r.autocorrect].word) : typed;
    };
    const std::string text = "We went to the station and waited for the train. I think ";
    CHECK_EQ(space(text, "thisis"), "this is");
    CHECK_EQ(space(text, "thisnis"), "this is");   // n: a key above the spacebar
    CHECK_EQ(space(text, "into"), "into");          // a word: never split
    CHECK_EQ(space(text, "together"), "together");
}

void testUncertainTaps()
{
    Setup s({"en"});
    // Touched e, lifted on w after "qu": only "que..." makes words.
    CHECK(s.engine.resolveTap(u("qu"), U'w', U'e') == U'e');
    // The lift key stays when it fits better.
    CHECK(s.engine.resolveTap(u("th"), U'e', U'r') == U'e');
    // No word starts either way: the lift key stays.
    CHECK(s.engine.resolveTap(u("xqz"), U'w', U'e') == U'w');
    // Touched f, lifted on d after "le": "led..." fits better then, so the
    // word shows "ledt"; with both keys kept, the whole word is "left",
    // surer than from the letters shown alone.
    CHECK(s.engine.resolveTap(u("le"), U'd', U'f') == U'd');
    s.engine.startText(u("I think that "));
    std::vector<Tap> taps = tapsFor(u("ledt"));
    const Result shown = s.engine.process(taps);
    taps[2].initial = U'f';
    const Result r = s.engine.process(taps);
    CHECK(r.autocorrect >= 0 && s8(r.suggestions[r.autocorrect].word) == "left");
    CHECK(r.confidence > shown.confidence + 0.05);
    // The same tap, shown as the touch-down key (chLifted false): the lift
    // key keeps its weight.
    std::vector<Tap> shownTouched = tapsFor(u("left"));
    shownTouched[2].initial = U'd';
    shownTouched[2].chLifted = false;
    CHECK(s.engine.process(shownTouched).autocorrect < 0);   // left is a word: stays
}

// The word for a swipe through the keys of `letters`, each passed a little
// off its centre.
std::string swiped(Setup &s, const std::string &text, const std::string &letters)
{
    s.engine.startText(u(text));
    const KeyModel keys = layout("en");
    std::vector<SwipePoint> path;
    for (char32_t c : u(letters)) {
        const Key &k = keys.keys()[static_cast<size_t>(keys.indexOf(c))];
        const float off = (path.size() % 2 ? 0.15f : -0.15f) * k.width;
        path.push_back({k.x + off, k.y - off});
    }
    const std::vector<std::u32string> words = s.engine.swipe(path);
    return words.empty() ? std::string() : s8(words[0]);
}

bool has(const std::vector<Suggestion> &bar, const std::string &word)
{
    return std::any_of(bar.begin(), bar.end(), [&](const Suggestion &x) { return s8(x.word) == word; });
}

// EngineParams::suggestOffensive: on, as any other word; off, in the bar and by
// swipe typing only if kept often by the user, never an autocorrection.
void testOffensive()
{
    Learned l, twice;
    for (int k = 0; k < 5; ++k) {
        for (const char *w : {"Shit", "btw"}) {
            l.add("en", u(w), true, u("holy"), true);
            if (k < 2)
                twice.add("en", u(w), true, u("holy"), true);
        }
        l.endText();
        twice.endText();
    }
    for (bool on : {false, true}) {
        Setup s({"en"});
        s.normal();
        EngineParams p = s.engine.params();
        p.suggestOffensive = on;
        s.engine.setParams(p);
        s.engine.startText(u("I said "));
        CHECK(has(s.type("fuckin").suggestions, "fucking") == on);   // a completion
        CHECK(has(s.type("shjt").suggestions, "shit") == on);        // a correction
        CHECK((swiped(s, "I said ", "shit") == "shit") == on);
        s.engine.startText(u("I said "));
        CHECK(on || s.space("shjt") != "shit");
        CHECK((s.space("bitcj") == "bitch") == on);
        if (!on)
            CHECK_EQ(reasonName(s.type("bitcj").reason), "below-normal");   // the best clean word is weighed: birch
        CHECK_EQ(s.space("shit"), "shit");
        CHECK_EQ(s.space("Shit"), "Shit");
        // Shorthands (AttrOffensive too) are typed on purpose only.
        CHECK(!has(s.type("idj").suggestions, "idk") && s.space("idj") != "idk");
        CHECK(swiped(s, "I said ", "btw") != "btw");
        // The user's own next words, once kept often enough.
        s.engine.setLearned(&twice);
        CHECK(has(s.engine.predict(u("Oh holy ")), "Shit") == on);
        s.engine.setLearned(&l);
        const auto next = s.engine.predict(u("Oh holy "));
        CHECK(has(next, "Shit"));
        CHECK(has(next, "btw"));
        s.engine.startText(u("Oh holy "));
        const auto bar = s.type("sh").suggestions;
        CHECK(has(bar, "Shit"));
        CHECK((s.space("shjt") == "Shit" || s.space("shjt") == "shit") == on);
        const std::string swipe = swiped(s, "Oh holy ", "shit");
        CHECK(swipe == "shit" || swipe == "Shit");
        const std::string elsewhere = swiped(s, "I said ", "shit");
        CHECK(elsewhere == "shit" || elsewhere == "Shit");
    }
}

// Flagged words the user learned: in a case the dictionary lacks, and in text of
// another language. Autocorrect writes them only with the switch on.
void testOffensiveLearned()
{
    const auto lowerCase = [](std::string w) {
        std::transform(w.begin(), w.end(), w.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
        return w;
    };
    std::vector<std::string> slips;
    Learned l;
    const char *words[] = {"Whores", "Bitched", "Cunts", "shitted", "fucks", "wanked", "ruined"};
    for (const char *w : words) {
        for (int k = 0; k < 20; ++k) {
            l.add("en", u(w), true, u("very"), true);
            l.endText();
        }
        const std::string word = lowerCase(w);
        for (size_t i = 0; i < word.size(); ++i) {
            slips.push_back(word.substr(0, i) + word.substr(i + 1));
            slips.push_back(word.substr(0, i) + "j" + word.substr(i + 1));
        }
    }
    for (int k = 0; k < 12; ++k) {
        l.add("it", u("fuck"), true, u("grande"), true);
        l.endText();
    }
    for (Strength strength : {Strength::Normal, Strength::Strong}) {
        Setup off({"en"}), on({"en"});
        Setup offIt({"it", "en"}, "en"), onIt({"it", "en"}, "en");
        for (Setup *s : {&off, &on, &offIt, &onIt}) {
            EngineParams p;
            p.strength = strength;
            p.corrector.completions = true;
            p.suggestOffensive = s == &on || s == &onIt;
            s->engine.setParams(p);
            s->engine.setLearned(&l);
            s->engine.startText(u(s == &off || s == &on ? "It was very " : "Il mio amico ha una casa molto grande "));
        }
        int fixed = 0;
        for (const std::string &slip : slips) {
            const std::string offFix = off.space(slip), onFix = on.space(slip);
            for (const char *w : words) {
                if (std::string(w) == "ruined")
                    continue;
                CHECK(offFix == slip || lowerCase(offFix) != lowerCase(w));
                fixed += lowerCase(onFix) == lowerCase(w);
            }
        }
        for (const char *slip : {"ruind", "rujned", "ruimed", "rined"}) {   // ruined: the switch changes nothing
            CHECK_EQ(on.space(slip), off.space(slip));
            CHECK(on.type(slip).reason == off.type(slip).reason);
        }
        CHECK(fixed > static_cast<int>(slips.size()) / 3);
        CHECK(has(on.type("whorea").suggestions, "whores") && has(off.type("whorea").suggestions, "whores"));
        for (const char *slip : {"fuc", "fuxk", "fucj"}) {
            CHECK(has(offIt.type(slip).suggestions, "fuck"));
            CHECK(offIt.space(slip) != "fuck");
            CHECK_EQ(onIt.space(slip), "fuck");
        }
        CHECK(has(offIt.engine.predict(u("Una casa grande ")), "fuck"));
        CHECK(has(onIt.engine.predict(u("Una casa grande ")), "fuck"));
    }
}

// data/rules/LANG.offensive: words the lists don't mark themselves.
void testOffensiveLists()
{
    struct Case { const char *lang, *typed, *word; };
    for (const Case &c : {Case{"fi", "vitt", "vittu"}, {"de", "Arschloc", "Arschloch"}, {"it", "vaffancul", "vaffanculo"},
                          {"hr", "kurv", "kurva"}, {"sr", "курв", "курва"},
                          // Added by the list
                          {"en", "arsehol", "arsehole"}, {"ru", "хуйн", "хуйня"}, {"pl", "kurw", "kurwy"}}) {
        Setup s({c.lang});
        s.normal();
        CHECK(!has(s.type(c.typed).suggestions, c.word));
        CHECK_EQ(s.space(c.word), c.word);
        EngineParams p = s.engine.params();
        p.suggestOffensive = true;
        s.engine.setParams(p);
        CHECK(has(s.type(c.typed).suggestions, c.word));
    }
    // Ordinary words that the AOSP lists mark, and mild ones
    for (const Case &c : {Case{"de", "komen", "kommen"}, {"it", "cines", "cinese"}, {"es", "amarilo", "amarillo"}, {"en", "nakd", "naked"},
                          {"it", "sess", "sesso"}, {"it", "cagar", "cagare"}, {"en", "Dann", "Danny"}}) {
        Setup s({c.lang});
        s.normal();
        CHECK(has(s.type(c.typed).suggestions, c.word));
    }
    // Telex: the word is spelled out, not a correction
    Setup vi({"vi"});
    vi.normal();
    CHECK_EQ(vi.space("loonf"), "lồn");
    CHECK_EQ(vi.space("ddeos"), "đéo");
    CHECK_EQ(vi.space("lonf"), "lonf");   // a mark left out: no fix into one
    Setup viEs({"vi", "es"});
    viEs.normal();
    CHECK_EQ(viEs.space("dedos"), "dedos");   // đéo in Telex, but a word
    CHECK(!has(viEs.type("dedos").suggestions, "đéo"));
    EngineParams any = viEs.engine.params();
    any.suggestOffensive = true;
    viEs.engine.setParams(any);
    viEs.engine.startText();
    CHECK_EQ(viEs.space("dedos"), "đéo");   // as dedo: đeo
    CHECK_EQ(viEs.space("dedo"), "đeo");
    viEs.engine.startText(u("Me duelen los "));
    CHECK_EQ(viEs.space("dedos"), "dedos");
}

void testSwipe()
{
    Setup en({"en"}), it({"it"}, "en");
    CHECK_EQ(swiped(en, "I said ", "keyboard"), "keyboard");
    CHECK_EQ(swiped(en, "I said ", "helo"), "hello");        // doubles: one key
    // A loop on a key: words with its letter doubled first, the rest in order.
    using W = std::vector<std::u32string>;
    CHECK(preferDoubles(W{U"of", U"off", U"or"}, U"f", 5) == (W{U"off", U"of", U"or"}));
    CHECK(preferDoubles(W{U"of", U"or"}, U"f", 5) == (W{U"of", U"or"}));
    CHECK(preferDoubles(W{U"menevä", U"menevää"}, U"ä", 5) == (W{U"menevää", U"menevä"}));
    CHECK(preferDoubles(W{U"menevä", U"menevää"}, U"a", 5) == (W{U"menevää", U"menevä"}));   // base letter
    CHECK(preferDoubles(W{U"kolkan", U"kolkkaan", U"kolkkan"}, U"ka", 5) == (W{U"kolkkaan", U"kolkkan", U"kolkan"}));
    CHECK(preferDoubles(W{U"Soon", U"son"}, U"o", 1) == (W{U"Soon"}));
    CHECK(preferDoubles(W{U"son", U"soon"}, U"o", 1) == (W{U"soon"}));
    CHECK_EQ(swiped(en, "I ", "dont"), "don't");
    CHECK_EQ(swiped(it, "Non so ", "perche"), "perché");
    Setup ca({"ca"});
    CHECK_EQ(swiped(ca, "Vaig al ", "colegi"), "col·legi");   // the dot has no key
    CHECK(applyCase(u("καλά"), 2) == u("ΚΑΛΑ") && applyCase(u("καλά"), 1) == u("Καλά"));
    CHECK(en.engine.swipe({}).empty());
    CHECK(en.engine.swipe({{1, 1}}).empty());
    Learned l;
    en.engine.setLearned(&l);
    CHECK(swiped(en, "I met ", "zorbel") != "zorbel");
    for (int k = 0; k < 5; ++k) {
        l.add("en", u("zorbel"), false, u("met"), true);
        l.endText();
    }
    CHECK_EQ(swiped(en, "I met ", "zorbel"), "zorbel");
}

} // namespace

void testOldSpellings()
{
    // Brazilian Portuguese: the AOSP list predates the 2009 reform
    // (data/rules/pt_BR.respellings). The current spelling stays, the old
    // one becomes it.
    Setup br({"pt_BR", "en"}, "en");
    br.engine.startText(u("Eu tenho "), {1.0, 0.01});
    br.engine.setStrength(Strength::Normal);
    for (const char *w : {"ideias", "cinquenta", "voo", "heroico", "assembleia", "frequente"})
        CHECK_EQ(br.space(w), w);
    CHECK_EQ(br.space("idéias"), "ideias");
    CHECK_EQ(br.space("cinqüenta"), "cinquenta");
    CHECK_EQ(br.space("vôo"), "voo");
    CHECK_EQ(br.space("heróico"), "heroico");
    CHECK_EQ(br.space("papéis"), "papéis");     // oxytone: keeps its accent
    // The past of -ar verbs (pt_BR.paradigms), with c/g/ç spelt before e.
    for (const char *w : {"telefonei", "instalei", "fiquei", "paguei", "comecei"})
        CHECK_EQ(br.space(w), w);
    // European Portuguese: both spellings of silent consonants in use.
    Setup pt({"pt_PT", "en"}, "en");
    pt.engine.startText(u("Eu tenho a "), {1.0, 0.01});
    pt.engine.setStrength(Strength::Normal);
    for (const char *w : {"perceção", "percepção", "ação", "acção", "facto", "contacto"})
        CHECK_EQ(pt.space(w), w);
    CHECK_EQ(pt.space("heróico"), "heroico");
    // German: spellings of before 1996 from older texts.
    Setup de({"de", "en"}, "de");
    de.engine.startText(u("Ich weiß, "), {1.0, 0.01});
    de.engine.setStrength(Strength::Normal);
    CHECK_EQ(de.space("daß"), "dass");
    CHECK_EQ(de.space("Fluß"), "Fluss");
    CHECK_EQ(de.space("Fuß"), "Fuß");           // long vowel: ß stays
    // Romanian: î inside a word before 1993.
    Setup ro({"ro", "en"}, "en");
    ro.engine.setStrength(Strength::Normal);
    CHECK_EQ(ro.space("cînd"), "când");
    // Spanish: imperatives with pronouns take an accent; the list had some
    // without (es.respellings), others only in conversation (one-source
    // tatoeba). Verb forms beside a noun with an accent stay (titulo).
    Setup es({"es", "en"}, "en");
    es.engine.startText(u("Por favor, "), {1.0, 0.01});
    es.engine.setStrength(Strength::Normal);
    for (const char *w : {"muéstrame", "déjame", "cuéntame", "titulo", "calculo"})
        CHECK_EQ(es.space(w), w);
    CHECK_EQ(es.space("muestrame"), "muéstrame");
    CHECK_EQ(es.space("olvidate"), "olvidate");   // olvídate (rarer than olvidaré) is offered
    CHECK_EQ(es.space("dejame"), "déjame");
}

void testMoreLanguages()
{
    // Danish: aa, oe, ae stand for å, ø, æ, and a plain o reaches ø.
    Setup da({"da", "en"}, "en");
    CHECK_EQ(da.space("paa"), "på");
    CHECK_EQ(da.first("sondag"), "søndag");
    // Missing from the AOSP list, added by the supplement: never "I".
    CHECK_EQ(da.space("vi"), "vi");
    // Romanian: cedilla letters match the comma-below ones of the list.
    Setup ro({"ro"}, "en");
    CHECK_EQ(ro.first("aşa"), "așa");
    // Spanish: a plain verb form stays (acelero, "I accelerate").
    Setup es({"es"}, "en");
    CHECK_EQ(es.space("acelero"), "acelero");
    CHECK_EQ(es.space("manana"), "mañana");

    // French on AZERTY, where ç has no key: typed as c, it comes back.
    Setup fr({"fr", "en"}, "phone-azerty");
    fr.engine.startText(u("Je ne sais pas, mais "), {1.0, 0.01});
    fr.engine.setStrength(Strength::Normal);
    CHECK_EQ(fr.space("ca"), "ça");
    CHECK_EQ(fr.space("garcon"), "garçon");
    CHECK_EQ(fr.space("jai"), "j'ai");   // English has "jai": only an apostrophe added

    // Finnish: forms the list lacks, made by the rules of fi.rules, stand.
    Setup fi({"fi", "en"}, "phone-nordic");
    fi.engine.setStrength(Strength::Normal);
    const Dictionary &fd = fi.engine.dictionary(0);
    CHECK(fd.isWordForm(u("kännykkänsäkin")));       // kännykkä + nsä + kin
    CHECK(fd.isWordForm(u("Professorinsa")));        // professori + nsa
    CHECK(fd.isWordForm(u("pyöräparkkipaikkaa")));   // pyörä + parkki + paikkaa
    CHECK(fd.isWordForm(u("juna-asemallakin")));
    CHECK(!fd.isWordForm(u("talo")));           // a word of the list
    CHECK(!fd.isWordForm(u("vani")));           // stem too short
    CHECK(!fd.isWordForm(u("tomni")));          // possessive after a consonant
    CHECK(!fd.isWordForm(u("kirjsn")));
    CHECK_EQ(fi.space("kännykkänsäkin"), "kännykkänsäkin");
    CHECK_EQ(fi.space("pyöräparkkipaikkaa"), "pyöräparkkipaikkaa");
    CHECK_EQ(fi.space("kirjsn"), "kirjan");
    // Other languages have no such rules.
    CHECK(!fi.engine.dictionary(1).hasWordForms());

    // The typing languages can be replaced.
    Engine e;
    CHECK(e.addLanguage(dictDir + "/en.pfd"));
    e.clearLanguages();
    CHECK(e.languageCount() == 0);
    CHECK(e.process(tapsFor(u("teh"))).suggestions.empty());
    CHECK(e.addLanguage(dictDir + "/it.pfd"));
    e.setLayout(layout("it"));
    CHECK_EQ(e.language(0), "it");
    CHECK(!e.process(tapsFor(u("ciap"))).suggestions.empty());
}

void testSingleLetterCase()
{
    Setup s({"en", "it", "de"});
    for (Strength st : {Strength::Normal, Strength::Gentle, Strength::Strong}) {
        s.engine.setStrength(st);
        s.engine.startText(u("Yesterday after work "));
        Result r = s.engine.process(tapsFor(u("i")));
        CHECK(r.autocorrect == 0 && r.suggestions[0].word == u("I"));
        // Italian text: i is "the".
        s.engine.startText(u("Ieri dopo il lavoro con "));
        r = s.engine.process(tapsFor(u("i")));
        CHECK(r.autocorrect < 0);
        // Other single letters stay.
        s.engine.startText(u("Yesterday after work "));
        CHECK(s.engine.process(tapsFor(u("u"))).autocorrect < 0);
    }
    s.engine.setStrength(Strength::Normal);
}

void testContractions()
{
    Setup s({"en"});
    for (Strength st : {Strength::Normal, Strength::Strong}) {
        s.engine.setStrength(st);
        for (const auto &c : std::vector<std::pair<const char *, const char *>>{
                 {"cant", "can't"}, {"wont", "won't"}, {"whats", "what's"}}) {
            s.engine.startText(u("Yesterday after work "));
            Result r = s.engine.process(tapsFor(u(c.first)));
            CHECK(r.autocorrect == 0 && r.suggestions[0].word == u(c.second));
        }
        // Words in their own right stay (their contraction is a suggestion).
        for (const char *w : {"id", "ill", "lets"}) {
            s.engine.startText(u("Yesterday after work "));
            CHECK(s.engine.process(tapsFor(u(w))).autocorrect < 0);
        }
        // A listed misspelling typed as it is: its word, not a slip onto a
        // more frequent one (im: in).
        s.engine.startText(u("Yesterday after work "));
        Result r = s.engine.process(tapsFor(u("im")));
        CHECK(r.autocorrect == 0 && r.suggestions[0].word == u("I'm"));
    }
    s.engine.setStrength(Strength::Normal);
    // Everyday frequencies (find-boosts.py, build-dict.py): written-text
    // function words come down, conversation words go up. AOSP: in 210,
    // I'm 116; Tatoeba in:I'm 3.5:1, about 15-20 steps.
    {
        const Dictionary &d = s.engine.dictionary(0);
        auto freq = [&](const char *w) {
            const uint32_t n = d.findExact(u(w));
            return n ? static_cast<int>(d.node(n).freq) : -1;
        };
        CHECK(freq("in") < 210);
        CHECK(freq("in") - freq("I'm") <= 25);
    }

    // German text: im is a word.
    Setup de({"de", "en"});
    de.engine.setStrength(Strength::Normal);
    de.engine.startText(u("Wir waren gestern "));
    CHECK(de.engine.process(tapsFor(u("im"))).autocorrect < 0);
    // Everyday frequencies (find-boosts.py): süß is common in conversation
    // (Tatoeba aus:süß 40:1, the AOSP list e^10:1), so suss is not taken for
    // a slip onto aus.
    de.engine.startText(u("Das ist "));
    CHECK(de.space("suss") != "aus");

    // Letters that are a word only with a capital (the name Jaime, the
    // acronym MN) are not capitalised when another reading is likelier:
    // j'aime; m'n is offered, mn stays. A word stored with its capital is
    // still capitalised (haus: Haus).
    Setup fr({"fr", "en"});
    fr.engine.setStrength(Strength::Normal);
    fr.engine.startText(u("Je pense que "));
    CHECK_EQ(fr.space("jaime"), "j'aime");
    Setup nl({"nl", "en"}, "en");
    nl.engine.setStrength(Strength::Normal);
    nl.engine.startText(u("Ik ga met "));
    const Result mn = nl.engine.process(tapsFor(u("mn")));
    CHECK(mn.autocorrect < 0);
    CHECK(std::any_of(mn.suggestions.begin(), mn.suggestions.end(),
                      [](const Suggestion &x) { return x.word == u("m'n"); }));
    Setup de2({"de", "en"});
    de2.engine.setStrength(Strength::Normal);
    de2.engine.startText(u("Ich gehe ins "));
    CHECK_EQ(de2.space("haus"), "Haus");
}

void testUnknownWords()
{
    // The letter model: a string shaped like the language's words scores
    // better than one with unlikely letters.
    Dictionary en, it;
    CHECK(en.open(dictDir + "/en.pfd") && en.hasLetterModel());
    CHECK(it.open(dictDir + "/it.pfd") && it.hasLetterModel());
    CHECK(en.letterCost(u("norn")) + 3 < en.letterCost(u("bprn")));
    CHECK(en.letterCost(u("kowalsky")) + 10 < en.letterCost(u("xqztkwvb")));
    CHECK(it.letterCost(u("ugo")) + 2 < en.letterCost(u("ugo")));   // an Italian name
    CHECK(en.letterCost(u("nörn")) > en.letterCost(u("norn")));     // a letter it doesn't know
    CHECK(en.letterMeanCost() > 1.0 && en.letterMeanCost() < 3.0);

    // Words missing from the dictionaries: a name stays as typed, the same
    // slip in unlikely letters is still fixed, and so are typos. Long
    // letters one change from a word are that word misspelled (recieve);
    // a long name further from one stays (Wiggin), and so does one that is
    // two words joined (Welland). The letter model alone: without the cost
    // of a capital on words stored in lower case (testCapitalNames).
    EngineParams p;
    p.strength = Strength::Normal;
    p.capitalLowerCost = p.capitalLowerCostNouns = 0;
    Engine e(p);
    for (const char *l : {"en", "it", "de"})
        e.addLanguage(dictDir + "/" + l + ".pfd");
    e.setLayout(layout("en"));
    std::vector<double> prior(3, 1.0);
    prior[e.languageIndex("en")] *= 3.0;
    auto space = [&](const std::string &typed) {
        e.startText(u("Yesterday I went to see "), prior);
        const Result r = e.process(tapsFor(u(typed)));
        return r.autocorrect >= 0 ? s8(r.suggestions[r.autocorrect].word) : typed;
    };
    CHECK_EQ(space("Norn"), "Norn");       // Born with a fixed cost per letter
    CHECK_EQ(space("Farrer"), "Farrer");   // Career
    CHECK_EQ(space("Wiggin"), "Wiggin");   // Within
    CHECK_EQ(space("Welland"), "Welland"); // Well and
    CHECK_EQ(space("Bprn"), "Born");
    CHECK_EQ(space("Bqttle"), "Battle");
    CHECK_EQ(space("hpuse"), "house");
    CHECK_EQ(space("becuase"), "because");
    CHECK_EQ(space("recieve"), "receive");
    CHECK_EQ(space("goverment"), "government");
    CHECK_EQ(space("occured"), "occurred");

    // Long letters two changes from a word (two slips): that word, even
    // when they look like the language's (conoleanno in Italian).
    std::vector<double> itPrior(3, 1.0);
    itPrior[e.languageIndex("it")] *= 3.0;
    e.setLayout(layout("it"));
    e.startText(u("Domani è il mio "), itPrior);
    const Result r = e.process(tapsFor(u("conoleanno")));
    CHECK(r.autocorrect >= 0 && r.suggestions[r.autocorrect].word == u("compleanno"));
}

void testShorthands()
{
    // Chat shorthands (LANG.shorthands) stand when typed, at Strong too,
    // and are never suggested: bn (bene) is not non, nn (non) not NN.
    for (Strength strength : {Strength::Normal, Strength::Strong}) {
        EngineParams p;
        p.strength = strength;
        p.corrector.completions = true;
        Engine e(p);
        for (const char *l : {"it", "en", "de"})
            e.addLanguage(dictDir + "/" + l + ".pfd");
        e.setLayout(layout("it"));
        std::vector<double> prior(3, 1.0);
        prior[e.languageIndex("it")] *= 3.0;
        for (const char *before : {"Ciao ", "Va bene, ", "Non so "})
            for (const char *typed : {"bn", "nn", "cmq"}) {
                e.startText(u(before), prior);
                const Result r = e.process(tapsFor(u(typed)));
                CHECK(r.autocorrect < 0);
            }
        e.startText(u("Ciao "), prior);
        const Result r = e.process(tapsFor(u("b")));
        CHECK(std::none_of(r.suggestions.begin(), r.suggestions.end(),
                           [](const Suggestion &s) { return s8(s.word) == "bn"; }));
    }
}

void testCapitalNames()
{
    // A capital after a word: a name, left alone (cant, wont and whats are
    // stored as misspellings of can't, won't, what's); at a sentence start
    // it is only the sentence's capital. Slips in unlikely letters are still
    // fixed, and so are German nouns.
    EngineParams p;
    p.strength = Strength::Normal;
    Engine e(p);
    for (const char *l : {"en", "it", "de"})
        e.addLanguage(dictDir + "/" + l + ".pfd");
    e.setLayout(layout("en"));
    std::vector<double> prior(3, 1.0);
    prior[e.languageIndex("en")] *= 3.0;
    auto space = [&](const std::string &before, const std::string &typed) {
        e.startText(u(before), prior);
        const Result r = e.process(tapsFor(u(typed)));
        return r.autocorrect >= 0 ? s8(r.suggestions[r.autocorrect].word) : typed;
    };
    CHECK_EQ(space("Yesterday I met Mr ", "Cant"), "Cant");
    CHECK_EQ(space("Yesterday I met Mr ", "Wont"), "Wont");
    CHECK_EQ(space("Yesterday I met Mr ", "Whats"), "Whats");
    CHECK_EQ(space("", "Cant"), "Can't");
    CHECK_EQ(space("It was late. ", "Cant"), "Can't");
    CHECK_EQ(space("I really ", "cant"), "can't");
    for (const char *name : {"Bartle", "Vincenzi", "Norn"})
        CHECK_EQ(space("Yesterday I went to see ", name), name);
    // A slip in a word stored with its capital is fixed (Oreland: Ireland,
    // a name too).
    CHECK_EQ(space("Yesterday I went to see ", "Lomdon"), "London");
    CHECK_EQ(space("Yesterday I went to see ", "Bqttle"), "Battle");
    CHECK_EQ(space("Yesterday I went to see ", "Hpuse"), "House");
    // All capitals: not a name's capital.
    CHECK_EQ(space("Yesterday I really ", "CANT"), "CAN'T");

    // German text: a capital is every noun's. A slip in one is fixed; a
    // word stored in lower case is less likely (Hinger: Hunger more than
    // hinter).
    std::vector<double> de(3, 1.0);
    de[e.languageIndex("de")] *= 3.0;
    e.setLayout(layout("de"));
    e.startText(u("Gestern war ich mit meinem "), de);
    Result r = e.process(tapsFor(u("Freumd")));
    CHECK(r.autocorrect >= 0 && r.suggestions[r.autocorrect].word == u("Freund"));
    e.startText(u("Ich habe "), de);
    r = e.process(tapsFor(u("Hinger")));
    CHECK(r.autocorrect < 0 && !r.suggestions.empty() && r.suggestions[0].word == u("Hunger"));
    // A rare name typed in lower case (Suess) does not keep the letters
    // as a word: suess is süß.
    e.startText(u("Der Kuchen ist wirklich sehr "), de);
    r = e.process(tapsFor(u("suess")));
    CHECK(r.autocorrect >= 0 && r.suggestions[r.autocorrect].word == u("süß"));
    // ok (stored as OK, rare in written text) stays: confidence 0.58-0.68
    // for in/il, below the two-letter threshold. A guard for step 6g.
    e.startText(u("Ja, alles "), de);
    r = e.process(tapsFor(u("ok")));
    CHECK(r.autocorrect < 0);
    std::vector<double> it(3, 1.0);
    it[e.languageIndex("it")] *= 3.0;
    e.setLayout(layout("it"));
    e.startText(u("Tutto "), it);
    r = e.process(tapsFor(u("ok")));
    CHECK(r.autocorrect < 0);
    // With a capital at the start of a text, still the word typed: Sms is
    // sms (en.lowercase) with its capital, not SMS in another
    // case, so And does not replace it.
    Engine two(p);
    for (const char *l : {"en", "it"})
        two.addLanguage(dictDir + "/" + l + ".pfd");
    two.setLayout(layout("en"));
    two.startText(u(""), {3.0, 1.0});
    r = two.process(tapsFor(u("Sms")));
    CHECK(r.autocorrect < 0);
}

void testSlipShortcuts()
{
    // Strong: a valid word that AOSP lists as mostly a slip (foe: for) is
    // fixed where the previous word is known to be followed by the fix,
    // and left alone elsewhere; contractions (id: I'd) are never fixed.
    Setup s({"en", "it", "de"});
    s.engine.setStrength(Strength::Strong);
    auto space = [&](const std::string &before, const std::string &typed) {
        s.engine.startText(u(before));
        return s.space(typed);
    };
    CHECK_EQ(space("Thanks ", "foe"), "for");
    CHECK_EQ(space("I was waiting ", "foe"), "for");
    CHECK_EQ(space("He was my worst ", "foe"), "foe");
    CHECK_EQ(space("a friend or a ", "foe"), "foe");
    CHECK_EQ(space("I think ", "id"), "id");
    CHECK_EQ(space("Yesterday after work ", "ill"), "ill");
    // Normal never replaces a valid word.
    s.engine.setStrength(Strength::Normal);
    CHECK_EQ(space("Thanks ", "foe"), "foe");
}

void testFinalApostrophe()
{
    // Italian po' is a word (find-supplement.py: final-apostrophe), not
    // a slip for può; perche' still becomes perché.
    Setup s({"it", "en", "de"});
    s.engine.setStrength(Strength::Normal);
    // (Contexts long enough for the language to be sure: autocorrect
    // waits until then.)
    s.engine.startText(u("Oggi sono andato al mare e ho aspettato un "));
    CHECK_EQ(s.space("po'"), "po'");
    s.engine.startText(u("Oggi sono andato al mare ma non so "));
    CHECK_EQ(s.space("perche'"), "perché");
}

void testStrengths()
{
    // The strengths share one model; Gentle asks a larger share of the
    // probability (freind: friend at about 0.7).
    Setup s({"en"});
    s.engine.setStrength(Strength::Normal);
    s.engine.startText(u("Yesterday after work I "));
    CHECK_EQ(s.space("freind"), "friend");
    s.engine.setStrength(Strength::Gentle);
    s.engine.startText(u("Yesterday after work I "));
    CHECK_EQ(s.space("freind"), "freind");
    CHECK_EQ(s.space("becuase"), "because");
    s.engine.setStrength(Strength::Normal);
}

void testReasons()
{
    // Result::reason: which decision ended Engine::process (for tools).
    Setup s({"en"});
    auto reason = [&](const std::string &before, const std::string &typed) {
        s.engine.startText(u(before));
        return std::string(reasonName(s.type(typed).reason));
    };
    s.engine.setStrength(Strength::Normal);
    CHECK_EQ(reason("Yesterday after work I ", "freind"), "applied");
    CHECK_EQ(reason("Yesterday after work I ", "form"), "typed-is-word");
    s.engine.setStrength(Strength::Gentle);
    CHECK_EQ(reason("Yesterday after work I ", "freind"), "below-gentle");
    s.engine.setStrength(Strength::Strong);
    CHECK_EQ(reason("He was my worst ", "foe"), "slip-shortcut");
    s.engine.setStrength(Strength::Off);
    CHECK_EQ(reason("Yesterday after work I ", "freind"), "strength-off");
    Setup de({"de"});
    de.engine.setStrength(Strength::Normal);
    CHECK_EQ(std::string(reasonName(de.type("haus").reason)), "case-fix");
}

void testLearnedRules()
{
    CHECK(learnableNewWord(u("Mitton")));
    CHECK(learnableNewWord(u("NASA")));
    CHECK(!learnableNewWord(u("NASAX")));
    CHECK(!learnableNewWord(u("mp3")));
    CHECK(!learnableNewWord(u("x")));

    // Learned after 3 different texts, not 3 uses in one.
    Learned l;
    for (int k = 0; k < 3; ++k)
        l.add("en", u("Mitton"), false, u("met"), true);
    CHECK(l.language("en")->word(u("mitton")) == nullptr);
    l.endText();
    l.add("en", u("Mitton"), false, u("met"), true);
    CHECK(l.language("en")->word(u("mitton")) == nullptr);
    l.endText();
    l.add("en", u("Mitton"), false, u("met"), true);
    const Learned::Word *w = l.language("en")->word(u("mitton"));
    CHECK(w != nullptr && w->isNew && s8(w->spelling) == "Mitton");
    CHECK(l.isLearnedNew(u("MITTON")));
    CHECK(l.language("it") == nullptr);   // per language
    // No pairs with it while pending; then pairs between real words.
    CHECK(l.language("en")->next.count(u("met")) == 1);
    CHECK(l.language("en")->next.at(u("met")).at(u("mitton")) == 1);
    l.add("en", u("said"), true, u("Mitton"), false);
    CHECK(l.language("en")->next.at(u("mitton")).at(u("said")) == 1);
    l.forget(u("mitton"));
    CHECK(!l.isLearnedNew(u("Mitton")));
    CHECK(l.language("en")->next.count(u("mitton")) == 0);
    CHECK(l.language("en")->next.count(u("met")) == 0);

    // Too slow: the second text comes after the window, the count starts
    // over.
    LearnParams p;
    p.newWordWindow = 100;
    p.newWordTexts = 2;
    Learned slow(p);
    slow.add("en", u("zorbel"), false, u("a"), true);
    slow.endText();
    for (int k = 0; k < 120; ++k)
        slow.add("en", u("the"), true, u(""), false);
    slow.add("en", u("zorbel"), false, u("a"), true);
    CHECK(slow.language("en")->word(u("zorbel")) == nullptr);
    // A sentence start's capital is not the word's.
    slow.endText();
    slow.add("en", u("Zorbel"), false, u(""), false);
    w = slow.language("en")->word(u("zorbel"));
    CHECK(w != nullptr && s8(w->spelling) == "zorbel");

    // Fading by words typed.
    LearnParams f;
    f.fadeEvery = 10;
    f.fade = 0.5;
    Learned fading(f);
    fading.add("en", u("rare"), true, u(""), false);
    for (int k = 0; k < 30; ++k)
        fading.add("en", u("the"), true, u(""), false);
    CHECK(fading.language("en")->word(u("rare")) != nullptr);   // scheduled only
    CHECK(fading.maintenanceDue());
    fading.takeChanges();
    fading.maintain();   // three fadings due (typed 31)
    CHECK(!fading.maintenanceDue());
    CHECK(fading.language("en")->word(u("rare")) == nullptr);   // 1 → 0.5 → 0.25: gone
    CHECK(fading.language("en")->word(u("the")) != nullptr);
    CHECK(fading.takeChanges().rewrite.count("en") == 1);
    CHECK(fading.language("en")->nextFade == 40);

    // Trimmed over the cap: the least used, then the one kept longest ago.
    LearnParams t;
    t.maxWords = 2;
    Learned trimmed(t);
    for (const char *w : {"bbb", "aaa", "ccc", "ccc"})
        trimmed.add("en", u(w), true, u(""), false);
    trimmed.maintain();   // 3 words: over 2 + 10%
    CHECK(trimmed.language("en")->words.size() == 2);
    CHECK(trimmed.language("en")->words.count(u("bbb")) == 0);   // as often as aaa, kept before it
    CHECK(trimmed.language("en")->words.count(u("aaa")) == 1);

    // Changes for storage, and loading them back.
    Learned a;
    a.add("en", u("the"), true, u(""), false);
    a.add("en", u("house"), true, u("the"), true);
    Learned::Changes c = a.takeChanges();
    CHECK(c.words.size() == 2 && c.pairs.size() == 2 && c.languages.count("en") == 1 && !c.cleared);
    CHECK(a.takeChanges().empty());
    a.forget(u("house"));
    c = a.takeChanges();
    CHECK(c.words.count({"en", u("house")}) == 1 && c.pairs.count(std::make_tuple(std::string("en"), u("the"), u("house"))) == 1);
    for (int k = 0; k < 3; ++k) {
        a.add("en", u("Mitton"), false, u("the"), true);
        a.endText();
    }
    Learned b;
    for (const auto &w : a.language("en")->words)
        b.restoreWord("en", w.first, w.second);
    for (const auto &p : a.language("en")->next)
        for (const auto &n : p.second)
            b.restorePair("en", p.first, n.first, n.second);
    b.restoreLanguage("en", a.language("en")->typed, a.language("en")->nextFade);
    b.finishRestore();
    CHECK(b.isLearnedNew(u("mitton")));
    CHECK(b.language("en")->total == a.language("en")->total);
    CHECK(b.language("en")->pairs == a.language("en")->pairs);
    CHECK(b.takeChanges().empty());
    a.clear();
    CHECK(a.takeChanges().cleared);
}

void testLearnedEngine()
{
    Setup s({"en", "it", "de"});
    Learned l;
    s.engine.setLearned(&l);
    s.engine.startText(u("I met "));
    const std::string before = s.space("zorbel");
    // The user keeps typing it, in three texts.
    for (int k = 0; k < 3; ++k) {
        CHECK(!s.engine.isKnown(u("zorbel")));
        l.add("en", u("I"), true, u(""), false);
        l.add("en", u("met"), true, u("I"), true);
        l.add("en", u("zorbel"), false, u("met"), true);
        l.add("en", u("today"), true, u("zorbel"), false);
        l.endText();
    }
    s.engine.startText(u("I met "));
    CHECK_EQ(s.space("zorbel"), "zorbel");   // a word now: left alone
    // Suggested while typed, and as a correction.
    const Result r = s.type("zorb");
    bool suggested = false;
    for (const Suggestion &g : r.suggestions)
        suggested = suggested || s8(g.word) == "zorbel";
    CHECK(suggested);
    CHECK_EQ(s.space("zprbel"), "zorbel");
    // Next words: after "met", zorbel comes up; after zorbel, today.
    const auto next = s.engine.predict(u("I met "));
    CHECK(!next.empty() && std::any_of(next.begin(), next.end(), [](const Suggestion &g) { return s8(g.word) == "zorbel"; }));
    const auto after = s.engine.predict(u("I met zorbel "));
    CHECK(!after.empty() && s8(after[0].word) == "today");
    // A word close to a common one: corrected until learned, then left.
    s.engine.startText(u("I met "));
    CHECK_EQ(s.space("tomorow"), "tomorrow");
    for (int k = 0; k < 3; ++k) {
        l.add("en", u("tomorow"), false, u("met"), true);
        l.endText();
    }
    CHECK_EQ(s.space("tomorow"), "tomorow");
    CHECK_EQ(s.space("tomorrow"), "tomorrow");
    // Forgotten: as before.
    l.forget(u("tomorow"));
    CHECK_EQ(s.space("tomorow"), "tomorrow");
    l.forget(u("zorbel"));
    s.engine.startText(u("I met "));
    CHECK_EQ(s.space("zorbel"), before);
    // Without learned data the engine is as it was.
    s.engine.setLearned(nullptr);
    CHECK_EQ(s.space("zorbel"), before);
}

int main(int argc, char **argv)
{
    if (argc < 3) {
        std::fprintf(stderr, "usage: engine-test DICT_DIR LAYOUT_DIR\n");
        return 2;
    }
    dictDir = argv[1];
    layoutDir = argv[2];
    scriptDir = argc > 3 ? argv[3] : "";
    telexCases = argc > 4 ? argv[4] : "";
    testUtf8();
    testTelexReader();
    testTelexMarks();
    testScriptCase();
    testScriptWords();
    testScriptSentences();
    testScriptApplyCase();
    if (!scriptDir.empty()) {
        testGreekDictionary();
        testOwnLetters();
    } else {
        std::printf("no SCRIPT_DICT_DIR: Greek and Russian dictionary tests skipped\n");
    }
    testWords();
    testCatalan();
    testDictionary();
    testBulgarian();
    testKeyModel();
    testCorrections();
    testAccentVariants();
    testSerbian();
    testOffensive();
    testOffensiveLearned();
    testOffensiveLists();
    testLanguages();
    testNextWords();
    testUncertainTaps();
    testContext();
    testOtherLanguageWords();
    testFirstWord();
    testStrong();
    testDigits();
    testOtherLanguageMargin();
    testSingleLetterCase();
    testContractions();
    testSplits();
    testUnknownWords();
    testShorthands();
    testCapitalNames();
    testStrengths();
    testSlipShortcuts();
    testFinalApostrophe();
    testReasons();
    testMoreLanguages();
    testOldSpellings();
    testLearnedRules();
    testLearnedEngine();
    testSwipe();
    testForms();
    testTonePlacement();
    testNewTones();
    testTelex();
    if (failures)
        std::printf("%d check(s) failed\n", failures);
    else
        std::printf("all checks passed\n");
    return failures ? 1 : 0;
}
