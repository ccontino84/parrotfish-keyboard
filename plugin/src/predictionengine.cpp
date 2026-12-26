// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "predictionengine.h"
#include "learnedkey.h"
#include "languages.h"

#include "parrotfish/swipe.h"
#include "parrotfish/utf8.h"

#include <QDate>
#include <QDir>
#include <QLocale>
#include <algorithm>
#include <memory>
#include <cmath>
#include <QElapsedTimer>
#include <QFile>
#include <QtDebug>

namespace {

const int MaxSuggestions = 10;
// Undos of the same autocorrection that stop it.
const int UndosToStop = LearningStore::UndosToStop;
// slips.log counts the words typed in batches of this many.
const int SlipsWordBatch = 50;

parrotfish::EngineParams mvpParams()
{
    parrotfish::EngineParams params;
    params.strength = parrotfish::Strength::Normal;
    params.corrector.completions = true;
    return params;
}

} // namespace

PredictionEngine::PredictionEngine(QObject *parent)
    : QAbstractListModel(parent)
    , m_engine(mvpParams())
{
    m_dataDir = qEnvironmentVariableIsSet("PARROTFISH_DATA_DIR")
            ? QString::fromLocal8Bit(qgetenv("PARROTFISH_DATA_DIR"))
            : QStringLiteral(PARROTFISH_DATA_DIR);
    // Timing logs (never the typed text) while this file exists.
    m_debug = QFile::exists(QDir::homePath() + QStringLiteral("/.local/share/parrotfish-keyboard/debug"));
    m_store.reset(new LearningStore(LearningStore::defaultPath()));
    m_undos = m_store->undos();
    QElapsedTimer timer;
    timer.start();
    m_store->loadLearned(m_learned);
    m_engine.setLearned(&m_learned);   // "on" until the handler says otherwise
    if (m_debug) {
        size_t words = 0, pairs = 0;
        for (const std::string &code : m_learned.languages()) {
            words += m_learned.language(code)->words.size();
            pairs += m_learned.language(code)->pairs;
        }
        qInfo("parrotfish: learned data loaded in %.1f ms: %zu words, %zu pairs",
              timer.nsecsElapsed() / 1e6, words, pairs);
    }
    m_writer.reset(new StoreWriter(LearningStore::defaultPath()));

    loadLanguages();
    loadFallbackLayout();
}

PredictionEngine::~PredictionEngine()
{
    learnKept();
    saveLearned();
}

void PredictionEngine::setLearning(const QString &mode)
{
    flush();
    const QString value = mode == QLatin1String("privacy") || mode == QLatin1String("off") ? mode
                                                                                         : QStringLiteral("on");
    if (value == m_learning)
        return;
    if (m_learning == QLatin1String("on"))
        learnKept();   // kept while learning was on
    m_learning = value;
    m_kept.valid = false;
    m_engine.setLearned(value == QLatin1String("on") ? &m_learned : nullptr);
    m_results.clear();
    saveLearned();
    emit learningChanged();
    m_contextValid = false;   // the same text, other data
    setContext(m_context);
    if (!m_preedit.isEmpty())
        update();
}

void PredictionEngine::committed(const QString &textBefore, const QString &text)
{
    flush();
    const std::vector<std::u32string> ws = parrotfish::words(toU32(text));
    if (!m_preedit.isEmpty() && m_preedit != m_swipeWord && ws.size() == 1)
        m_engine.typedAs(toU32(m_preedit), ws[0]);
    if (m_learning != QLatin1String("on"))
        return;
    learnKept();   // the word before is kept: the user went on
    std::u32string before = toU32(textBefore);
    const std::string language = leadingLanguage().toStdString();
    const bool sure = confidence() >= m_engine.params().autocorrectConfidence;
    for (size_t i = 0; i < ws.size(); ++i) {
        m_kept = {true, before, ws[i], language, sure};
        if (i + 1 < ws.size()) {   // more than one word: all but the last are kept
            learnKept();
            before += ws[i] + U' ';
        }
    }
}

void PredictionEngine::replaceKept(const QString &corrected, const QString &typed)
{
    if (m_kept.valid && parrotfish::Learned::key(m_kept.word) == parrotfish::Learned::key(toU32(corrected)))
        m_kept.word = toU32(typed);
}

void PredictionEngine::dropKept(const QString &word)
{
    if (word.isEmpty() || m_kept.word == toU32(word))
        m_kept.valid = false;
}

void PredictionEngine::endText(bool closed)
{
    flush();
    if (m_learning == QLatin1String("on")) {
        learnKept();
        m_learned.endText();
    }
    if (closed)
        maintainLearned();
    saveLearned();
}

void PredictionEngine::opened()
{
    if (!m_learned.maintenanceDue())
        return;
    flush();
    maintainLearned();
    saveLearned();
}

void PredictionEngine::maintainLearned()
{
    if (!m_learned.maintenanceDue())
        return;
    QElapsedTimer timer;
    timer.start();
    m_learned.maintain();
    m_results.clear();
    m_contextValid = false;
    if (m_debug)
        qInfo("parrotfish: learned data faded or trimmed in %.1f ms", timer.nsecsElapsed() / 1e6);
}

void PredictionEngine::reloadLearned(const QString &change)
{
    flush();
    m_kept.valid = false;
    saveLearned();
    m_writer->post([change](LearningStore &store) { store.apply(change); });
    m_writer->wait();
    m_learned = parrotfish::Learned(m_learned.params());
    m_store->loadLearned(m_learned);
    m_undos = m_store->undos();
    m_keptSinceSave = 0;
    m_results.clear();
    m_engine.setLearned(m_learning == QLatin1String("on") ? &m_learned : nullptr);
    m_contextValid = false;
    setContext(m_context);
    if (!m_preedit.isEmpty())
        update();
    log(QStringLiteral("learned data reloaded"));
}

void PredictionEngine::setLearnPaused(bool paused)
{
    if (paused == m_learnPaused)
        return;
    flush();
    learnKept();   // a word kept before the pause
    m_learnPaused = paused;
    if (m_debug)
        qInfo("parrotfish: learning %s", paused ? "paused" : "resumed");
    emit learnPausedChanged();
}

void PredictionEngine::learnKept()
{
    if (!m_kept.valid)
        return;
    m_kept.valid = false;
    if (m_learnPaused)
        return;
    m_engine.learn(m_learned, m_kept.before, m_kept.word,
                   m_kept.sure ? m_kept.language : leadingLanguage().toStdString());
    if (++m_keptSinceSave >= 50)
        saveLearned();
}

void PredictionEngine::saveLearned()
{
    m_keptSinceSave = 0;
    const parrotfish::Learned::Changes changes = m_learned.takeChanges();
    if (changes.empty())
        return;
    QElapsedTimer timer;
    timer.start();
    // Copied here (the Learned changes as the user types), stored there.
    auto rows = std::make_shared<LearningStore::LearnedRows>(LearningStore::rows(m_learned, changes));
    const double copied = timer.nsecsElapsed() / 1e6;
    const bool debug = m_debug;
    m_writer->post([rows, copied, debug](LearningStore &store) {
        QElapsedTimer t;
        t.start();
        store.saveLearned(*rows);
        if (debug)
            qInfo("parrotfish: learned data saved in %.1f ms (copied in %.1f ms): %zu words, %zu pairs,"
                  " %zu languages whole", t.nsecsElapsed() / 1e6, copied, rows->words.size(), rows->pairs.size(),
                  rows->rewrite.size());
    });
}

QString PredictionEngine::resultKey() const
{
    return m_preedit + QChar(0x1f) + m_preeditKeys.join(QChar(0x1e)) + QChar(0x1f)
            + QString::number(m_learning == QLatin1String("on") ? m_learned.version() : 0);
}

int PredictionEngine::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_items.size();
}

QVariant PredictionEngine::data(const QModelIndex &index, int role) const
{
    if (role != TextRole || index.row() < 0 || index.row() >= m_items.size())
        return QVariant();
    return m_items.at(index.row());
}

QHash<int, QByteArray> PredictionEngine::roleNames() const
{
    QHash<int, QByteArray> roles;
    roles.insert(TextRole, "text");
    return roles;
}

void PredictionEngine::setPreedit(const QString &preedit)
{
    if (preedit == m_preedit)
        return;
    m_preedit = preedit;
    if (preedit != m_swipeWord)
        m_swipeWord.clear();
    emit preeditChanged();
    // Not now: the search (up to 15 ms on a phone) mustn't hold back the
    // letter the handler sends next. flush() for the result earlier.
    if (!m_updatePending) {
        m_updatePending = true;
        QMetaObject::invokeMethod(this, "flush", Qt::QueuedConnection);
    }
}

void PredictionEngine::flush()
{
    if (!m_updatePending)
        return;
    m_updatePending = false;
    update();
}

void PredictionEngine::setPreeditKeys(const QStringList &keys)
{
    if (keys == m_preeditKeys)
        return;
    m_preeditKeys = keys;   // used at the next update (the handler sets preedit next)
    emit preeditKeysChanged();
}

void PredictionEngine::setLanguages(const QString &languages)
{
    flush();
    if (languages == m_languages)
        return;
    m_languages = languages;
    emit languagesChanged();
    loadLanguages();
    m_contextValid = false;
    // The undo memory stays: it is kept per language.
    setContext(m_context);
}

void PredictionEngine::setScript(const QString &script)
{
    flush();
    if (script == m_script)
        return;
    m_script = script;
    emit scriptChanged();
    loadLanguages();
    m_contextValid = false;
    setContext(m_context);
}

void PredictionEngine::loadLanguages()
{
    // Other dictionaries can change the leading language with no word typed
    // (another script's layout): the spacebar shows it.
    const QString lead = leadingLanguage();
    const Languages &languages = Languages::instance();
    QStringList codes = languages.typing(m_languages, m_script);
    // Other scripts: one language, the keys' (the switch key's).
    if (m_script != QLatin1String("Latn"))
        codes = codes.contains(m_language) ? QStringList{m_language} : codes.mid(0, 1);
    m_engine.clearLanguages();
    m_results.clear();
    bool refused = false;
    const auto add = [this, &languages, &refused](const QString &code) {
        // The next file if one is refused (a download of another format).
        const QStringList files = languages.dictionaryFiles(code);
        for (const QString &file : files) {
            std::string error;
            if (m_engine.addLanguage(file.toStdString(), &error))
                return;
            qWarning("parrotfish: %s", error.c_str());
        }
        refused = refused || !files.isEmpty();
    };
    for (const QString &code : codes)
        add(code);
    if (m_engine.languageCount() == 0 && refused)   // until it is updated
        for (const QString &code : languages.installedOf(languages.defaultLanguages(m_script)))
            add(code);
    const bool none = m_engine.languageCount() == 0 && !languages.isOff(m_languages, m_script);
    const QString problem = refused ? QStringLiteral("unusable")
                          : none && languages.anyInstalled(m_script) ? QStringLiteral("off")
                          : none ? QStringLiteral("none") : QString();
    if (problem != m_dictionaryProblem) {
        m_dictionaryProblem = problem;
        emit dictionaryProblemChanged();
    }
    if (m_debug)
        qInfo("parrotfish: %d typing languages", static_cast<int>(m_engine.languageCount()));
    if (leadingLanguage() != lead)
        emit leadingLanguageChanged();
}

void PredictionEngine::reloadDictionaries()
{
    Languages::instance().refresh();
    flush();
    loadLanguages();
    m_contextValid = false;
    setContext(m_context);
}

void PredictionEngine::setLanguage(const QString &language)
{
    flush();
    if (language == m_language)
        return;
    m_language = language;
    emit languageChanged();
    if (m_script != QLatin1String("Latn")) {   // the switch key: another dictionary
        loadLanguages();
        m_contextValid = false;
        setContext(m_context);
    }
}

QString PredictionEngine::leadingLanguage() const
{
    const int i = m_engine.tracker().leading();
    return i < 0 ? QString() : QString::fromStdString(m_engine.language(i));
}

double PredictionEngine::confidence() const
{
    return m_engine.tracker().confidence();
}

void PredictionEngine::setContext(const QString &textBefore)
{
    flush();
    // Starting leans: the last text's language (×3), the layout's (×2).
    std::vector<double> prior(m_engine.languageCount(), 1.0);
    const int remembered = m_engine.languageIndex(m_remembered.toStdString());
    if (remembered >= 0)
        prior[remembered] *= 3.0;
    const int hinted = m_engine.languageIndex(m_language.toLower().toStdString());
    if (hinted >= 0)
        prior[hinted] *= 2.0;
    // At Space the handler passes the same text up to four times: read it once.
    if (m_contextValid && textBefore == m_context && prior == m_contextPrior) {
        if (m_preedit.isEmpty() && !m_nextValid)
            update();
        return;
    }
    QElapsedTimer timer;
    timer.start();
    m_context = textBefore;
    m_contextValid = true;
    m_contextPrior = prior;
    m_nextValid = false;
    const QString lead = leadingLanguage();
    const double conf = confidence();
    m_engine.startText(toU32(textBefore), prior);
    m_results.clear();
    if (m_debug)
        qInfo("parrotfish: context, %d characters, %.1f ms", static_cast<int>(textBefore.size()),
              timer.nsecsElapsed() / 1e6);
    if (leadingLanguage() != lead || std::abs(confidence() - conf) > 0.01)
        emit leadingLanguageChanged();
    if (m_preedit.isEmpty())
        update();
}

int PredictionEngine::setKeys(const QJSValue &keys)
{
    flush();
    std::vector<parrotfish::Key> out;
    const int n = keys.property(QStringLiteral("length")).toInt();
    for (int i = 0; i < n; ++i) {
        const QJSValue k = keys.property(static_cast<quint32>(i));
        const std::u32string c = toU32(k.property(QStringLiteral("ch")).toString().toLower());
        if (c.size() != 1)
            continue;
        out.push_back({c[0],
                       static_cast<float>(k.property(QStringLiteral("x")).toNumber()),
                       static_cast<float>(k.property(QStringLiteral("y")).toNumber()),
                       static_cast<float>(k.property(QStringLiteral("width")).toNumber()),
                       static_cast<float>(k.property(QStringLiteral("height")).toNumber())});
    }
    if (out.size() < 10)
        return 0;
    auto same = [](const parrotfish::Key &a, const parrotfish::Key &b) {
        return a.ch == b.ch && a.x == b.x && a.y == b.y && a.width == b.width && a.height == b.height;
    };
    if (m_layoutKeys && std::equal(out.begin(), out.end(), m_keys.begin(), m_keys.end(), same))
        return static_cast<int>(out.size());
    if (m_debug) {
        // Key positions only, to check the geometry the engine works with.
        QString keys;
        for (const parrotfish::Key &k : out)
            keys += QStringLiteral(" %1:%2,%3/%4x%5").arg(fromU32(std::u32string(1, k.ch)))
                    .arg(qRound(k.x)).arg(qRound(k.y)).arg(qRound(k.width)).arg(qRound(k.height));
        qInfo("parrotfish: %d of %d keys from the layout:%s", static_cast<int>(out.size()), n, qPrintable(keys));
    }
    m_keys = out;
    m_engine.setLayout(parrotfish::KeyModel(out));
    m_results.clear();
    m_layoutKeys = true;
    update();
    return static_cast<int>(out.size());
}

void PredictionEngine::setStrength(const QString &strength)
{
    flush();
    if (strength == m_strength)
        return;
    m_strength = strength;
    emit strengthChanged();
    applyParams();
}

void PredictionEngine::setNewTones(bool on)
{
    flush();
    if (on == m_newTones)
        return;
    m_newTones = on;
    emit newTonesChanged();
    applyParams();
}

void PredictionEngine::setOffensiveWords(bool on)
{
    flush();
    if (on == m_offensiveWords)
        return;
    m_offensiveWords = on;
    emit offensiveWordsChanged();
    applyParams();
}

void PredictionEngine::setCapitals(bool on)
{
    if (on == m_capitals)
        return;
    m_capitals = on;
    emit capitalsChanged();
    if (m_preedit.isEmpty())
        update();
}

void PredictionEngine::applyParams()
{
    parrotfish::EngineParams params = mvpParams();
    params.strength = m_strength == QLatin1String("off") ? parrotfish::Strength::Off
                    : m_strength == QLatin1String("gentle") ? parrotfish::Strength::Gentle
                    : m_strength == QLatin1String("strong") ? parrotfish::Strength::Strong
                                                            : parrotfish::Strength::Normal;
    params.newTones = m_newTones;
    params.suggestOffensive = m_offensiveWords;
    m_engine.setParams(params);
    m_results.clear();
    m_layoutKeys = false;          // the handler passes the keys again
    loadFallbackLayout();
    m_contextValid = false;
    setContext(m_context);
}

void PredictionEngine::setRememberedLanguage(const QString &language)
{
    if (language == m_remembered)
        return;
    m_remembered = language;
    emit rememberedLanguageChanged();
}

QString PredictionEngine::resolveTap(const QString &preedit, const QString &lifted,
                                     const QString &initial) const
{
    const std::u32string l = toU32(lifted), i = toU32(initial);
    if (l.size() != 1 || i.size() != 1)
        return lifted;
    const char32_t c = m_engine.resolveTap(toU32(preedit), l[0], i[0]);
    if (m_debug && c != l[0])
        qInfo("parrotfish: uncertain tap took the touch-down key");
    return c == l[0] ? lifted : initial;
}

QString PredictionEngine::swipe(const QJSValue &path, int capitals, const QString &doubles)
{
    flush();
    QElapsedTimer timer;
    timer.start();
    std::vector<parrotfish::SwipePoint> points;
    const int n = path.property(QStringLiteral("length")).toInt();
    for (int i = 0; i + 1 < n; i += 2)
        points.push_back({static_cast<float>(path.property(static_cast<quint32>(i)).toNumber()),
                          static_cast<float>(path.property(static_cast<quint32>(i + 1)).toNumber())});
    const double read = timer.nsecsElapsed() / 1e6;
    size_t nodes = 0;
    QStringList words;
    std::vector<std::u32string> found = m_engine.swipe(points, doubles.isEmpty() ? MaxSuggestions + 1 : 40, &nodes);
    if (!doubles.isEmpty())
        found = parrotfish::preferDoubles(found, toU32(doubles.toLower()), MaxSuggestions + 1);
    for (const std::u32string &word : found)
        words.append(fromU32(parrotfish::applyCase(word, capitals)));
    if (m_debug)
        qInfo("parrotfish: swipe, %d points, %.1f ms (read in %.1f), %d nodes, %d words, %d loops, lead %s %.2f",
              static_cast<int>(points.size()), timer.nsecsElapsed() / 1e6, read, static_cast<int>(nodes),
              words.size(), doubles.size(), qPrintable(leadingLanguage()), confidence());
    m_swipeWord = words.value(0);
    m_swipeOthers = words.mid(1);
    return m_swipeWord;
}

// The language `typed` was corrected in (for a word picked from the bar,
// still being typed: the leading language now).
QString PredictionEngine::fixLanguage(const QString &typed) const
{
    const QString key = learnedKey(typed);
    if (key == learnedKey(m_preedit))
        return leadingLanguage();
    return m_fixLanguages.value(key, leadingLanguage());
}

void PredictionEngine::rejectCorrection(const QString &typed)
{
    flush();
    if (m_learning == QLatin1String("off") || m_learnPaused)
        return;   // nothing learned
    const QString language = fixLanguage(typed), lower = learnedKey(typed);
    // A valid word fixed by Strong is left alone after one undo.
    int &count = m_undos[qMakePair(language, lower)];
    count = m_strongFixes.contains(lower) ? UndosToStop : count + 1;
    const int undos = count;
    m_writer->post([language, lower, undos](LearningStore &store) { store.setUndos(language, lower, undos); });
    if (m_debug)
        qInfo("parrotfish: autocorrection undone (%d of %d) in %s", undos, UndosToStop, qPrintable(language));
}

void PredictionEngine::acceptCorrection(const QString &typed)
{
    flush();
    if (m_learnPaused)
        return;
    const QString language = fixLanguage(typed), lower = learnedKey(typed);
    if (!m_undos.remove(qMakePair(language, lower)))
        return;
    m_writer->post([language, lower](LearningStore &store) { store.setUndos(language, lower, 0); });
    if (m_debug)
        qInfo("parrotfish: undos of an autocorrection forgotten in %s", qPrintable(language));
}

void PredictionEngine::logSlips(const QString &typed, const QString &meant, const QString &how)
{
    flush();
    if (!m_debug)
        return;
    const std::u32string t = toU32(typed.toLower()), m = toU32(meant.toLower());
    if (m.size() >= t.size() && m.compare(0, t.size(), t) == 0)
        return;   // a completion, not a correction
    auto isKey = [this](char32_t c) {
        return std::any_of(m_keys.begin(), m_keys.end(), [c](const parrotfish::Key &k) { return k.ch == c; });
    };
    auto letter = [](char32_t c) { return fromU32(std::u32string(1, c)); };
    // `longer` without its letter at j is `shorter`.
    auto dropped = [](const std::u32string &longer, const std::u32string &shorter) -> int {
        for (size_t j = 0; j < longer.size(); ++j)
            if (longer.substr(0, j) + longer.substr(j + 1) == shorter)
                return static_cast<int>(j);
        return -1;
    };
    // A letter next to an equal one: one of a double.
    auto doubled = [](const std::u32string &w, int j) {
        return (j > 0 && w[j - 1] == w[j]) || (j + 1 < static_cast<int>(w.size()) && w[j + 1] == w[j]);
    };
    QStringList slips;
    if (m.find(U' ') != std::u32string::npos && t.find(U' ') == std::u32string::npos) {
        // Two words typed as one: the space left out, or typed as a key.
        std::u32string joined = m;
        joined.erase(std::remove(joined.begin(), joined.end(), U' '), joined.end());
        const size_t at = m.find(U' ');
        slips << (joined == t ? QStringLiteral("space missing")
                  : t.size() == m.size() && at < t.size() ? QStringLiteral("space key %1").arg(letter(t[at]))
                  : QStringLiteral("other"));
    } else if (t.size() == m.size()) {
        std::vector<size_t> diff;
        for (size_t i = 0; i < t.size(); ++i)
            if (t[i] != m[i])
                diff.push_back(i);
        if (diff.size() == 2 && diff[1] == diff[0] + 1 && t[diff[0]] == m[diff[1]] && t[diff[1]] == m[diff[0]])
            slips << QStringLiteral("swap");
        else if (diff.size() > 2)
            slips << QStringLiteral("other");
        else
            for (size_t i : diff)
                slips << (isKey(t[i]) && isKey(m[i])
                          ? QStringLiteral("key %1 %2").arg(letter(t[i]), letter(m[i]))
                          : QStringLiteral("accent"));
    } else if (m.size() == t.size() + 1) {
        const int j = dropped(m, t);
        slips << (j < 0 ? QStringLiteral("other") : doubled(m, j) ? QStringLiteral("missing-double")
                                                                  : QStringLiteral("missing"));
    } else if (t.size() == m.size() + 1) {
        const int j = dropped(t, m);
        slips << (j < 0 ? QStringLiteral("other") : doubled(t, j) ? QStringLiteral("extra-double")
                                                                  : QStringLiteral("extra"));
    } else {
        slips << QStringLiteral("other");
    }
    // Strong's fixes of valid words: their own lines, with the margin.
    QString prefix = how, suffix;
    const auto strong = m_strongFixes.constFind(learnedKey(typed));
    if (how != QLatin1String("picked") && strong != m_strongFixes.constEnd()
            && strong->first == learnedKey(meant)) {
        prefix = QStringLiteral("strong ") + how;
        suffix = QStringLiteral(" margin=") + QString::number(strong->second, 'f', 1);
    }
    // A word changed by hand into a quite different one isn't a slip.
    if (how == QLatin1String("manual"))
        slips.removeAll(QStringLiteral("other"));
    if (slips.isEmpty())
        return;
    for (QString &s : slips)
        s = prefix + QLatin1Char(' ') + s + suffix;
    appendSlips(slips);
}

void PredictionEngine::countWord()
{
    flush();
    if (!m_debug)
        return;
    if (slipsHeader() != m_slipsHeader)
        appendSlips(QStringList());   // the words so far belong to the old settings
    if (++m_slipsWords >= SlipsWordBatch) {
        m_slipsWords = 0;
        appendSlips(QStringList() << wordsLine(SlipsWordBatch));
    }
}

QString PredictionEngine::wordsLine(int words)
{
    // words N picks A/B next C/D fixes E/F (used / of them from learning).
    const Uses u = m_uses;
    m_uses = Uses();
    return QStringLiteral("words %1 picks %2/%3 next %4/%5 fixes %6/%7")
            .arg(words).arg(u.picks).arg(u.picksLearned).arg(u.next).arg(u.nextLearned).arg(u.fixes)
            .arg(u.fixesLearned);
}

void PredictionEngine::countUse(const QString &how, const QString &word)
{
    if (!m_debug || word.isEmpty())
        return;
    const bool learning = m_learning == QLatin1String("on");
    if (how == QLatin1String("next")) {
        ++m_uses.next;
        const parrotfish::Learned::Language *l = learning ? m_learned.language(leadingLanguage().toStdString())
                                                          : nullptr;
        if (l) {
            const std::u32string prev = parrotfish::Learned::key(parrotfish::Engine::previousWord(toU32(m_context)));
            const auto it = l->next.find(prev);
            if (it != l->next.end() && it->second.count(parrotfish::Learned::key(toU32(word))))
                ++m_uses.nextLearned;
        }
        return;
    }
    const bool learned = learning && m_learned.isLearnedNew(toU32(word));
    if (how == QLatin1String("picked")) {
        ++m_uses.picks;
        if (learned)
            ++m_uses.picksLearned;
    } else if (how == QLatin1String("fixed")) {
        ++m_uses.fixes;
        if (learned)
            ++m_uses.fixesLearned;
    }
}

QString PredictionEngine::slipsHeader() const
{
    // Rows apart, in median key widths.
    std::vector<float> widths, ys;
    for (const parrotfish::Key &k : m_keys) {
        if (k.ch >= U'0' && k.ch <= U'9')
            continue;   // the letter rows only, with or without the number row
        widths.push_back(k.width);
        if (std::none_of(ys.begin(), ys.end(), [&](float y) { return std::abs(y - k.y) < k.height / 2; }))
            ys.push_back(k.y);
    }
    QString pitch = QStringLiteral("?");
    if (!widths.empty() && ys.size() >= 2) {
        std::nth_element(widths.begin(), widths.begin() + widths.size() / 2, widths.end());
        std::sort(ys.begin(), ys.end());
        float row = ys[1] - ys[0];
        for (size_t i = 2; i < ys.size(); ++i)
            row = std::min(row, ys[i] - ys[i - 1]);
        if (widths[widths.size() / 2] > 0)
            pitch = QString::number(row / widths[widths.size() / 2], 'f', 2);
    }
    return QStringLiteral("# %1 %2 %3 %4 pitch=%5 learning=%6")
            .arg(QDate::currentDate().toString(Qt::ISODate), QStringLiteral(PARROTFISH_VERSION),
                 m_slipsConfig.isEmpty() ? QStringLiteral("?") : m_slipsConfig, m_strength, pitch, m_learning);
}

void PredictionEngine::appendSlips(QStringList lines)
{
    const QString header = slipsHeader();
    if (header != m_slipsHeader) {
        lines.prepend(header);
        if (m_slipsWords > 0 && !m_slipsHeader.isEmpty())
            lines.prepend(wordsLine(m_slipsWords));
        else
            m_uses = Uses();
        m_slipsWords = 0;
        m_slipsHeader = header;
    }
    QFile f(QDir::homePath() + QStringLiteral("/.local/share/parrotfish-keyboard/slips.log"));
    if (!f.open(QIODevice::WriteOnly | QIODevice::Append | QIODevice::Text))
        return;
    for (const QString &line : lines)
        f.write((line + QLatin1Char('\n')).toUtf8());
}

void PredictionEngine::setSlipsConfig(const QString &config)
{
    if (config == m_slipsConfig)
        return;
    m_slipsConfig = config;
    emit slipsConfigChanged();
}

bool PredictionEngine::isLetter(const QString &character) const
{
    const QVector<uint> ucs4 = character.toUcs4();
    if (ucs4.isEmpty() || !QChar::isLetter(ucs4.first()))
        return false;
    // The engine's scripts only: Han, kana or hangul is no word to take back.
    const QChar::Script script = QChar::script(ucs4.first());
    return script == QChar::Script_Latin || script == QChar::Script_Greek || script == QChar::Script_Cyrillic;
}

void PredictionEngine::log(const QString &message) const
{
    if (m_debug)
        qInfo("parrotfish: %s", qPrintable(message));
}

void PredictionEngine::loadFallbackLayout()
{
    // The phone's QWERTY keys, used until the handler passes the real ones.
    QFile f(m_dataDir + QStringLiteral("/layouts/phone-qwerty.layout"));
    if (!f.open(QIODevice::ReadOnly)) {
        qWarning("parrotfish: no layout file in %s", qPrintable(m_dataDir));
        return;
    }
    m_engine.setLayout(parrotfish::KeyModel::parse(f.readAll().toStdString()));
    m_results.clear();
}

void PredictionEngine::update()
{
    QStringList items;
    QString autocorrection;
    m_nextValid = m_preedit.isEmpty();
    if (m_preedit.isEmpty()) {
        QElapsedTimer timer;
        timer.start();
        for (const parrotfish::Suggestion &s : m_engine.predict(toU32(m_context), MaxSuggestions, m_capitals))
            items.append(fromU32(s.word));
        if (m_debug)
            qInfo("parrotfish: next word, %.1f ms, %d suggestions, lead %s %.2f",
                  timer.nsecsElapsed() / 1e6, items.size(), qPrintable(leadingLanguage()), confidence());
    } else if (m_preedit == m_swipeWord) {
        items = m_swipeOthers;
    } else {
        QElapsedTimer timer;
        timer.start();
        const std::u32string typed = toU32(m_preedit);
        std::vector<parrotfish::Tap> taps = parrotfish::tapsFor(typed);
        if (static_cast<size_t>(m_preeditKeys.size()) == taps.size()) {
            for (size_t i = 0; i < taps.size(); ++i) {
                const QString &k = m_preeditKeys.at(static_cast<int>(i));
                const std::u32string other = toU32(k.left(k.size() - 1).toLower());
                if (k.size() >= 2 && other.size() == 1 && other[0] != taps[i].ch) {
                    taps[i].initial = other[0];
                    taps[i].chLifted = k.endsWith(QLatin1Char('1'));
                }
            }
        }
        // The same input as a moment ago (Backspace back to a prefix).
        const QString key = resultKey();
        const auto cached = m_results.constFind(key);
        const bool reused = cached != m_results.constEnd();
        const parrotfish::Result r = reused ? *cached : m_engine.process(taps);
        if (!reused) {
            if (m_results.size() >= 32)
                m_results.clear();
            m_results.insert(key, r);
        }
        for (const parrotfish::Suggestion &s : r.suggestions) {
            if (items.size() >= MaxSuggestions)
                break;
            items.append(fromU32(s.word));
        }
        const QString language = leadingLanguage(), lower = learnedKey(m_preedit);
        const int undos = m_learning == QLatin1String("off") ? 0 : m_undos.value(qMakePair(language, lower));
        if (r.autocorrect == 0 && undos < UndosToStop) {
            autocorrection = items.value(0);
            if (m_fixLanguages.size() > 64)
                m_fixLanguages.clear();
            m_fixLanguages.insert(lower, language);
            if (r.realWordFix) {
                if (m_strongFixes.size() > 32)
                    m_strongFixes.clear();
                m_strongFixes.insert(lower, qMakePair(learnedKey(autocorrection), r.margin));
            }
        }
        if (m_debug)
            qInfo("parrotfish: %d letters, %.1f ms%s, %d suggestions%s, lead %s %.2f",
                  m_preedit.size(), timer.nsecsElapsed() / 1e6, reused ? " (again)" : "", items.size(),
                  autocorrection.isEmpty() ? "" : ", autocorrect",
                  qPrintable(leadingLanguage()), m_engine.tracker().confidence());
    }
    if (items == m_items && autocorrection == m_autocorrection)
        return;
    if (items != m_items) {
        beginResetModel();
        m_items = items;
        endResetModel();
    }
    m_autocorrection = autocorrection;
    emit predictionsChanged();
}
