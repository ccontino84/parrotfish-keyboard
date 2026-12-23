// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

#include "datadownload.h"

#include <QVariant>

// The Chinese pinyin data for the settings (QML singleton ChineseData).
class ChineseData : public DataDownload
{
    Q_OBJECT
    // Ready: downloaded and checked, or from the offline package.
    Q_PROPERTY(bool downloaded READ downloaded NOTIFY filesChanged)
    Q_PROPERTY(bool packaged READ packaged CONSTANT)
    // The data in use isn't this release's (the pins' tag): a download replaces it.
    Q_PROPERTY(bool update READ update NOTIFY filesChanged)
    // The download's size (its pins), 0 if unknown.
    Q_PROPERTY(qint64 downloadSize READ downloadSize CONSTANT)
    Q_PROPERTY(QString name READ name CONSTANT)
    Q_PROPERTY(QString code READ code CONSTANT)

public:
    explicit ChineseData(QObject *parent = nullptr);

    bool installed() const override;
    bool ready() const override;
    bool downloaded() const;
    bool packaged() const;
    bool update() const;
    qint64 downloadSize() const;
    QString name() const;
    QString code() const;

    // New data (not an update) turns Chinese on, as a new language.
    void download() override;

    // Chinese is typed: on in the languages setting (`value`) and with these
    // keyboards (enabled_layouts), and its data is there.
    Q_INVOKABLE bool typedWith(const QString &value, const QVariant &layouts) const;
    // The typing languages' names (Languages.names), Chinese's added if typedWith.
    Q_INVOKABLE QString withChinese(const QString &names, const QString &value, const QVariant &layouts,
                                    const QString &separator) const;

signals:
    // With changed(): Qt 5.6's moc takes no NOTIFY signal from a base class.
    void filesChanged();

protected:
    QStringList downloaderArguments() const override;
    // The download only, never the package's.
    void removeFiles() override;

private:
    bool m_new = false;   // the download is the first
};
