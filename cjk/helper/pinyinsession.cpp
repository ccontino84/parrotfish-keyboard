// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "pinyinsession.h"
#include "learningfiles.h"
#include "utf16.h"

#include <libime/core/historybigram.h>
#include <libime/core/userlanguagemodel.h>
#include <libime/pinyin/pinyincontext.h>
#include <libime/pinyin/pinyincorrectionprofile.h>
#include <libime/pinyin/pinyindictionary.h>
#include <libime/pinyin/pinyinime.h>
#include <libime/pinyin/pinyinprediction.h>

#include <algorithm>
#include <cstdio>
#include <fstream>
#include <sstream>
#include <iterator>
#include <stdexcept>
#include <sys/stat.h>

namespace {

bool exists(const std::string &path)
{
    struct stat st;
    return stat(path.c_str(), &st) == 0;
}

// Remembered words before the next reading: the last few are enough.
const size_t ContextWords = 3;

} // namespace

PinyinSession::PinyinSession(const std::string &dataDir, const std::string &userDir)
    : m_userDir(userDir)
{
    for (const char *file : {"/sc.dict", "/zh_CN.lm", "/zh_CN.lm.predict"}) {
        if (!exists(dataDir + file))
            throw std::runtime_error("missing " + dataDir + file);
    }
    auto model = std::make_unique<libime::UserLanguageModel>((dataDir + "/zh_CN.lm").c_str());
    auto dict = std::make_unique<libime::PinyinDictionary>();
    dict->load(libime::PinyinDictionary::SystemDict, (dataDir + "/sc.dict").c_str(),
               libime::PinyinDictFormat::Binary);
    if (exists(dataDir + "/extb.dict")) {
        dict->addEmptyDict();
        dict->load(dict->dictSize() - 1, (dataDir + "/extb.dict").c_str(), libime::PinyinDictFormat::Binary);
    }
    m_ime = std::make_unique<libime::PinyinIME>(std::move(dict), std::move(model));
    loadLearning();

    // fcitx5-chinese-addons' defaults.
    m_ime->setNBest(2);
    m_ime->setWordCandidateLimit(15);
    m_ime->setPartialLongWordLimit(4);
    m_ime->setScoreFilter(1.0F);
    m_ime->setPreeditMode(libime::PinyinPreeditMode::RawText);
    m_ime->setCorrectionProfile(std::make_shared<libime::PinyinCorrectionProfile>(
        libime::BuiltinPinyinCorrectionProfile::Qwerty));
    m_context = std::make_unique<libime::PinyinContext>(m_ime.get());
    m_context->setMaxSentenceLength(35);
    m_prediction = std::make_unique<libime::PinyinPrediction>();
    m_prediction->setUserLanguageModel(m_ime->model());
    m_prediction->setPinyinDictionary(m_ime->dict());
    configure(true, true, true);
}

PinyinSession::~PinyinSession() = default;

void PinyinSession::configure(bool fuzzy, bool correction, bool learning)
{
    libime::PinyinFuzzyFlags flags = libime::PinyinFuzzyFlag::Inner;
    if (fuzzy) {
        flags |= libime::PinyinFuzzyFlag::VE_UE;
        flags |= libime::PinyinFuzzyFlag::CommonTypo;
        flags |= libime::PinyinFuzzyFlag::AdvancedTypo;
        flags |= libime::PinyinFuzzyFlag::Letter;
        flags |= libime::PinyinFuzzyFlag::InnerShort;
    }
    if (correction)
        flags |= libime::PinyinFuzzyFlag::Correction;
    m_ime->setFuzzyFlags(flags);
    m_learning = learning;
    update();
}

void PinyinSession::type(const std::string &letters)
{
    m_context->type(letters);
    update();
}

void PinyinSession::backspace()
{
    if (m_context->selectedLength() > 0)
        m_context->cancel();
    else if (!m_context->empty())
        m_context->backspace();
    update();
}

std::string PinyinSession::select(size_t index)
{
    if (index >= m_order.size())
        return std::string();
    m_context->select(m_order[index]);
    if (!m_context->selected()) {
        update();
        return std::string();
    }
    return finish(m_context->selectedSentence(), true);
}

std::string PinyinSession::selectFirst()
{
    if (m_order.empty())
        return raw();
    std::string text;
    // Each selection takes at least a syllable; the limit only guards that.
    for (int i = 0; i < 64 && text.empty() && !m_order.empty(); ++i)
        text = select(0);
    return text.empty() ? raw() : text;
}

std::string PinyinSession::raw()
{
    const std::string &input = m_context->userInput();
    const size_t selected = m_context->selectedLength();
    return finish(m_context->selectedSentence() + input.substr(std::min(selected, input.size())), false);
}

std::string PinyinSession::finish(std::string text, bool learn)
{
    if (learn) {
        m_lastWords = m_context->selectedWords();
        if (m_learning) {
            m_context->learn();
            save();
        }
    } else {
        m_lastWords.clear();
    }
    if (m_lastWords.size() > ContextWords)
        m_lastWords.erase(m_lastWords.begin(), m_lastWords.end() - ContextWords);
    m_context->clear();
    m_context->setContextWords(m_lastWords);
    update();
    return text;
}

void PinyinSession::reset()
{
    m_context->clear();
    m_context->clearContextWords();
    m_lastWords.clear();
    update();
}

bool PinyinSession::empty() const
{
    return m_context->empty();
}

std::string PinyinSession::preedit(int *cursorUtf16) const
{
    const auto [text, cursor] = m_context->preeditWithCursor();
    if (cursorUtf16)
        *cursorUtf16 = utf16Length(text, cursor);
    return text;
}

std::vector<PinyinSession::Candidate> PinyinSession::candidates(size_t from, size_t count) const
{
    std::vector<Candidate> out;
    const auto &all = m_context->candidates();
    // Paths count from the end of the selections.
    const size_t left = m_context->size() - m_context->selectedLength();
    for (size_t i = from; i < m_order.size() && out.size() < count; ++i) {
        const auto &c = all[m_order[i]];
        const auto &path = c.sentence();
        out.push_back({c.toString(), !path.empty() && path.back()->to()->index() == left});
    }
    return out;
}

std::vector<std::string> PinyinSession::predict(size_t count) const
{
    if (m_lastWords.empty())
        return {};
    return m_prediction->predict(m_lastWords, count);
}

void PinyinSession::loadDrawable(const std::string &path)
{
    m_drawable.clear();
    std::ifstream in(path);
    unsigned long first, last;
    while (in >> std::hex >> first >> last)
        m_drawable.emplace_back(static_cast<char32_t>(first), static_cast<char32_t>(last));
    update();
}

bool PinyinSession::drawable(const std::string &text) const
{
    if (m_drawable.empty())
        return true;
    for (size_t i = 0; i < text.size();) {
        const unsigned char b = static_cast<unsigned char>(text[i]);
        const int length = b < 0x80 ? 1 : b < 0xE0 ? 2 : b < 0xF0 ? 3 : 4;
        char32_t c = length == 1 ? b : b & (0x3F >> (length - 1));
        for (int k = 1; k < length && i + k < text.size(); ++k)
            c = (c << 6) | (static_cast<unsigned char>(text[i + k]) & 0x3F);
        i += length;
        if (c < 0x2E80 || c > 0x3FFFF)
            continue;
        const auto range = std::upper_bound(m_drawable.begin(), m_drawable.end(), c,
                                            [](char32_t v, const std::pair<char32_t, char32_t> &r) {
                                                return v < r.first;
                                            });
        if (range == m_drawable.begin() || c > std::prev(range)->second)
            return false;
    }
    return true;
}

void PinyinSession::update()
{
    const auto &all = m_context->candidates();
    m_order.clear();
    for (size_t i = 0; i < all.size(); ++i)
        if (drawable(all[i].toString()))
            m_order.push_back(i);
    // Runs of equal score in libime's order: sorted by text.
    for (size_t start = 0; start < m_order.size();) {
        size_t end = start + 1;
        while (end < m_order.size() && all[m_order[end]].score() == all[m_order[start]].score())
            ++end;
        if (end - start > 1) {
            std::stable_sort(m_order.begin() + start, m_order.begin() + end, [&all](size_t a, size_t b) {
                return all[a].toString() < all[b].toString();
            });
        }
        start = end;
    }
}

void PinyinSession::save() const
{
    const std::string history = m_userDir + "/" + LearningFiles::History;
    const std::string dict = m_userDir + "/" + LearningFiles::Dict;
    // A failed write (a full disk) or a libime error keeps the files as they were.
    try {
        std::ofstream historyOut(history + ".part", std::ios::binary | std::ios::trunc);
        m_ime->model()->save(historyOut);
        historyOut.close();   // the check must see the flush
        if (!historyOut)
            return;
        std::ofstream dictOut(dict + ".part", std::ios::binary | std::ios::trunc);
        m_ime->dict()->save(libime::PinyinDictionary::UserDict, dictOut, libime::PinyinDictFormat::Binary);
        dictOut.close();
        if (!dictOut)
            return;
    } catch (const std::exception &) {
        return;
    }
    std::rename((history + ".part").c_str(), history.c_str());
    std::rename((dict + ".part").c_str(), dict.c_str());
    writeCount();
}

void PinyinSession::loadLearning()
{
    // Damaged files: nothing learned rather than no Chinese; the next save replaces them.
    try {
        std::ifstream history(m_userDir + "/" + LearningFiles::History, std::ios::binary);
        if (history)
            m_ime->model()->load(history);
        std::ifstream userDict(m_userDir + "/" + LearningFiles::Dict, std::ios::binary);
        if (userDict)
            m_ime->dict()->load(libime::PinyinDictionary::UserDict, userDict, libime::PinyinDictFormat::Binary);
    } catch (const std::exception &) {
        m_ime->model()->history().clear();
        m_ime->dict()->clear(libime::PinyinDictionary::UserDict);
    }
}

// For the settings, which can't ask the helper: the sentences remembered.
void PinyinSession::writeCount() const
{
    std::ostringstream sentences;
    m_ime->model()->history().dump(sentences);
    const std::string text = sentences.str();
    std::ofstream(m_userDir + "/" + LearningFiles::Count, std::ios::trunc) << std::count(text.begin(), text.end(), '\n') << '\n';
}

void PinyinSession::forgetLearning()
{
    m_ime->model()->history().clear();
    m_ime->dict()->clear(libime::PinyinDictionary::UserDict);
    m_lastWords.clear();
    m_context->clearContextWords();
}

void PinyinSession::forgetContext()
{
    m_lastWords.clear();
    m_context->clearContextWords();
    update();
}

void PinyinSession::reloadLearning()
{
    forgetLearning();
    loadLearning();
    update();
}
