// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include "datadownload.h"

// The speech model for the settings (QML singleton VoiceModel).
class VoiceModel : public DataDownload
{
    Q_OBJECT
    // Bytes on disk, the downloaded parts included.
    Q_PROPERTY(qint64 diskUsage READ diskUsage NOTIFY filesChanged)

public:
    explicit VoiceModel(QObject *parent = nullptr);

    bool installed() const override;
    bool ready() const override;
    qint64 diskUsage() const;

signals:
    // With changed(): Qt 5.6's moc takes no NOTIFY signal from a base class.
    void filesChanged();

protected:
    QStringList downloaderArguments() const override;
    void removeFiles() override;
};
