// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include "downloadjob.h"

#include <QObject>
#include <QString>

// The Chinese pinyin data for the settings (QML singleton ChineseData):
// whether it is downloaded, and its download (DownloadJob).
class ChineseData : public QObject
{
    Q_OBJECT
    // Chinese input is installed (aarch64 builds).
    Q_PROPERTY(bool installed READ installed CONSTANT)
    // The data is there: downloaded and checked, or from the offline package.
    Q_PROPERTY(bool ready READ ready NOTIFY changed)
    Q_PROPERTY(bool downloaded READ downloaded NOTIFY changed)
    Q_PROPERTY(bool packaged READ packaged CONSTANT)
    // The data in use isn't this release's (the pins' tag): a download replaces it.
    Q_PROPERTY(bool update READ update NOTIFY changed)
    // "" (idle), "downloading", "verifying" or "failed" (see error).
    Q_PROPERTY(QString state READ state NOTIFY changed)
    // The downloader's error line, as VoiceModel's.
    Q_PROPERTY(QString error READ error NOTIFY changed)
    Q_PROPERTY(qint64 received READ received NOTIFY changed)
    Q_PROPERTY(qint64 total READ total NOTIFY changed)
    // The download's size (its pins), 0 if unknown.
    Q_PROPERTY(qint64 downloadSize READ downloadSize CONSTANT)
    Q_PROPERTY(QString name READ name CONSTANT)
    Q_PROPERTY(QString code READ code CONSTANT)

public:
    explicit ChineseData(QObject *parent = nullptr);
    ~ChineseData() override;

    bool installed() const;
    bool ready() const;
    bool downloaded() const;
    bool packaged() const;
    bool update() const;
    QString state() const { return m_job.state(); }
    QString error() const { return m_job.error(); }
    qint64 received() const { return m_job.received(); }
    qint64 total() const { return m_job.total(); }
    qint64 downloadSize() const;
    QString name() const;
    QString code() const;

    // Chinese is typed with these keyboards (enabled_layouts) and its data is there.
    Q_INVOKABLE bool typedWith(const QVariant &layouts) const;
    // The typing languages' names (Languages.names), Chinese's added if typedWith.
    Q_INVOKABLE QString withChinese(const QString &names, const QVariant &layouts, const QString &separator) const;

    Q_INVOKABLE void download();
    // Stops the download; what was received is kept for the next one.
    Q_INVOKABLE void cancel();
    // Deletes the downloaded data and any partial download (never the package's).
    Q_INVOKABLE void remove();

signals:
    void changed();

private:
    DownloadJob m_job;
};
