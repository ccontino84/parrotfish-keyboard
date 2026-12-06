// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "dconfwrite.h"

#include "chinesedata.h"

#include "cjkpaths.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>

ChineseData::ChineseData(QObject *parent)
    : QObject(parent)
{
    connect(&m_job, &DownloadJob::changed, this, &ChineseData::changed);
    connect(&m_job, &DownloadJob::finished, this, [this](bool ok) {
        if (ok)
            tellKeyboardDictionariesChanged();
    });
}

ChineseData::~ChineseData() = default;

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

bool ChineseData::typedWith(const QVariant &layouts) const
{
    return ready() && Languages::instance().scriptsOn(layouts).contains(QStringLiteral("Hans"));
}

QString ChineseData::withChinese(const QString &names, const QVariant &layouts, const QString &separator) const
{
    if (!typedWith(layouts))
        return names;
    return names.isEmpty() ? name() : names + separator + name();
}

void ChineseData::download()
{
    if (installed())
        m_job.start({QStringLiteral("chinese"), CjkPaths::downloadDir()});
}

void ChineseData::cancel()
{
    m_job.cancel();
}

void ChineseData::remove()
{
    m_job.cancel();
    QFile::remove(CjkPaths::downloadDir() + QStringLiteral("/version"));   // first: incomplete from now on
    QDir(CjkPaths::downloadDir()).removeRecursively();
    tellKeyboardDictionariesChanged();
    emit changed();
}
