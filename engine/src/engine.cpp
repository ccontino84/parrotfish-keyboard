// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "parrotfish/engine.h"
#include "parrotfish/utf8.h"
#include "engine-internal.h"

#include <algorithm>
#include <cmath>
#include <unordered_map>

namespace parrotfish {

using internal::isWordChar;
using internal::lower;

Engine::Engine(EngineParams params)
    : m_params(params)
{
}

Engine::~Engine() = default;

bool Engine::addLanguage(const std::string &dictPath, std::string *error)
{
    auto d = std::make_unique<Dictionary>();
    if (!d->open(dictPath, error))
        return false;
    m_dicts.push_back(std::move(d));
    rebuild();
    return true;
}

void Engine::clearLanguages()
{
    m_dicts.clear();
    rebuild();
}

void Engine::setParams(const EngineParams &params)
{
    m_params = params;
    rebuild();
}

int Engine::languageIndex(const std::string &code) const
{
    for (size_t i = 0; i < m_dicts.size(); ++i)
        if (m_dicts[i]->language() == code)
            return static_cast<int>(i);
    return -1;
}

void Engine::setLayout(const KeyModel &keys)
{
    m_layout = keys.keys();
    m_layoutSigma = keys.sigma();
    rebuild();
}

std::u32string Engine::fold(const std::u32string &word) const
{
    std::u32string out;
    for (char32_t c : word) {
        const char32_t l = utf8::toLower(c);
        auto it = m_base.find(l);
        out.push_back(it == m_base.end() ? utf8::latinBase(l) : it->second);
    }
    return out;
}

void Engine::rebuild()
{
    m_contextNext.clear();
    m_learnedCache.clear();
    m_correctors.clear();
    m_keys = KeyModel(m_layout, m_layoutSigma);
    m_base.clear();
    for (const auto &d : m_dicts)
        for (uint32_t i = 0; i < d->alphabetSize(); ++i)
            m_base[d->letter(i).lower] = d->letter(i).base;
    std::vector<const Dictionary *> dicts;
    for (const auto &d : m_dicts) {
        m_correctors.push_back(std::make_unique<Corrector>(*d, m_keys, m_params.corrector));
        dicts.push_back(d.get());
    }
    m_tracker = LanguageTracker(dicts, m_params.language);
}

Engine::Context Engine::parseContext(const std::u32string &textBefore)
{
    Context ctx;
    size_t end = textBefore.size();
    bool sawSpace = false;
    while (end > 0) {
        const char32_t c = textBefore[end - 1];
        if (isWordChar(c) || c == U'\'' || c == U'-')
            break;
        if (c == U'.' || c == U'!' || c == U'?' || c == U'\n' || c == U'…')
            return ctx;   // a new sentence
        // The Greek question mark: ; (U+037E, or the ; it normalises to) after a Greek letter.
        if ((c == U';' || c == 0x37E) && end >= 2 && internal::isGreekLetter(textBefore[end - 2]))
            return ctx;
        sawSpace = true;
        --end;
    }
    if (end == 0)
        return ctx;
    ctx.sentenceStart = false;
    ctx.insideWord = !sawSpace;
    const std::vector<std::u32string> ws = words(textBefore.substr(0, end));
    if (!ws.empty())
        ctx.prev = ws.back();
    return ctx;
}

std::u32string Engine::asStored(const std::u32string &word) const
{
    std::u32string old = telex::placeTone(word, telex::ToneStyle::Old);
    if (old == word)
        return word;
    const std::vector<double> &w = m_tracker.weights();
    for (size_t i = 0; i < m_dicts.size(); ++i) {
        if (!m_dicts[i]->telex() || !m_dicts[i]->find(old))
            continue;
        for (size_t k = 0; k < m_dicts.size(); ++k)   // toé in Spanish text
            if (k != i && w[k] >= w[i] && knownIn(k, word))
                return word;
        return old;
    }
    return word;
}

std::u32string Engine::asWritten(const std::u32string &word) const
{
    if (m_params.newTones)
        for (const auto &d : m_dicts)
            if (d->telex() && d->find(word))   // not Portuguese põe
                return telex::placeTone(word, telex::ToneStyle::New);
    return word;
}

void Engine::startText(const std::u32string &textBefore, const std::vector<double> &prior)
{
    m_context = parseContext(textBefore);
    m_context.prev = asStored(m_context.prev);
    m_tracker.reset(prior);
    const std::vector<std::u32string> ws = words(textBefore);
    m_textWords = ws.size();
    for (const std::u32string &w : ws)
        m_tracker.observe(asStored(w));
}

void Engine::commit(const std::u32string &word)
{
    ++m_textWords;
    m_tracker.observe(asStored(word));
}

Result Engine::process(const std::vector<Tap> &taps) const
{
    Result r = decide(search(taps), m_params);
    std::u32string typed;
    for (const Tap &t : taps)
        typed.push_back(t.upper ? utf8::toUpper(t.ch) : t.ch);
    for (Suggestion &s : r.suggestions) {
        const std::u32string written = asWritten(s.word);
        if (written != typed)   // tóe beside Spanish toé
            s.word = written;
    }
    return r;
}

bool Engine::swapped(const std::u32string &typed, const std::u32string &word) const
{
    const std::u32string a = fold(typed), b = fold(word);
    if (a.size() != b.size())
        return false;
    size_t i = 0;
    while (i < a.size() && a[i] == b[i])
        ++i;
    return i + 1 < a.size() && a[i] == b[i + 1] && a[i + 1] == b[i]
           && a.compare(i + 2, std::u32string::npos, b, i + 2, std::u32string::npos) == 0;
}

bool Engine::neighbourSwap(const std::u32string &typed, const std::u32string &word) const
{
    const std::u32string a = fold(typed), b = fold(word);
    if (a.size() != b.size())
        return false;
    int k = -1;
    for (size_t i = 0; i < a.size(); ++i) {
        if (a[i] == b[i])
            continue;
        if (k >= 0)
            return false;
        k = static_cast<int>(i);
    }
    const int tapped = k < 0 ? -1 : m_keys.indexOf(a[k]);
    const int meant = k < 0 ? -1 : m_keys.indexOf(b[k]);
    if (tapped < 0 || meant < 0)
        return false;
    const std::vector<int> near = m_keys.neighbours(tapped);
    return std::find(near.begin(), near.end(), meant) != near.end();
}

std::vector<Suggestion> Engine::predict(const std::u32string &textBefore, size_t max, bool capitals) const
{
    const Context ctx = parseContext(textBefore);
    if (ctx.insideWord)
        return {};   // the cursor is right after a word
    const bool sentenceStart = ctx.sentenceStart;
    const std::u32string prev = asStored(ctx.prev);

    const std::vector<double> &w = m_tracker.weights();
    struct Scored { std::u32string word; std::u32string key; double score; double best; size_t dict; };
    std::vector<Scored> merged;
    std::unordered_map<std::u32string, size_t> index;   // key -> merged
    auto add = [&](size_t dict, const std::u32string &word, double score) {
        std::u32string key = lower(word);
        const auto found = index.find(key);
        if (found != index.end()) {
            Scored &s = merged[found->second];
            s.score += score;
            if (score > s.best) {
                s.best = score;
                s.word = word;
                s.dict = dict;
            }
            return;
        }
        index.emplace(key, merged.size());
        merged.push_back({word, std::move(key), score, score, dict});
    };
    for (size_t i = 0; i < m_dicts.size(); ++i) {
        if (w[i] <= 1e-6)
            continue;
        for (const auto &n : nextWords(i, sentenceStart, prev, true))
            add(i, n.first, w[i] * n.second);
    }
    std::sort(merged.begin(), merged.end(),
              [](const Scored &a, const Scored &b) { return a.score > b.score; });

    std::vector<Suggestion> out;
    for (const Scored &s : merged) {
        if (out.size() >= max)
            break;
        if (!offers(s.dict, s.word))
            continue;
        Suggestion sug;
        sug.word = asWritten(s.word);
        if (sentenceStart && capitals && !sug.word.empty())
            sug.word[0] = utf8::toUpper(sug.word[0]);
        sug.cost = -std::log(s.score);
        if (std::none_of(out.begin(), out.end(), [&](const Suggestion &o) { return o.word == sug.word; }))
            out.push_back(sug);
    }
    return out;
}

std::vector<std::pair<std::u32string, double>> Engine::nextWords(size_t i, bool sentenceStart,
                                                                 const std::u32string &prev, bool anyFallback) const
{
    const Dictionary &d = *m_dicts[i];
    std::vector<std::pair<std::u32string, uint8_t>> stored;
    if (sentenceStart) {
        stored = d.nextWords(format::PairStart);
    } else if (!prev.empty()) {
        const uint32_t node = d.find(prev);
        if (node && !(d.attributes(node) & format::AttrMisspelling))
            stored = d.nextWords(node);
    }
    double scale = 1.0;
    if (stored.empty() && anyFallback) {
        stored = d.nextWords(format::PairAny);
        scale = 0.3;   // a fallback: less sure than a real word pair
    }
    std::vector<std::pair<std::u32string, double>> out;
    out.reserve(stored.size());
    for (auto &n : stored)
        out.emplace_back(std::move(n.first),
                         scale * std::exp((static_cast<int>(n.second) - 255) * format::LogStep));

    // The user's next words after the same word.
    const LearnedCache &lc = learnedCache(i);
    if (!lc.lang || (!sentenceStart && prev.empty()))
        return out;
    const std::u32string prevKey = sentenceStart ? std::u32string() : lower(prev);
    const auto next = lc.lang->next.find(prevKey);
    if (next == lc.lang->next.end())
        return out;
    const double m = lc.lang->nextTotal.at(prevKey);
    const double nu = m_params.learnedPairWeight * m / (m + m_params.learnedPairK);
    if (m <= 0 || nu <= 0)
        return out;
    std::unordered_map<std::u32string, size_t> index;
    for (size_t k = 0; k < out.size(); ++k) {
        out[k].second *= 1.0 - nu;
        index.emplace(lower(out[k].first), k);
    }
    // The user's likeliest followers, as many as the dictionary keeps.
    constexpr size_t MaxUserNext = 64;
    std::vector<std::pair<std::u32string, double>> user(next->second.begin(), next->second.end());
    if (user.size() > MaxUserNext) {
        std::nth_element(user.begin(), user.begin() + MaxUserNext - 1, user.end(),
                         [](const std::pair<std::u32string, double> &a, const std::pair<std::u32string, double> &b) {
                             return a.second > b.second;
                         });
        user.resize(MaxUserNext);
    }
    for (const auto &n : user) {
        const double p = nu * n.second / m;
        const auto found = index.find(n.first);
        if (found != index.end()) {
            out[found->second].second += p;
            continue;
        }
        // A word in use (pairs are kept between real words: known or
        // learned), as the user types it.
        const Learned::Word *lw = lc.lang->word(n.first);
        if (!lw)
            continue;
        index.emplace(n.first, out.size());
        out.emplace_back(lw->spelling, p);
    }
    std::stable_sort(out.begin(), out.end(),
                     [](const std::pair<std::u32string, double> &a, const std::pair<std::u32string, double> &b) {
                         return a.second > b.second;
                     });
    return out;
}

uint32_t Engine::offence(size_t i, const std::u32string &word) const
{
    for (size_t k = 0; k < m_dicts.size(); ++k) {
        const Dictionary &d = *m_dicts[(i + k) % m_dicts.size()];
        if (const uint32_t node = d.find(word))
            return d.attributes(node) & (format::AttrOffensive | format::AttrShorthand);
    }
    return 0;
}

bool Engine::offers(size_t i, const std::u32string &word) const
{
    const uint32_t flags = offence(i, word);
    return (flags & format::AttrShorthand) || offers(word, flags, m_params);
}

bool Engine::offers(const std::u32string &word, uint32_t flags, const EngineParams &params) const
{
    if (format::offered(flags, params.suggestOffensive))
        return true;
    if ((flags & format::AttrShorthand) || !m_learned)
        return false;
    const std::u32string key = lower(word);
    for (size_t i = 0; i < m_dicts.size(); ++i) {
        const LearnedCache &lc = learnedCache(i);
        const Learned::Word *lw = lc.lang ? lc.lang->word(key) : nullptr;
        if (lw && lw->count >= params.ownOffensiveCount)
            return true;
    }
    return false;
}

bool Engine::isKnown(const std::u32string &word) const
{
    for (size_t i = 0; i < m_dicts.size(); ++i)
        if (knownIn(i, word))
            return true;
    return false;
}

bool Engine::knownIn(size_t i, const std::u32string &word) const
{
    const Dictionary &d = *m_dicts[i];
    const uint32_t node = d.find(word);
    return node ? !(d.attributes(node) & format::AttrMisspelling) : d.isWordForm(lower(word));
}

std::u32string Engine::previousWord(const std::u32string &textBefore)
{
    const Context ctx = parseContext(textBefore);
    return ctx.sentenceStart ? std::u32string() : ctx.prev;
}

void Engine::learn(Learned &learned, const std::u32string &textBefore, const std::u32string &committed,
                   const std::string &language) const
{
    const int lead = m_tracker.leading();
    if ((lead < 0 && language.empty()) || committed.empty())
        return;
    const std::u32string word = asStored(committed);
    const Context ctx = parseContext(textBefore);
    const std::u32string prev = ctx.sentenceStart ? std::u32string() : asStored(ctx.prev);
    const std::string in = language.empty() ? this->language(static_cast<size_t>(lead)) : language;
    const bool known = isKnown(word);
    const int dict = languageIndex(in);
    if (!known && dict >= 0)
        for (const TelexForm &f : telexForms(static_cast<size_t>(dict), word, false))
            if (f.marks.none())
                return;   // the letters of a word in Telex (vieetj)
    learned.add(in, word, known, prev, !prev.empty() && isKnown(prev));
}

bool Engine::readsAs(const std::u32string &typed, const std::u32string &word, uint32_t languages,
                     telex::Difference *marks) const
{
    bool telex = false;
    for (size_t i = 0; i < m_dicts.size(); ++i)
        telex = telex || ((languages & (1u << i)) && m_dicts[i]->telex());
    telex::Reading reading;
    telex::Spelling spelling;
    if (!telex || !telex::read(typed, &reading) || !telex::spell(word, &spelling)
            || reading.spelling.plain() != spelling.plain())
        return false;
    *marks = telex::compare(reading.spelling, spelling);
    return marks->wrong == 0;
}

void Engine::typedAs(const std::u32string &typed, const std::u32string &committed)
{
    const std::u32string word = asStored(committed);
    const int lead = m_tracker.leading();
    telex::Spelling letters, spelling;
    telex::Difference marks;
    if (lead < 0 || !m_dicts[static_cast<size_t>(lead)]->find(word) || !telex::spell(word, &spelling)
            || spelling.tone == telex::Tone::None || !readsAs(typed, word, 1u << lead, &marks))
        return;
    if (telex::spell(typed, &letters) && letters.tone != telex::Tone::None)
        return;   // a word gone back into: its letters weren't typed
    m_tonesTyped += m_params.telexHabitStep * ((marks.missingTone ? 0.0 : 1.0) - m_tonesTyped);
}

double Engine::learnedUni(const LearnedCache &lc, const std::u32string &key, double dictUni)
{
    if (!lc.lang)
        return dictUni;
    const Learned::Word *w = lc.lang->word(key);
    const double user = w ? w->count / lc.lang->total : 0.0;
    return (1.0 - lc.mu) * dictUni + lc.mu * user;
}

const Engine::LearnedCache &Engine::learnedCache(size_t i) const
{
    if (m_learnedCache.size() != m_dicts.size())
        m_learnedCache.assign(m_dicts.size(), LearnedCache());
    LearnedCache &c = m_learnedCache[i];
    const uint64_t version = m_learned ? m_learned->version() : 0;
    if (c.version == version)
        return c;
    c.version = version;
    c.lang = nullptr;
    c.mu = 0;
    const Learned::Language *lang = m_learned && m_params.learnedWeight > 0
                                    ? m_learned->language(m_dicts[i]->language()) : nullptr;
    if (!lang || lang->total <= 0) {
        c.reach.clear();
        c.reachLetters.clear();
        c.reachVersion = c.reachNewWords = UINT64_MAX;
        return c;
    }
    c.lang = lang;
    const double n = lang->total;
    c.mu = m_params.learnedWeight * n / (n + m_params.learnedK);
    // The search also tries the learned new words (they may be past the
    // corrector's best few). Rebuilt when the new words change, or every 256
    // words typed (a spelling can change).
    constexpr uint64_t ReachEvery = 256;
    if (c.reachNewWords == m_learned->newWordsVersion() && c.reachVersion != UINT64_MAX
            && version - c.reachVersion < ReachEvery)
        return c;
    c.reachNewWords = m_learned->newWordsVersion();
    c.reachVersion = version;
    c.reach.clear();
    c.reachLetters.clear();
    for (const auto &e : lang->words)
        if (e.second.isNew && !e.second.pending)
            c.reach.push_back({e.second.spelling, e.first});
    for (const LearnedCache::Reach &r : c.reach)
        c.reachLetters.push_back(m_correctors[i]->letters(r.word));
    return c;
}

std::vector<Engine::TelexForm> Engine::telexForms(size_t i, const std::u32string &typed, bool prefix) const
{
    std::vector<TelexForm> out;
    telex::Reading reading;
    if (!m_dicts[i]->telex() || !telex::read(typed, &reading))
        return out;
    for (const Dictionary::Form &f : m_dicts[i]->forms(reading.spelling.plain(), prefix)) {
        telex::Spelling word;
        if (telex::spell(f.word, &word))
            out.push_back({f, telex::compare(reading.spelling, word, prefix)});
    }
    return out;
}

char32_t Engine::resolveTap(const std::u32string &word, char32_t lifted, char32_t initial) const
{
    if (initial == 0 || initial == lifted)
        return lifted;
    auto score = [&](char32_t c) {
        const std::u32string prefix = word + c;
        double best = -1e300;
        const std::vector<double> &w = m_tracker.weights();
        for (size_t i = 0; i < m_dicts.size(); ++i) {
            int f = m_dicts[i]->prefixBest(prefix);
            for (const TelexForm &t : telexForms(i, prefix, true))
                if (t.marks.wrong == 0)
                    f = std::max<int>(f, m_dicts[i]->node(t.form.node).best);
            if (f >= 0 && w[i] > 0)
                best = std::max(best, std::log(w[i]) + m_dicts[i]->logProb(static_cast<uint8_t>(f)));
        }
        return best;
    };
    return score(initial) > score(lifted) + m_params.tapSwitchMargin ? initial : lifted;
}


// An apostrophe or hyphen before a letter, or l·l's dot, inside a word.
static bool innerMark(const std::u32string &cur, char32_t c, char32_t next)
{
    auto isL = [](char32_t x) { return x == U'l' || x == U'L'; };
    if (cur.empty())
        return false;
    if (c == U'\'' || c == U'-')
        return isWordChar(next);
    return c == internal::MiddleDot && isL(cur.back()) && isL(next);
}

std::vector<std::u32string> words(const std::u32string &text)
{
    std::vector<std::u32string> out;
    std::u32string cur;
    for (size_t i = 0; i <= text.size(); ++i) {
        char32_t c = i < text.size() ? text[i] : U' ';
        if (c == 0x2019 || c == 0x02BC)
            c = U'\'';
        if (isWordChar(c) || (i + 1 < text.size() && innerMark(cur, c, text[i + 1]))) {
            cur.push_back(c);
        } else if (!cur.empty()) {
            out.push_back(cur);
            cur.clear();
        }
    }
    return out;
}

std::u32string applyCase(const std::u32string &word, const std::vector<Tap> &taps)
{
    if (taps.empty())
        return word;
    const bool allUpper = taps.size() >= 2 && std::all_of(taps.begin(), taps.end(),
                                                          [](const Tap &t) { return t.upper; });
    return applyCase(word, allUpper ? 2 : taps[0].upper ? 1 : 0);
}

std::u32string applyCase(const std::u32string &word, int capitals)
{
    std::u32string out = word;
    if (capitals == 2) {
        for (char32_t &c : out)
            c = internal::upperInCapitals(c);
    } else if (capitals == 1 && !out.empty()) {
        out[0] = utf8::toUpper(out[0]);
    }
    return out;
}



} // namespace parrotfish
