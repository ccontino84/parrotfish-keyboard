// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "datadownload.h"

DataDownload::DataDownload(QObject *parent)
    : QObject(parent)
{
    connect(&m_job, &DownloadJob::changed, this, &DataDownload::changed);
}

void DataDownload::download()
{
    if (installed())
        m_job.start(downloaderArguments());
}

void DataDownload::cancel()
{
    m_job.cancel();
}

void DataDownload::remove()
{
    m_job.cancel();
    removeFiles();
    emit changed();
}
