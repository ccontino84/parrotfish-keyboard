// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include "downloadjob.h"

#include <QObject>
#include <QString>
#include <QStringList>

// Data the settings download with parrotfish-download (the speech model,
// the pinyin data): whether it is there, and its download (DownloadJob).
// A subclass says where it goes and when it is complete.
class DataDownload : public QObject
{
    Q_OBJECT
    // Its user is installed (aarch64 builds).
    Q_PROPERTY(bool installed READ installed CONSTANT)
    // The data is there and checked.
    Q_PROPERTY(bool ready READ ready NOTIFY changed)
    // "" (idle), "downloading", "verifying" or "failed" (see error).
    Q_PROPERTY(QString state READ state NOTIFY changed)
    // The downloader's error line: "space <bytes>", "network <text>",
    // "checksum <file>", "write <path>" or "stopped".
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(qint64 received READ received NOTIFY changed)
    Q_PROPERTY(qint64 total READ total NOTIFY changed)

public:
    virtual bool installed() const = 0;
    virtual bool ready() const = 0;
    QString state() const { return m_job.state(); }
    QString error() const { return m_job.error(); }
    qint64 received() const { return m_job.received(); }
    qint64 total() const { return m_job.total(); }

    Q_INVOKABLE virtual void download();
    // Stops the download; what was received is kept for the next one.
    Q_INVOKABLE void cancel();
    // Deletes the downloaded data and any partial download.
    Q_INVOKABLE void remove();

signals:
    void changed();

protected:
    explicit DataDownload(QObject *parent = nullptr);

    // parrotfish-download's arguments: the mode and the folder.
    virtual QStringList downloaderArguments() const = 0;
    virtual void removeFiles() = 0;

    DownloadJob m_job;
};
