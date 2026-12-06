// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// A stand-in for PinyinSession without libime, for the emulator (i486): a
// few syllables, phrases and next words, with the real helper's protocol,
// partial selection, Backspace and raw commit. "zz" gives 60 candidates, for
// the grid.

#include "pinyinsession.h"
#include "utf16.h"

#include <map>
#include <stdexcept>
#include <sys/stat.h>

// Never created: complete only so that the members' destructors compile.
namespace libime {
class PinyinContext {};
class PinyinIME {};
class PinyinPrediction {};
} // namespace libime

namespace {

const std::map<std::string, std::vector<std::string>> Syllables = {
    {"ni", {"你", "呢", "尼", "泥", "拟"}},   {"hao", {"好", "号", "浩", "豪"}},
    {"wo", {"我", "握", "窝"}},              {"men", {"们", "门", "闷"}},
    {"zhong", {"中", "种", "重", "众"}},     {"guo", {"国", "过", "果", "锅"}},
    {"ren", {"人", "认", "任"}},             {"shi", {"是", "时", "十", "事", "市"}},
    {"de", {"的", "得", "德"}},              {"le", {"了", "乐"}},
    {"yi", {"一", "以", "已", "意", "衣"}},   {"qi", {"起", "其", "气", "七"}},
    {"ma", {"吗", "妈", "马"}},              {"xie", {"谢", "写", "些"}},
    {"zai", {"在", "再"}},                   {"jian", {"见", "件", "建"}},
    {"zz", {}},
};
const std::map<std::string, std::string> Phrases = {
    {"nihao", "你好"}, {"women", "我们"}, {"zhongguo", "中国"}, {"xiexie", "谢谢"},
    {"zaijian", "再见"}, {"yiqi", "一起"}, {"zhongguoren", "中国人"},
};
const std::vector<std::string> NextWords = {"的", "了", "是", "在", "我们", "一起", "中国", "谢谢"};
const char *const Many = "的一是在不了有和人这中大为上个国我以要他时来用们生到作地于出就分对成会可主发年动同工也能下过子说产种面而方后多定行学法所民得经";

struct Option {
    std::string text;
    size_t syllables;   // how many of the reading's syllables it takes
};

struct State {
    std::string input;                    // the letters typed, after the selections
    std::vector<std::string> taken;       // the selections' letters, for Backspace
    std::vector<std::string> selected;    // and their text
    std::vector<std::string> syllables;   // input, split
    std::vector<Option> candidates;
    std::string lastCommit;
};
State s;

// Longest known syllable first; an unknown letter stands alone.
std::vector<std::string> split(const std::string &input)
{
    std::vector<std::string> out;
    for (size_t i = 0; i < input.size();) {
        size_t len = 1;
        for (size_t n = std::min<size_t>(6, input.size() - i); n > 1; --n) {
            if (Syllables.count(input.substr(i, n))) {
                len = n;
                break;
            }
        }
        out.push_back(input.substr(i, len));
        i += len;
    }
    return out;
}

std::string joined(const std::vector<std::string> &parts, const std::string &separator)
{
    std::string out;
    for (const std::string &p : parts)
        out += (out.empty() ? "" : separator) + p;
    return out;
}

std::string firstChar(const std::string &syllable)
{
    const auto it = Syllables.find(syllable);
    return it != Syllables.end() && !it->second.empty() ? it->second[0] : syllable;
}

void refresh(std::vector<size_t> &order)
{
    s.syllables = split(s.input);
    s.candidates.clear();
    if (!s.syllables.empty()) {
        std::string sentence;
        for (const std::string &syl : s.syllables)
            sentence += firstChar(syl);
        s.candidates.push_back({sentence, s.syllables.size()});
        const auto phrase = Phrases.find(s.input);
        if (phrase != Phrases.end() && phrase->second != sentence)
            s.candidates.push_back({phrase->second, s.syllables.size()});
        const std::string &first = s.syllables[0];
        const auto chars = Syllables.find(first);
        if (first == "zz") {
            const std::string many = Many;
            for (size_t i = 0; i + 3 <= many.size(); i += 3)
                s.candidates.push_back({many.substr(i, 3), 1});
        } else if (chars != Syllables.end() && s.syllables.size() > 1) {
            for (const std::string &c : chars->second)
                s.candidates.push_back({c, 1});
        } else if (chars != Syllables.end()) {
            for (size_t i = 1; i < chars->second.size(); ++i)
                s.candidates.push_back({chars->second[i], 1});
        }
    }
    order.clear();
    for (size_t i = 0; i < s.candidates.size(); ++i)
        order.push_back(i);
}

} // namespace

PinyinSession::PinyinSession(const std::string &dataDir, const std::string &userDir)
    : m_userDir(userDir)
{
    struct stat info;
    if (stat(dataDir.c_str(), &info) != 0)
        throw std::runtime_error("no data folder " + dataDir);
}

PinyinSession::~PinyinSession() = default;

void PinyinSession::configure(bool, bool, bool learning)
{
    m_learning = learning;
}

void PinyinSession::loadDrawable(const std::string &) {}

void PinyinSession::type(const std::string &letters)
{
    s.input += letters;
    update();
}

void PinyinSession::backspace()
{
    if (!s.taken.empty()) {
        s.input = s.taken.back() + s.input;
        s.taken.pop_back();
        s.selected.pop_back();
    } else if (!s.input.empty()) {
        s.input.pop_back();
    }
    update();
}

std::string PinyinSession::select(size_t index)
{
    if (index >= s.candidates.size())
        return std::string();
    const Option c = s.candidates[index];
    std::string letters;
    for (size_t i = 0; i < c.syllables && i < s.syllables.size(); ++i)
        letters += s.syllables[i];
    s.taken.push_back(letters);
    s.selected.push_back(c.text);
    s.input = s.input.substr(letters.size());
    if (!s.input.empty()) {
        update();
        return std::string();
    }
    return finish(joined(s.selected, ""), true);
}

std::string PinyinSession::selectFirst()
{
    if (s.candidates.empty())
        return raw();
    std::string text;
    while (text.empty() && !s.candidates.empty())
        text = select(0);
    return text;
}

std::string PinyinSession::raw()
{
    return finish(joined(s.selected, "") + s.input, false);
}

std::string PinyinSession::finish(std::string text, bool learn)
{
    s.lastCommit = learn ? text : std::string();
    s.input.clear();
    s.taken.clear();
    s.selected.clear();
    update();
    return text;
}

void PinyinSession::reset()
{
    s = State();
    update();
}

bool PinyinSession::empty() const
{
    return s.input.empty() && s.selected.empty();
}

std::string PinyinSession::preedit(int *cursorUtf16) const
{
    const std::string text = joined(s.selected, "") + joined(s.syllables, " ");
    if (cursorUtf16)
        *cursorUtf16 = utf16Length(text);
    return text;
}

std::vector<PinyinSession::Candidate> PinyinSession::candidates(size_t from, size_t count) const
{
    std::vector<Candidate> out;
    for (size_t i = from; i < m_order.size() && out.size() < count; ++i) {
        const auto &c = s.candidates[m_order[i]];
        out.push_back({c.text, c.syllables == s.syllables.size()});
    }
    return out;
}

std::vector<std::string> PinyinSession::predict(size_t count) const
{
    if (s.lastCommit.empty())
        return {};
    return std::vector<std::string>(NextWords.begin(), NextWords.begin() + std::min(count, NextWords.size()));
}

void PinyinSession::reloadLearning() {}
void PinyinSession::forgetContext() { s.lastCommit.clear(); }

void PinyinSession::update()
{
    refresh(m_order);
}
