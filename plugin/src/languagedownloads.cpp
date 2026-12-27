// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "dconfkeys.h"

#include "languagedownloads.h"

#include "languages.h"

#include <QFile>

LanguageDownloads::LanguageDownloads(QObject *parent)
    : QObject(parent)
{
    connect(&m_job, &DownloadJob::changed, this, &LanguageDownloads::changed);
    connect(&m_job, &DownloadJob::finished, this, &LanguageDownloads::done);
}

QVariantMap LanguageDownloads::jobs() const
{
    QVariantMap out;
    for (auto it = m_failed.constBegin(); it != m_failed.constEnd(); ++it)
        out.insert(it.key(), QVariantMap{{QStringLiteral("state"), QStringLiteral("failed")},
                                         {QStringLiteral("error"), it.value()}});
    for (const QString &code : m_queue)
        out.insert(code, QVariantMap{{QStringLiteral("state"), QStringLiteral("queued")}});
    if (!m_current.isEmpty())
        out.insert(m_current, QVariantMap{{QStringLiteral("state"), m_job.state()},
                                          {QStringLiteral("error"), m_job.error()},
                                          {QStringLiteral("received"), m_job.received()},
                                          {QStringLiteral("total"), m_job.total()}});
    return out;
}

void LanguageDownloads::download(const QString &code)
{
    if (code == m_current || m_queue.contains(code))
        return;
    m_failed.remove(code);
    m_queue << code;
    if (m_current.isEmpty())
        next();
    else
        emit changed();
}

void LanguageDownloads::updateAll()
{
    for (const QVariant &v : Languages::instance().all()) {
        const QVariantMap l = v.toMap();
        if (l.value(QStringLiteral("update")).toBool())
            download(l.value(QStringLiteral("code")).toString());
    }
}

void LanguageDownloads::cancel(const QString &code)
{
    m_failed.remove(code);
    m_queue.removeAll(code);
    if (code == m_current) {
        m_job.cancel();
        m_current.clear();
        next();
    }
    emit changed();
}

void LanguageDownloads::remove(const QString &code)
{
    cancel(code);
    const QString base = Languages::downloadDir() + QLatin1Char('/') + code + QStringLiteral(".pfd");
    QFile::remove(base + QStringLiteral(".sha256"));   // first: not counted from now on
    for (const char *suffix : {"", ".part", ".gz", ".gz.part"})
        QFile::remove(base + QLatin1String(suffix));
    changedFiles(code, true);
}

void LanguageDownloads::next()
{
    if (m_queue.isEmpty()) {
        emit changed();
        return;
    }
    m_current = m_queue.takeFirst();
    m_job.start({QStringLiteral("language"), m_current});
}

void LanguageDownloads::done(bool ok)
{
    const QString code = m_current;
    m_current.clear();
    if (ok)
        changedFiles(code, Languages::instance().isInstalled(code));
    else
        m_failed.insert(code, m_job.error());
    next();
}

void LanguageDownloads::changedFiles(const QString &code, bool wasInstalled)
{
    Languages &languages = Languages::instance();
    languages.refresh();
    const bool installed = languages.isInstalled(code);
    const QString value = readDconfString(LanguagesKey);
    if (installed && !wasInstalled)
        writeDconfString(LanguagesKey, languages.switched(value, code, true));   // a new language: on
    else if (!installed && wasInstalled)
        writeDconfString(LanguagesKey, languages.without(value, code));
    tellKeyboardDictionariesChanged();
    emit changed();
}
