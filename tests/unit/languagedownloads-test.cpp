// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// LanguageDownloads: what the settings see of a download that fails, with a
// script in the downloader's place.

#include "languagedownloads.h"

#include <QCoreApplication>
#include <QEventLoop>
#include <QFile>
#include <QTemporaryDir>
#include <QTimer>
#include <cstdio>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QTemporaryDir tmp;
    QFile script(tmp.path() + QStringLiteral("/downloader"));
    if (!script.open(QIODevice::WriteOnly))
        return 1;
    // Still running for a while after its error line.
    script.write("#!/bin/sh\necho 'progress 1 2'\necho verifying\nsleep 0.1\necho 'progress 1 2'\nsleep 0.1\n"
                 "echo 'error checksum xx.pfd.gz'\nsleep 0.3\nexit 1\n");
    script.close();
    script.setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    qputenv("PARROTFISH_DOWNLOADER", script.fileName().toLocal8Bit());

    int failed = 0, withoutError = 0;
    bool verified = false, again = false;
    LanguageDownloads downloads;
    QEventLoop loop;
    QObject::connect(&downloads, &LanguageDownloads::changed, &loop, [&] {
        const QVariantMap job = downloads.jobs().value(QStringLiteral("xx")).toMap();
        const QString state = job.value(QStringLiteral("state")).toString();
        verified = verified || state == QStringLiteral("verifying");
        again = again || (verified && state == QStringLiteral("downloading"));
        if (state != QStringLiteral("failed"))
            return;
        ++failed;
        if (job.value(QStringLiteral("error")).toString() != QStringLiteral("checksum xx.pfd.gz"))
            ++withoutError;
    });
    QTimer::singleShot(1000, &loop, &QEventLoop::quit);
    downloads.download(QStringLiteral("xx"));
    loop.exec();

    const bool withError = failed >= 2 && withoutError == 0;   // seen while it ends, and after
    if (!withError)
        std::printf("FAIL failed state seen %d times, %d without its error\n", failed, withoutError);
    if (!again)
        std::printf("FAIL still verifying while it downloads again\n");
    if (withError && again)
        std::printf("all passed\n");
    return withError && again ? 0 : 1;
}
