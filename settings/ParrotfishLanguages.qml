// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The typing languages: the ones on the phone (from a language package or
// downloaded) switched on or off (InstalledRow.qml), their updates, and
// the ones to download (LanguageDownloads, LanguageGetItem.qml); the
// pinyin data with them (ChineseData, ChineseGetItem.qml).
import QtQuick 2.0
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0

Page {
    id: page

    TypingLanguages { id: typing }
    readonly property alias typed: typing.codes
    readonly property var scripts: ["Latn", "Cyrl", "Grek"]
    readonly property var layoutNames: ({ "Latn": "Auto (QWERTY)", "Cyrl": "Auto (Кириллица)", "Grek": "Auto (Ελληνικά)",
                                              "Hans": "Auto (拼音)" })
    readonly property string chineseNote: qsTr("For the 拼音 keyboard")
    // An alphabet with rows for more than one language: its layout's
    // arrangement and those languages (as arrangements.js keySets: tst_settings).
    readonly property var keySets: ({ "Cyrl": { "layout": "jcuken", "codes": ["ru", "uk", "bg"] } })
    function languageName(code) {
        return Languages.names([code]) || code
    }
    function count(script) {
        var n = 0
        for (var i = 0; i < typed.length; ++i)
            n += Languages.script(typed[i]) === script ? 1 : 0
        return n
    }
    function scriptName(script) {
        return script === "Cyrl" ? qsTr("Cyrillic") : script === "Grek" ? qsTr("Greek") : qsTr("Latin")
    }
    function countIn(script, key) {
        var n = 0
        for (var i = 0; i < Languages.all.length; ++i)
            n += Languages.all[i].script === script && Languages.all[i][key] ? 1 : 0
        return n
    }
    function downloadable(l) {
        return !l.installed && l.size > 0
    }
    // One row per language in each section, shown or hidden: rows rebuilt
    // under an open menu or a remorse break the page.
    readonly property int languageCount: Languages.all.length
    readonly property int downloadableCount: {
        var n = 0
        for (var i = 0; i < Languages.all.length; ++i)
            n += downloadable(Languages.all[i]) ? 1 : 0
        return n
    }
    readonly property bool anyPackaged: _count("packaged", true) > 0
    // The pinyin data (Chinese input installed), not part of Languages.
    readonly property bool chineseToGet: ChineseData.installed && !ChineseData.ready
    readonly property bool pinyinOn: typing.scriptsOn.indexOf("Hans") >= 0 || !typing.layoutsKnown
    readonly property int updateCount: _count("update", true) + (ChineseData.update ? 1 : 0)
    readonly property real updateBytes: {
        var n = ChineseData.update ? ChineseData.downloadSize : 0
        for (var i = 0; i < Languages.all.length; ++i)
            n += Languages.all[i].update ? Languages.all[i].size : 0
        return n
    }
    // Indexes into Languages.all: the system language first.
    readonly property var order: {
        var first = [], rest = []
        for (var i = 0; i < Languages.all.length; ++i)
            (Languages.all[i].code === Languages.systemLanguage ? first : rest).push(i)
        return first.concat(rest)
    }
    readonly property bool mobileData: mobileDataLoader.item ? mobileDataLoader.item.mobileData : false
    // Tapped once on mobile data: the next tap downloads it.
    property string armed: ""

    function _count(key, value) {
        var n = 0
        for (var i = 0; i < Languages.all.length; ++i)
            n += Languages.all[i][key] === value ? 1 : 0
        return n
    }

    function megabytes(bytes) {
        return Math.max(1, Math.round(bytes / 1000000))
    }

    // On mobile data the first tap only asks: true when the download may start.
    function confirmDownload(code) {
        if (mobileData && armed !== code) {
            armed = code
            return false
        }
        armed = ""
        return true
    }

    // Deletes a download after a remorse on the page: the row may go with it.
    function confirmRemoval(name, packaged, remove) {
        Remorse.popupAction(page, packaged ? qsTr("Back to the package's copy") : qsTr("Deleted %1").arg(name), remove)
    }

    Loader {
        id: mobileDataLoader
        source: "ParrotfishMobileData.qml"
    }

    Component.onCompleted: Languages.refresh()

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        PullDownMenu {
            visible: page.updateCount > 0
            MenuItem {
                // On mobile data the item says so: choosing it is the confirmation.
                text: page.mobileData ? qsTr("Update all on mobile data (%1 MB)").arg(page.megabytes(page.updateBytes))
                                      : qsTr("Update all (%1 MB)").arg(page.megabytes(page.updateBytes))
                onClicked: {
                    LanguageDownloads.updateAll()
                    if (ChineseData.update)
                        ChineseData.download()
                }
            }
        }

        Column {
            id: column

            width: parent.width

            PageHeader {
                title: qsTr("Typing languages")
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeSmall
                text: qsTr("Latin keyboards follow the language you type in.")
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: page.count("Latn") > Languages.comfortable
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeSmall
                text: qsTr("More than %1 can make typing slower.").arg(Languages.comfortable)
            }

            SectionHeader {
                visible: page.updateCount > 0
                text: qsTr("Updates")
            }

            Repeater {
                model: page.languageCount

                LanguageGetItem {
                    languagesPage: page
                    language: Languages.all[index]
                    visible: language.update
                }
            }

            ChineseGetItem {
                languagesPage: page
                visible: ChineseData.update
            }

            // An alphabet's languages on the phone, switched on or off.
            Repeater {
                model: page.scripts

                Column {
                    id: scriptSection

                    readonly property string script: modelData
                    readonly property bool layoutOn: typing.scriptsOn.indexOf(script) >= 0
                    readonly property int installed: page.countIn(script, "installed")

                    width: parent.width
                    visible: installed > 0 || (typing.layoutsKnown && layoutOn)

                    SectionHeader {
                        text: page.scriptName(scriptSection.script)
                    }

                    // Its rows: automatic (one language on: its own; else the
                    // switch key's) or one language's, without the key.
                    Loader {
                        width: parent.width
                        active: page.keySets[scriptSection.script] !== undefined
                        sourceComponent: SettingCombo {
                            readonly property var keySet: page.keySets[scriptSection.script]
                            key: "fixed-keys-" + keySet.layout
                            label: qsTr("Keys")
                            values: [""].concat(keySet.codes)
                            texts: {
                                var out = [qsTr("Automatic")]
                                for (var i = 0; i < keySet.codes.length; ++i)
                                    out.push(page.languageName(keySet.codes[i]))
                                return out
                            }
                            // Automatic: one language on, its keys; else a key switches.
                            descriptions: {
                                var on = []
                                for (var i = 0; i < page.typed.length; ++i)
                                    if (Languages.script(page.typed[i]) === scriptSection.script)
                                        on.push(page.typed[i])
                                //: %1: a language's name in that language, e.g. Български
                                var line = on.length === 1 ? qsTr("%1 keys").arg(page.languageName(on[0]))
                                                           : qsTr("A key on the keyboard switches between them")
                                var out = [line]
                                for (var j = 0; j < keySet.codes.length; ++j)
                                    out.push("")
                                return out
                            }
                        }
                    }

                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        visible: text !== ""
                        wrapMode: Text.Wrap
                        color: Theme.secondaryHighlightColor
                        font.pixelSize: Theme.fontSizeSmall
                        text: scriptSection.installed === 0 ? qsTr("No languages yet: download one below.")
                              : !scriptSection.layoutOn ? qsTr("Turn on %1 in Keyboards to type these.").arg(page.layoutNames[scriptSection.script])
                              : page.count(scriptSection.script) > 0 ? ""
                              : typing.isOff(scriptSection.script) ? ""
                              : qsTr("Tap a language to turn it on.")
                    }

                    Repeater {
                        model: page.languageCount

                        InstalledRow {
                            readonly property var language: Languages.all[index]

                            languagesPage: page
                            visible: language.installed && language.script === scriptSection.script
                            code: language.code
                            name: language.name
                            on: page.typed.indexOf(code) >= 0
                            layoutOn: scriptSection.layoutOn
                            packaged: language.packaged
                            downloaded: language.downloaded
                            downloadUsed: language.source === "download"
                            experimental: language.experimental
                            onToggled: typing.setOn(code, !on)
                            onRemoved: LanguageDownloads.remove(code)
                        }
                    }
                }
            }

            SectionHeader {
                visible: ChineseData.installed && ChineseData.ready
                text: "中文"
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: ChineseData.installed && ChineseData.ready && !page.pinyinOn
                wrapMode: Text.Wrap
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeSmall
                text: qsTr("Turn on %1 in Keyboards to type these.").arg(page.layoutNames["Hans"])
            }

            InstalledRow {
                languagesPage: page
                visible: ChineseData.installed && ChineseData.ready
                code: ChineseData.code
                name: ChineseData.name
                on: true
                layoutOn: page.pinyinOn
                packaged: ChineseData.packaged
                downloaded: ChineseData.downloaded
                note: page.chineseNote
                onRemoved: ChineseData.remove()
            }

            SectionHeader {
                visible: page.downloadableCount > 0 || page.chineseToGet
                text: qsTr("Download")
            }

            // By alphabet, each with the system language first.
            Repeater {
                model: page.scripts

                Column {
                    id: downloadGroup

                    readonly property string script: modelData
                    readonly property int count: {
                        var n = 0
                        for (var i = 0; i < Languages.all.length; ++i)
                            n += Languages.all[i].script === script && page.downloadable(Languages.all[i]) ? 1 : 0
                        return n
                    }

                    width: parent.width
                    visible: count > 0

                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        height: implicitHeight + Theme.paddingMedium
                        verticalAlignment: Text.AlignBottom
                        color: Theme.highlightColor
                        font.pixelSize: Theme.fontSizeSmall
                        text: page.scriptName(downloadGroup.script)
                    }

                    Repeater {
                        model: page.languageCount

                        LanguageGetItem {
                            languagesPage: page
                            language: Languages.all[page.order[index]]
                            visible: language.script === downloadGroup.script && page.downloadable(language)
                        }
                    }
                }
            }

            Column {
                width: parent.width
                visible: page.chineseToGet

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    height: implicitHeight + Theme.paddingMedium
                    verticalAlignment: Text.AlignBottom
                    color: Theme.highlightColor
                    font.pixelSize: Theme.fontSizeSmall
                    text: "中文"
                }

                ChineseGetItem {
                    languagesPage: page
                }
            }

            Item {
                width: 1
                height: Theme.paddingLarge
                visible: page.anyPackaged
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: page.anyPackaged
                wrapMode: Text.Wrap
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeExtraSmall
                text: qsTr("Languages from a package are removed by uninstalling the package, together with its other languages.")
            }
        }

        VerticalScrollDecorator {}
    }
}
