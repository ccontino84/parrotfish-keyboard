// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// A dictionary to download or update (LanguageDownloads).
import QtQuick 2.0
import Parrotfish.Keyboard 1.0

DownloadRow {
    // An entry of Languages.all.
    property var language

    code: language.code
    name: language.name
    experimental: language.experimental
    size: language.size
    job: LanguageDownloads.jobs[language.code]
    onDownload: LanguageDownloads.download(code)
    onCancel: LanguageDownloads.cancel(code)
}
