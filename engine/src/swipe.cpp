// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "parrotfish/swipe.h"
#include "engine-internal.h"
#include "parrotfish/dictionary.h"
#include "parrotfish/utf8.h"

#include <algorithm>
#include <cmath>
#include <limits>
#include <queue>

namespace parrotfish {

namespace {

constexpr float Never = 1e30f;

float letterKeyWidth(const std::vector<Key> &keys)
{
    std::vector<float> widths;
    for (const Key &k : keys)
        if (k.width > 0)
            widths.push_back(k.width);
    if (widths.empty())
        return 1.0f;
    std::nth_element(widths.begin(), widths.begin() + static_cast<long>(widths.size() / 2), widths.end());
    return widths[widths.size() / 2];
}

KeyModel scaled(const KeyModel &model, float unit)
{
    std::vector<Key> keys = model.keys();
    for (Key &k : keys)
        k = {k.ch, k.x / unit, k.y / unit, k.width / unit, k.height / unit};
    return KeyModel(std::move(keys), model.sigma());
}

// The path with its points `step` apart (the last one kept).
std::vector<SwipePoint> resample(const std::vector<SwipePoint> &path, float unit, float step)
{
    std::vector<SwipePoint> out;
    float left = step;
    for (size_t i = 0; i < path.size(); ++i) {
        const SwipePoint b{path[i].x / unit, path[i].y / unit};
        if (i == 0) {
            out.push_back(b);
            continue;
        }
        const SwipePoint a{path[i - 1].x / unit, path[i - 1].y / unit};
        const float length = std::hypot(b.x - a.x, b.y - a.y);
        float at = 0;
        while (length - at >= left) {
            at += left;
            const float f = at / length;
            out.push_back({a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f});
            left = step;
        }
        left -= length - at;
    }
    if (path.empty())
        return out;
    const SwipePoint end{path.back().x / unit, path.back().y / unit};
    if (out.size() < 2 || std::hypot(out.back().x - end.x, out.back().y - end.y) > step * 0.4f)
        out.push_back(end);
    else
        out.back() = end;
    return out;
}

} // namespace

SwipeDecoder::SwipeDecoder(const KeyModel &keys, const std::vector<SwipePoint> &path, SwipeParams params)
    : m_params(params)
{
    const float unit = letterKeyWidth(keys.keys());
    m_keys = scaled(keys, unit);
    m_points = resample(path, unit, m_params.step);
    const size_t n = m_points.size(), count = m_keys.keys().size();
    m_atKey.resize(count * n);
    m_lines.resize(count * count);
    for (size_t k = 0; k < count; ++k) {
        const Key &key = m_keys.keys()[k];
        for (size_t i = 0; i < n; ++i) {
            const float dx = (m_points[i].x - key.x) / m_params.sigmaX;
            const float dy = (m_points[i].y - key.y) / m_params.sigmaY;
            const float c = 0.5f * (dx * dx + dy * dy);
            const bool end = i == 0 || i == n - 1;
            m_atKey[k * n + i] = (end ? m_params.ends * c : std::min(c, m_params.keyCap)) - m_params.keyGain;
        }
    }
}

SwipeDecoder::LetterKeys SwipeDecoder::keysOf(char32_t lower, char32_t base) const
{
    LetterKeys out;
    if (internal::isWordMark(lower) || lower == U'’') {
        out.silent = true;
        return out;
    }
    if (lower == U'ß')
        base = U's';
    out.own = m_keys.indexOf(lower);
    out.base = base == lower ? -1 : m_keys.indexOf(base);
    if (out.own < 0)
        std::swap(out.own, out.base);
    return out;
}

const std::vector<float> &SwipeDecoder::line(int from, int to)
{
    std::vector<float> &v = m_lines[static_cast<size_t>(from) * m_keys.keys().size() + static_cast<size_t>(to)];
    if (!v.empty())
        return v;
    const size_t n = m_points.size();
    v.resize(n);
    const Key &a = m_keys.keys()[static_cast<size_t>(from)], &b = m_keys.keys()[static_cast<size_t>(to)];
    const float vx = b.x - a.x, vy = b.y - a.y;
    const float length2 = std::max(1e-6f, vx * vx + vy * vy), length = std::sqrt(length2);
    for (size_t i = 0; i < n; ++i) {
        const SwipePoint &p = m_points[i];
        const float t = std::min(1.0f, std::max(0.0f, ((p.x - a.x) * vx + (p.y - a.y) * vy) / length2));
        const float ex = (p.x - a.x - t * vx) / m_params.lineSigma, ey = (p.y - a.y - t * vy) / m_params.lineSigma;
        const SwipePoint &before = m_points[i > 0 ? i - 1 : 0], &after = m_points[std::min(n - 1, i + 1)];
        const float tx = after.x - before.x, ty = after.y - before.y, moved = std::hypot(tx, ty);
        const float along = moved > 1e-6f ? (tx * vx + ty * vy) / (moved * length) : 0.0f;
        v[i] = m_params.lineWeight * 0.5f * std::min(ex * ex + ey * ey, m_params.lineCap)
                + m_params.direction * 0.5f * (1 - along);
    }
    return v;
}

float SwipeDecoder::pass(const float *in, int from, int to, float *out)
{
    const size_t n = m_points.size();
    const float *at = &m_atKey[static_cast<size_t>(to) * n];
    if (from < 0) {
        std::fill(out, out + n, Never);
        out[0] = at[0];
        return at[0] + m_params.restPerPoint * static_cast<float>(n - 1);
    }
    const std::vector<float> &l = line(from, to);
    float best = Never, run = Never;   // run: on the way since a point before i
    for (size_t i = 0; i < n; ++i) {
        run = std::min(run + l[i], in[i]);
        out[i] = run + at[i];
        best = std::min(best, out[i] + m_params.restPerPoint * static_cast<float>(n - 1 - i));
    }
    return best;
}

float SwipeDecoder::matchFrom(const std::vector<LetterKeys> &letters, size_t at, int key, const std::vector<float> &costs)
{
    while (at < letters.size() && (letters[at].silent || (key >= 0 && (letters[at].own == key || letters[at].base == key))))
        ++at;
    if (at == letters.size())
        return key < 0 ? Never : costs.back();
    float best = Never;
    std::vector<float> next(m_points.size());
    for (int to : {letters[at].own, letters[at].base}) {
        if (to < 0)
            continue;
        pass(costs.data(), key, to, next.data());
        best = std::min(best, matchFrom(letters, at + 1, to, next));
    }
    return best;
}

float SwipeDecoder::match(const std::u32string &word)
{
    std::vector<LetterKeys> letters;
    for (char32_t c : word) {
        const char32_t l = utf8::toLower(c);
        letters.push_back(keysOf(l, utf8::latinBase(l)));
        if (!letters.back().silent && letters.back().own < 0)
            return std::numeric_limits<float>::infinity();
    }
    const float cost = m_points.empty() ? Never : matchFrom(letters, 0, -1, {});
    return cost >= Never / 2 ? std::numeric_limits<float>::infinity() : cost;
}

std::vector<SwipeDecoder::Match> SwipeDecoder::search(const std::vector<Source> &sources)
{
    m_nodes = 0;
    std::vector<Match> out;
    const size_t n = m_points.size();
    if (n < 2)
        return out;

    std::vector<std::vector<LetterKeys>> letters;
    for (const Source &s : sources) {
        letters.emplace_back();
        for (uint32_t i = 0; i < s.dict->alphabetSize(); ++i)
            letters.back().push_back(keysOf(s.dict->letter(static_cast<uint16_t>(i)).lower,
                                            s.dict->letter(static_cast<uint16_t>(i)).base));
    }

    // A prefix of the trie, its letters by the chain of `before`, and the
    // costs after its last key (a block of n in `pool`).
    struct State { uint32_t node; int key; int before; size_t costs; char32_t ch; uint16_t dict; };
    struct Entry {
        float estimate;
        int state;
        bool operator<(const Entry &o) const { return estimate > o.estimate; }
    };
    std::vector<State> states;
    std::vector<float> pool;
    std::vector<int> users;        // per block: states not yet expanded
    std::vector<size_t> unused;
    std::priority_queue<Entry> queue;
    auto block = [&] {
        if (!unused.empty()) {
            const size_t b = unused.back();
            unused.pop_back();
            users[b] = 0;
            return b;
        }
        users.push_back(0);
        pool.resize(users.size() * n);
        return users.size() - 1;
    };
    auto release = [&](size_t b) {
        if (--users[b] == 0)
            unused.push_back(b);
    };
    double best = std::numeric_limits<double>::infinity();
    const auto wordOf = [&](int state) {
        std::u32string word;
        for (; state >= 0; state = states[static_cast<size_t>(state)].before)
            word.push_back(states[static_cast<size_t>(state)].ch);
        std::reverse(word.begin(), word.end());
        return word;
    };

    // The children of `parent` (-1: the root of `dict`).
    const auto expand = [&](int parent, uint16_t dict, float pathEstimate) {
        const Source &source = sources[dict];
        const Dictionary &d = *source.dict;
        const int key = parent < 0 ? -1 : states[static_cast<size_t>(parent)].key;
        const size_t costs = parent < 0 ? 0 : states[static_cast<size_t>(parent)].costs;
        for (uint32_t c = d.firstChild(parent < 0 ? 0 : states[static_cast<size_t>(parent)].node); c; ++c) {
            const format::Node &node = d.node(c);
            const LetterKeys &l = letters[dict][node.ch];
            const bool same = l.silent || (key >= 0 && (l.own == key || l.base == key));
            for (int to : {l.own, same ? -1 : l.base}) {
                if (!same && to < 0)
                    continue;
                if (same && key < 0)
                    break;   // an apostrophe first
                ++m_nodes;
                const size_t b = same ? costs : block();
                float estimate = pathEstimate;   // the path's part
                if (!same)
                    estimate = pass(parent < 0 ? nullptr : &pool[costs * n], key, to, &pool[b * n]);
                ++users[b];
                const double language = source.prior - m_params.lmWeight * d.logProb(node.best);
                if (estimate + language > best + m_params.margin) {
                    release(b);
                } else {
                    states.push_back({c, same ? key : to, parent, b, d.letter(node.ch).cp, dict});
                    queue.push({static_cast<float>(estimate + language), static_cast<int>(states.size()) - 1});
                    const float path = pool[b * n + n - 1];
                    if (d.isTerminal(c) && path < Never / 2
                            && !(d.attributes(c) & format::AttrMisspelling)) {
                        const std::u32string word = wordOf(static_cast<int>(states.size()) - 1);
                        const double cost = path + source.prior + source.wordCost(word, d.logProb(node.freq));
                        if (cost < best + m_params.margin && (!(d.attributes(c) & format::AttrOffensive)
                                                              || source.offers(word, d.attributes(c)))) {
                            best = std::min(best, cost);
                            out.push_back({word, path, cost, dict});
                        }
                    }
                }
                if (same)
                    break;
            }
            if (d.isLastSibling(c))
                break;
        }
    };

    for (size_t i = 0; i < sources.size(); ++i)
        expand(-1, static_cast<uint16_t>(i), 0);
    while (!queue.empty() && m_nodes < m_params.maxNodes) {
        const Entry e = queue.top();
        queue.pop();
        if (e.estimate > best + m_params.margin)
            break;
        const State s = states[static_cast<size_t>(e.state)];
        const double language = sources[s.dict].prior
                - m_params.lmWeight * sources[s.dict].dict->logProb(sources[s.dict].dict->node(s.node).best);
        expand(e.state, s.dict, static_cast<float>(e.estimate - language));
        release(s.costs);
    }
    std::sort(out.begin(), out.end(), [](const Match &a, const Match &b) { return a.cost < b.cost; });
    while (!out.empty() && out.back().cost > best + m_params.margin)
        out.pop_back();
    return out;
}

namespace {

int doublesMatched(const std::u32string &word, const std::u32string &doubles)
{
    std::vector<bool> used(doubles.size(), false);
    int matched = 0;
    for (size_t i = 0; i + 1 < word.size(); ++i) {
        const char32_t a = utf8::toLower(word[i]);
        if (a != utf8::toLower(word[i + 1]))
            continue;
        for (size_t d = 0; d < doubles.size(); ++d) {
            if (!used[d] && (a == doubles[d] || utf8::latinBase(a) == utf8::latinBase(doubles[d]))) {
                used[d] = true;
                ++matched;
                ++i;
                break;
            }
        }
    }
    return matched;
}

} // namespace

std::vector<std::u32string> preferDoubles(const std::vector<std::u32string> &words,
                                          const std::u32string &doubles, size_t max)
{
    std::vector<int> matched;
    for (const std::u32string &word : words)
        matched.push_back(doublesMatched(word, doubles));
    std::vector<size_t> order(words.size());
    for (size_t i = 0; i < order.size(); ++i)
        order[i] = i;
    std::stable_sort(order.begin(), order.end(), [&](size_t a, size_t b) { return matched[a] > matched[b]; });
    std::vector<std::u32string> out;
    for (size_t i = 0; i < order.size() && out.size() < max; ++i)
        out.push_back(words[order[i]]);
    return out;
}

} // namespace parrotfish
