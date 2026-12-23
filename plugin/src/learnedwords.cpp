// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "dconfkeys.h"
#include "learnedwords.h"
#include "learnedkey.h"
#include "cjkpaths.h"
#include "helper/learningfiles.h"

#include "languages.h"

#include <QDir>
#include <QFile>
#include <QVariantMap>

#include <algorithm>

namespace {

enum Roles { WordRole = Qt::UserRole + 1, LanguageRole, LanguageNameRole };

// A language's name, or its code if it isn't installed any more.
QString languageName(const QString &code)
{
    const QString name = Languages::instance().names({code});
    return name.isEmpty() ? code : name;
}

bool lessByName(const QString &a, const QString &b)
{
    return QString::localeAwareCompare(a.toLower(), b.toLower()) < 0;
}

// The Chinese helper keeps its own files (no words to list): a count of the
// sentences it remembers.
bool chineseLearned()
{
    QFile count(CjkPaths::learningDir() + QLatin1Char('/') + QLatin1String(LearningFiles::Count));
    return count.open(QIODevice::ReadOnly) && count.readAll().trimmed().toInt() > 0;
}

void clearChinese()
{
    QDir dir(CjkPaths::learningDir());
    for (const char *name : LearningFiles::All)
        dir.remove(QLatin1String(name));
}

} // namespace

LearnedWords::LearnedWords(QObject *parent)
    : QAbstractListModel(parent)
    , m_store(new LearningStore(LearningStore::defaultPath()))
{
    reload();
}

int LearnedWords::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_rows.size();
}

QVariant LearnedWords::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_rows.size())
        return QVariant();
    const Row &r = m_rows.at(index.row());
    switch (role) {
    case WordRole: return r.word;
    case LanguageRole: return r.language;
    case LanguageNameRole: return r.languageName;
    default: return QVariant();
    }
}

QHash<int, QByteArray> LearnedWords::roleNames() const
{
    return {{WordRole, "word"}, {LanguageRole, "language"}, {LanguageNameRole, "languageName"}};
}

void LearnedWords::reload()
{
    beginResetModel();
    m_rows.clear();
    for (const LearningStore::ListedWord &w : m_store->listedWords(LearningStore::UndosToStop))
        m_rows.append({w.word, w.language, languageName(w.language)});
    std::sort(m_rows.begin(), m_rows.end(), [](const Row &a, const Row &b) {
        if (a.languageName != b.languageName)
            return lessByName(a.languageName, b.languageName);
        return lessByName(a.word, b.word);
    });
    endResetModel();
    emit countChanged();
}

void LearnedWords::forget(const QString &word, const QString &language)
{
    m_store->forgetWord(word, language);
    writeDconfString(LearningChangedKey, LearningStore::forgetChange(word, language));
    for (int row = m_rows.size() - 1; row >= 0; --row) {
        const Row &r = m_rows.at(row);
        if (learnedKey(r.word) != learnedKey(word) || (!language.isEmpty() && r.language != language))
            continue;
        beginRemoveRows(QModelIndex(), row, row);
        m_rows.removeAt(row);
        endRemoveRows();
    }
    emit countChanged();
}

QVariantList LearnedWords::languages() const
{
    QList<QPair<QString, QString>> found;   // (name, code)
    for (const QString &code : m_store->languagesWithData())
        found.append(qMakePair(languageName(code), code));
    if (chineseLearned())
        found.append(qMakePair(QStringLiteral("中文"), CjkPaths::code()));
    std::sort(found.begin(), found.end(), [](const QPair<QString, QString> &a, const QPair<QString, QString> &b) {
        return lessByName(a.first, b.first);
    });
    QVariantList out;
    for (const auto &l : found)
        out.append(QVariantMap{{QStringLiteral("code"), l.second}, {QStringLiteral("name"), l.first}});
    return out;
}

void LearnedWords::clearLanguage(const QString &language)
{
    if (language == CjkPaths::code()) {
        clearChinese();
    } else {
        m_store->clearLanguage(language);
        reload();
    }
    writeDconfString(LearningChangedKey, LearningStore::clearChange(language));
}

void LearnedWords::clearAll()
{
    m_store->clearAll();
    clearChinese();
    writeDconfString(LearningChangedKey, LearningStore::clearChange(QString()));
    beginResetModel();
    m_rows.clear();
    endResetModel();
    emit countChanged();
}
