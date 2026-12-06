// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include <cstddef>
#include <memory>
#include <string>
#include <utility>
#include <vector>

namespace libime {
class PinyinContext;
class PinyinIME;
class PinyinPrediction;
} // namespace libime

// Pinyin typed into libime: the reading, its candidates and the commits,
// with the user's learning kept in USER_DIR (user.history, user.dict).
// Candidates of equal score are put in a fixed order (by text), as libime's
// own order of ties can change from run to run.
class PinyinSession
{
public:
    // Throws std::runtime_error if the data can't be loaded.
    PinyinSession(const std::string &dataDir, const std::string &userDir);
    ~PinyinSession();

    void configure(bool fuzzy, bool correction, bool learning);
    // The CJK characters the phone's fonts can draw (hex ranges, a line
    // each): candidates with others are left out. No file: all are shown.
    void loadDrawable(const std::string &path);

    void type(const std::string &letters);
    // Undoes the last selection if there is one (as fcitx5 does), else
    // deletes the last letter.
    void backspace();
    // These return the text to commit, or "" while some reading is left.
    std::string select(size_t index);
    std::string selectFirst();
    // The selected part and the letters left, as typed.
    std::string raw();
    // A new field: no reading, no previous words.
    void reset();

    bool empty() const;
    // The reading as shown: selected characters, then the pinyin left.
    std::string preedit(int *cursorUtf16) const;
    size_t candidateCount() const { return m_order.size(); }
    struct Candidate {
        std::string text;
        bool whole;   // takes all the pinyin left
    };
    std::vector<Candidate> candidates(size_t from, size_t count) const;
    // Next words after the last commit.
    std::vector<std::string> predict(size_t count) const;

    // What the files hold now (the settings may have deleted them).
    void reloadLearning();
    // The text before the cursor changed (deleted, pasted): no previous words.
    void forgetContext();

private:
    void update();
    std::string finish(std::string text, bool learn);
    void save() const;
    void loadLearning();
    void writeCount() const;
    void forgetLearning();

    std::string m_userDir;
    std::unique_ptr<libime::PinyinIME> m_ime;
    std::unique_ptr<libime::PinyinContext> m_context;
    std::unique_ptr<libime::PinyinPrediction> m_prediction;
    std::vector<size_t> m_order;   // shown index: libime's index
    std::vector<std::pair<char32_t, char32_t>> m_drawable;
    bool drawable(const std::string &text) const;
    std::vector<std::string> m_lastWords;
    bool m_learning = true;
};
