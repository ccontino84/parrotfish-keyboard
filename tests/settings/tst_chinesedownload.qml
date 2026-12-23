// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
import QtQuick 2.15
import QtTest 1.2
import Parrotfish.Keyboard 1.0

// Downloads the pinyin data with run.sh's stand-in downloader; run.sh then
// checks the languages value in the real dconf.
TestCase {
    name: "ChineseDownload"

    function test_download() {
        ChineseData.download()
        tryCompare(ChineseData, "state", "")
        verify(ChineseData.ready)
    }
}
