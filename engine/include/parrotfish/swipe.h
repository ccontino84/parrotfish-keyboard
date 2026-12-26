// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#pragma once

#include "parrotfish/keymodel.h"

#include <cstddef>
#include <cstdint>
#include <functional>
#include <string>
#include <vector>

namespace parrotfish {

class Dictionary;

// A point of a finger's path, in the keys' coordinates.
struct SwipePoint { float x, y; };

// Distances in key widths, costs in nats. Fitted on real swipes (English,
// German, Spanish, French, Italian, Polish).
struct SwipeParams {
    float step = 0.25f;           // between the path's points
    float sigmaX = 0.49f, sigmaY = 0.48f;   // the finger's spread at a key
    float ends = 1.3f;            // weight of the first and the last key's cost
    float keyCap = 9.0f;          // a key's highest cost (not at the ends)
    float keyGain = 0.503f;       // for every key passed
    float lineSigma = 0.439f, lineWeight = 0.108f;   // straying from the line between two keys
    float lineCap = 16.0f;
    float direction = 0.811f;     // moving another way than the line
    float lmWeight = 0.545f;      // of a word's probability
    // The search: what a point of the path still to come costs at least,
    // the margin after the best word, and its limit of trie nodes.
    float restPerPoint = 0.15f;
    float margin = 10.0f;
    size_t maxNodes = 16000;
};

// The words a path may stand for. The path must pass each word's keys in
// order and go from one to the next along the line between them: the
// cheapest alignment, by dynamic programming over the dictionaries' tries,
// best first.
class SwipeDecoder
{
public:
    SwipeDecoder(const KeyModel &keys, const std::vector<SwipePoint> &path, SwipeParams params = {});

    struct Match {
        std::u32string word;   // as stored
        float path = 0;        // the alignment's cost
        double cost = 0;       // with the word's
        size_t dict = 0;
    };
    // A dictionary to search: `prior` is added to its words' costs;
    // wordCost: a word's whole language cost, from its stored spelling and
    // log P(word); offers: whether a word flagged AttrOffensive may come.
    struct Source {
        const Dictionary *dict;
        double prior;
        std::function<double(const std::u32string &word, double logProb)> wordCost;
        std::function<bool(const std::u32string &word, uint32_t flags)> offers;
    };
    // Cheapest first; a word can come once per dictionary and spelling.
    std::vector<Match> search(const std::vector<Source> &sources);

    // The alignment's cost for one word; infinite if it has a letter no key types.
    float match(const std::u32string &word);

    // The path is a swipe: long enough to leave its first key.
    bool usable() const { return m_points.size() >= 3; }
    size_t points() const { return m_points.size(); }
    size_t nodes() const { return m_nodes; }   // visited by the last search

private:
    // The keys a letter may be swiped on: its own, and its base letter's.
    struct LetterKeys { int own = -1, base = -1; bool silent = false; };
    LetterKeys keysOf(char32_t lower, char32_t base) const;
    const std::vector<float> &line(int from, int to);
    // The costs at each point of the path of having just passed key `to`,
    // from those for `from` (-1: the first key). Returns the estimate of the
    // whole path's cost.
    float pass(const float *in, int from, int to, float *out);
    float matchFrom(const std::vector<LetterKeys> &letters, size_t at, int key, const std::vector<float> &costs);

    KeyModel m_keys;                         // in key widths
    SwipeParams m_params;
    std::vector<SwipePoint> m_points;        // `step` apart
    std::vector<float> m_atKey;              // [key][point]
    std::vector<std::vector<float>> m_lines; // [from][to], made when needed
    size_t m_nodes = 0;
};

// `words` (best first) with those that double more of `doubles` first,
// otherwise in order, at most `max`. `doubles`: lowercase letters of keys
// looped on during the swipe; each matches its letter or one with the same
// Latin base (a loop on a matches ää), once.
std::vector<std::u32string> preferDoubles(const std::vector<std::u32string> &words,
                                          const std::u32string &doubles, size_t max);

} // namespace parrotfish
