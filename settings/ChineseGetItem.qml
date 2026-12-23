// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The pinyin data to download or update (ChineseData).
import QtQuick 2.0
import Parrotfish.Keyboard 1.0

DownloadRow {
    code: ChineseData.code
    name: ChineseData.name
    note: languagesPage.chineseNote
    size: ChineseData.downloadSize
    job: ChineseData.state === "" ? null
         : {"state": ChineseData.state, "error": ChineseData.error, "received": ChineseData.received,
            "total": ChineseData.total > 0 ? ChineseData.total : ChineseData.downloadSize}
    // A failed first download keeps its checked files for the next try.
    leftovers: ChineseData.state === "failed" && !ChineseData.ready
    onDownload: ChineseData.download()
    onCancel: ChineseData.cancel()
    onRemoved: ChineseData.remove()
}
