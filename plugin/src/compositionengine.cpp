// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "compositionengine.h"
#include "cjkpaths.h"

#include "helperprocess.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStandardPaths>

#include <fontconfig/fontconfig.h>

namespace {

const int PageSize = 20;
const int TextRole = Qt::UserRole + 1;
const int WholeRole = Qt::UserRole + 2;

// The helper's WHOLE field: a 1 or 0 for each candidate.
QVector<bool> wholeFlags(const QString &field)
{
    QVector<bool> out;
    for (const QChar c : field)
        out.append(c == QLatin1Char('1'));
    return out;
}

// Apart from the data, which a download replaces.
QString learningDir()
{
    const QString dir = CjkPaths::learningDir();
    QDir().mkpath(dir);
    return dir;
}

QString glyphFile()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation)
           + QStringLiteral("/parrotfish-keyboard/cjk-glyphs");
}

// The CJK characters some installed font can draw, as hex ranges ("4e00
// 9fa5" a line): the helper leaves out candidates with others, which would
// show as boxes.
void writeGlyphFile()
{
    QFile::remove(glyphFile());
    if (qgetenv("PARROTFISH_CJK_GLYPHS") == "all" || !FcInit())
        return;
    FcPattern *pattern = FcPatternCreate();
    FcObjectSet *objects = FcObjectSetBuild(FC_CHARSET, nullptr);
    FcFontSet *fonts = FcFontList(nullptr, pattern, objects);
    FcCharSet *all = FcCharSetCreate();
    for (int i = 0; fonts && i < fonts->nfont; ++i) {
        FcCharSet *charset = nullptr;
        if (FcPatternGetCharSet(fonts->fonts[i], FC_CHARSET, 0, &charset) == FcResultMatch)
            FcCharSetMerge(all, charset, nullptr);
    }
    QByteArray ranges;
    const FcChar32 first = 0x2E80, last = 0x3FFFF;
    FcChar32 start = 0;
    bool inRange = false;
    for (FcChar32 c = first; c <= last + 1; ++c) {
        const bool has = c <= last && FcCharSetHasChar(all, c);
        if (has && !inRange) {
            start = c;
            inRange = true;
        } else if (!has && inRange) {
            ranges += QByteArray::number(start, 16) + ' ' + QByteArray::number(c - 1, 16) + '\n';
            inRange = false;
        }
    }
    FcCharSetDestroy(all);
    if (fonts)
        FcFontSetDestroy(fonts);
    FcObjectSetDestroy(objects);
    FcPatternDestroy(pattern);
    QDir().mkpath(QFileInfo(glyphFile()).path());
    QFile file(glyphFile());
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate))
        file.write(ranges);
}

int idleSeconds()
{
    const int test = qEnvironmentVariableIntValue("PARROTFISH_CJK_IDLE");
    return test > 0 ? test : 300;
}
// Long enough for the helper's slowest keys (60 ms on the phone).
const int CallTimeout = 1500;

// Which data, and which download of it (each writes its version file last).
QString dataKey(const QString &dir)
{
    const QFileInfo version(dir + QStringLiteral("/version"));
    return dir + QLatin1Char('|')
           + (version.exists() ? QString::number(version.lastModified().toMSecsSinceEpoch()) : QString());
}

QStringList helperArguments(const QString &dataDir)
{
    return {dataDir, learningDir(), QString::number(idleSeconds()), glyphFile()};
}

} // namespace

CompositionEngine::CompositionEngine(QObject *parent)
    : QAbstractListModel(parent),
      m_dataKey(dataKey(CjkPaths::dataDir())),
      m_helper(new HelperProcess(CjkPaths::helper(), helperArguments(CjkPaths::dataDir()), QStringLiteral("cjk.log"), this))
{
    m_debug = QFile::exists(QDir::homePath() + QStringLiteral("/.local/share/parrotfish-keyboard/debug"));
    connect(m_helper, &HelperProcess::started, this, [this] {
        log(QStringLiteral("helper started"));
        sendState();
    });
    connect(m_helper, &HelperProcess::reply, this, &CompositionEngine::reply);
    connect(m_helper, &HelperProcess::failed, this, [this](const QString &reason) {
        setProblem(reason == QStringLiteral("cannot run") ? QStringLiteral("nodata") : QStringLiteral("failed"));
        if (composing())
            commitRaw(QString());
    });
}

CompositionEngine::~CompositionEngine() = default;

void CompositionEngine::log(const QString &message) const
{
    if (m_debug)
        qInfo("parrotfish: cjk %s", qPrintable(message));
}

int CompositionEngine::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_items.size();
}

QVariant CompositionEngine::data(const QModelIndex &index, int role) const
{
    if (index.row() < 0 || index.row() >= m_items.size())
        return QVariant();
    if (role == WholeRole)
        return m_whole.value(index.row(), false);
    if (role != TextRole)
        return QVariant();
    return m_items.at(index.row());
}

QHash<int, QByteArray> CompositionEngine::roleNames() const
{
    return {{TextRole, "text"}, {WholeRole, "whole"}};
}

void CompositionEngine::setLearning(bool learning)
{
    if (learning == m_learning)
        return;
    m_learning = learning;
    // Not running: sendState() passes it on at the start.
    if (m_helper->isReady())
        send({QStringLiteral("config"), QStringLiteral("learning=%1").arg(m_learning ? 1 : 0)});
    emit learningChanged();
}

void CompositionEngine::writeGlyphsOnce()
{
    // Before the helper first starts: the fonts don't change while the
    // keyboard runs, as far as it matters here.
    if (!m_glyphsWritten) {
        writeGlyphFile();
        m_glyphsWritten = true;
    }
}

quint32 CompositionEngine::send(const QStringList &fields)
{
    writeGlyphsOnce();
    return m_helper->request(fields);
}

// Waits for the replies, so that the preedit and commits reach the app
// within the key press (Android apps reset the input method on a preedit
// that comes later). False if the helper isn't ready.
bool CompositionEngine::call(const QStringList &fields, const QString &after)
{
    writeGlyphsOnce();
    bool ok = false;
    const QList<QStringList> replies = m_helper->call(fields, CallTimeout, &ok);
    for (const QStringList &r : replies)
        handle(r, after);
    return ok;
}

// The helper (re)started: our state again. A partial selection is lost.
void CompositionEngine::sendState()
{
    setProblem(QString());
    m_selections = 0;
    send({QStringLiteral("config"), QStringLiteral("page=%1").arg(PageSize),
          QStringLiteral("learning=%1").arg(m_learning ? 1 : 0)});
    send({QStringLiteral("reset")});
    if (!m_letters.isEmpty())
        send({QStringLiteral("key"), m_letters});
}

void CompositionEngine::prepare()
{
    if (!m_helper->isReady())
        send({QStringLiteral("reset")});
}

void CompositionEngine::typeText(const QString &letters)
{
    // After an idle exit (only with nothing pending): the helper again within
    // this key press; a state it sent later would reset Android apps.
    if (!m_helper->isReady())
        m_helper->waitReady(CallTimeout);
    log(QStringLiteral("key, ready %1").arg(m_helper->isReady()));
    if (m_predicting)
        setItems(QStringList(), false);
    m_letters += letters;
    if (!call({QStringLiteral("key"), letters})) {
        // Not ready yet: the letters as they are until it is.
        m_preedit = m_letters;
        m_cursor = m_letters.size();
        emit stateChanged();
    }
}

void CompositionEngine::backspace()
{
    if (!composing())
        return;
    if (m_selections > 0)
        --m_selections;
    else
        m_letters.chop(1);
    if (!call({QStringLiteral("backspace")}) || m_letters.isEmpty()) {
        m_preedit = m_selections == 0 ? m_letters : m_preedit;
        m_cursor = m_preedit.size();
        if (m_letters.isEmpty())
            setItems(QStringList(), false);
        emit stateChanged();
    }
}

void CompositionEngine::select(int index)
{
    if (index < 0 || index >= m_items.size())
        return;
    if (m_predicting) {
        const QString text = m_items.at(index);
        setItems(QStringList(), false);
        emit commit(text);
        return;
    }
    if (call({QStringLiteral("select"), QString::number(index)}) && composing())
        ++m_selections;
}

void CompositionEngine::selectFirst(const QString &after)
{
    if (!composing() || !call({QStringLiteral("first")}, after))
        commitRaw(after);
}

void CompositionEngine::commitRaw(const QString &after)
{
    if (composing() && call({QStringLiteral("raw")}, after))
        return;
    const QString text = m_letters + after;
    m_letters.clear();
    m_selections = 0;
    m_preedit.clear();
    m_cursor = 0;
    setItems(QStringList(), false);
    send({QStringLiteral("reset")});
    if (!text.isEmpty())
        emit commit(text);
}

void CompositionEngine::fetchMore()
{
    if (!m_predicting && m_items.size() < m_count)
        send({QStringLiteral("page"), QString::number(m_pages + 1)});
}

void CompositionEngine::reset()
{
    log(QStringLiteral("reset, letters %1").arg(m_letters.size()));
    m_helper->newSession();
    m_letters.clear();
    m_selections = 0;
    m_preedit.clear();
    m_cursor = 0;
    m_count = 0;
    setItems(QStringList(), false);
    send({QStringLiteral("reset")});
}

void CompositionEngine::dataChanged()
{
    const QString dir = CjkPaths::dataDir();
    const QString key = dataKey(dir);
    if (key == m_dataKey && !m_helper->hasFailed())
        return;   // other languages' dictionaries
    m_dataKey = key;
    m_helper->setArguments(helperArguments(dir));
    m_helper->stop();   // pending letters are replayed when it starts again
    m_helper->retry();
    setProblem(QString());
}

void CompositionEngine::sendIfRunning(const QString &command)
{
    if (m_helper->isReady())
        send({command});
    clearPredictions();
}

void CompositionEngine::forgetContext()
{
    sendIfRunning(QStringLiteral("forget-context"));
}

void CompositionEngine::reloadLearning()
{
    sendIfRunning(QStringLiteral("reload-learning"));
}

void CompositionEngine::clearPredictions()
{
    if (m_predicting)
        setItems(QStringList(), false);
}

void CompositionEngine::reply(quint32 seq, const QStringList &fields)
{
    Q_UNUSED(seq)
    handle(fields, QString());
}

void CompositionEngine::handle(const QStringList &fields, const QString &after)
{
    const QString &type = fields.value(0);
    log(QStringLiteral("reply %1, %2 fields, letters %3").arg(type).arg(fields.size()).arg(m_letters.size()));
    if (type == QStringLiteral("commit")) {
        const QString text = fields.value(1) + after;
        m_letters.clear();
        m_selections = 0;
        emit commit(text);
        send({QStringLiteral("predict")});
    } else if (type == QStringLiteral("state")) {
        m_preedit = fields.value(1);
        m_cursor = fields.value(2).toInt();
        m_count = fields.value(3).toInt();
        if (composing() || m_preedit.isEmpty())
            setItems(fields.mid(5), false, fields.value(4));
        emit stateChanged();
    } else if (type == QStringLiteral("candidates")) {
        if (fields.value(1).toInt() == m_pages + 1 && !m_predicting) {
            const QStringList more = fields.mid(4);
            beginInsertRows(QModelIndex(), m_items.size(), m_items.size() + more.size() - 1);
            m_whole.resize(m_items.size());
            m_whole += wholeFlags(fields.value(3));
            m_items += more;
            ++m_pages;
            endInsertRows();
        }
    } else if (type == QStringLiteral("predictions")) {
        if (!composing())
            setItems(fields.mid(1), true);
    } else if (type == QStringLiteral("error")) {
        qWarning("parrotfish: Chinese helper: %s", qPrintable(fields.value(1)));
    }
}

void CompositionEngine::setProblem(const QString &problem)
{
    if (problem == m_problem)
        return;
    m_problem = problem;
    emit problemChanged();
}

void CompositionEngine::setItems(const QStringList &items, bool predicting, const QString &whole)
{
    beginResetModel();
    m_items = items;
    m_whole = wholeFlags(whole);
    m_predicting = predicting;
    m_pages = 0;
    endResetModel();
    emit stateChanged();
}
