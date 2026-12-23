// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include "languages.h"

#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QString>

// Where Chinese input's helper, data and learning are.
namespace CjkPaths {

inline QString helper()
{
    const QString test = QString::fromLocal8Bit(qgetenv("PARROTFISH_CJK_HELPER"));
    return !test.isEmpty() ? test : QStringLiteral(PARROTFISH_LIBEXEC_DIR "/parrotfish-cjk");
}

inline QString code()
{
    return QStringLiteral("zh-Hans");
}

// Its script in the languages setting (Languages::isOff) and scriptsOn.
inline QString script()
{
    return QStringLiteral("Hans");
}

inline QString name()
{
    return QStringLiteral("中文 (简体)");
}

// The pinned download (data/chinese.json).
inline QString pinsFile()
{
    return Languages::dataDir() + QStringLiteral("/chinese.json");
}

// This release's data: the pins' tag.
inline QString tag()
{
    QFile pins(pinsFile());
    if (!pins.open(QIODevice::ReadOnly))
        return QString();
    return QJsonDocument::fromJson(pins.readAll()).object().value(QStringLiteral("tag")).toString();
}

// A data folder's version file (the tag it holds), "" if none.
inline QString version(const QString &dir)
{
    QFile file(dir + QStringLiteral("/version"));
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()).trimmed() : QString();
}

// The pinyin data downloaded next to the dictionaries (parrotfish-download
// chinese): complete when its version file exists.
inline QString downloadDir()
{
    return Languages::downloadDir() + QStringLiteral("/zh-Hans");
}

// The data of the offline package (parrotfish-keyboard-languages-chinese).
inline QString packagedDir()
{
    return Languages::dataDir() + QStringLiteral("/zh-Hans");
}

inline bool downloaded()
{
    return QFileInfo::exists(downloadDir() + QStringLiteral("/version"));
}

inline bool packaged()
{
    return QFileInfo::exists(packagedDir() + QStringLiteral("/zh_CN.lm"));
}

inline bool downloadCurrent()
{
    return downloaded() && version(downloadDir()) == tag();
}

// A package's data of unknown version isn't reported as old.
inline bool packageCurrent()
{
    const QString v = version(packagedDir());
    return packaged() && (v.isEmpty() || v == tag());
}

// What the helper reads: this release's data, the download first, else any
// (the download folder when none: the helper reports the data missing).
inline QString dataDir()
{
    const QString test = QString::fromLocal8Bit(qgetenv("PARROTFISH_CJK_DATA"));
    if (!test.isEmpty())
        return test;
    if (downloadCurrent())
        return downloadDir();
    if (packageCurrent())
        return packagedDir();
    return downloaded() || !packaged() ? downloadDir() : packagedDir();
}

// What the Chinese helper learned (its files: cjk/helper/learningfiles.h).
// The settings read and clear it; the keyboard passes the folder to the helper.
inline QString learningDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
           + QStringLiteral("/parrotfish-keyboard/learning-zh-Hans");
}

} // namespace CjkPaths
