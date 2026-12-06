// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "voicemodel.h"

#include "voicepaths.h"

#include <QDir>
#include <QDirIterator>

VoiceModel::VoiceModel(QObject *parent)
    : DataDownload(parent)
{
    connect(this, &DataDownload::changed, this, &VoiceModel::filesChanged);
}

bool VoiceModel::installed() const
{
    return QFileInfo(VoicePaths::helper()).isExecutable();
}

bool VoiceModel::ready() const
{
    return VoicePaths::modelReady();
}

qint64 VoiceModel::diskUsage() const
{
    qint64 sum = 0;
    QDirIterator it(VoicePaths::modelDir(), QDir::Files);
    while (it.hasNext()) {
        it.next();
        sum += it.fileInfo().size();
    }
    return sum;
}

QStringList VoiceModel::downloaderArguments() const
{
    return {QStringLiteral("voice"), VoicePaths::modelDir()};
}

void VoiceModel::removeFiles()
{
    QDir(VoicePaths::modelDir()).removeRecursively();
}
