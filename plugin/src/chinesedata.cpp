// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "dconfkeys.h"

#include "chinesedata.h"

#include "cjkpaths.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

ChineseData::ChineseData(QObject *parent)
    : DataDownload(parent)
{
    connect(this, &DataDownload::changed, this, &ChineseData::filesChanged);
    connect(&m_job, &DownloadJob::finished, this, [this](bool ok) {
        if (!ok)
            return;
        if (m_new)
            writeDconfString(LanguagesKey, Languages::instance().scriptSwitched(readDconfString(LanguagesKey),
                                                                                CjkPaths::script(), true));
        tellKeyboardDictionariesChanged();
    });
}

void ChineseData::download()
{
    m_new = !ready();
    DataDownload::download();
}

bool ChineseData::installed() const
{
    return QFileInfo(CjkPaths::helper()).isExecutable() && QFileInfo::exists(CjkPaths::pinsFile());
}

bool ChineseData::ready() const
{
    return downloaded() || packaged();
}

bool ChineseData::downloaded() const
{
    return CjkPaths::downloaded();
}

bool ChineseData::packaged() const
{
    return CjkPaths::packaged();
}

bool ChineseData::update() const
{
    return ready() && !CjkPaths::downloadCurrent() && !CjkPaths::packageCurrent() && downloadSize() > 0;
}

qint64 ChineseData::downloadSize() const
{
    QFile pins(CjkPaths::pinsFile());
    if (!pins.open(QIODevice::ReadOnly))
        return 0;
    qint64 sum = 0;
    for (const QJsonValue &f : QJsonDocument::fromJson(pins.readAll()).object().value(QStringLiteral("files")).toArray())
        sum += static_cast<qint64>(f.toObject().value(QStringLiteral("gzSize")).toDouble());
    return sum;
}

QString ChineseData::name() const
{
    return CjkPaths::name();
}

QString ChineseData::code() const
{
    return CjkPaths::code();
}

bool ChineseData::typedWith(const QString &value, const QVariant &layouts) const
{
    const Languages &languages = Languages::instance();
    return ready() && !languages.isOff(value, CjkPaths::script())
           && languages.scriptsOn(layouts).contains(CjkPaths::script());
}

QString ChineseData::withChinese(const QString &names, const QString &value, const QVariant &layouts,
                                 const QString &separator) const
{
    if (!typedWith(value, layouts))
        return names;
    return names.isEmpty() ? name() : names + separator + name();
}

QStringList ChineseData::downloaderArguments() const
{
    return {QStringLiteral("chinese"), CjkPaths::downloadDir()};
}

void ChineseData::removeFiles()
{
    QFile::remove(CjkPaths::downloadDir() + QStringLiteral("/version"));   // first: incomplete from now on
    QDir(CjkPaths::downloadDir()).removeRecursively();
    tellKeyboardDictionariesChanged();
}
