// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The pinyin data (ChineseData) to download or update, on
// ParrotfishLanguages.qml, as LanguageGetItem: its size or its download's
// state, and the download icon (✕ while it runs).
import QtQuick 2.0
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0

ListItem {
    id: item

    property Item languagesPage
    readonly property bool busy: ChineseData.state === "downloading" || ChineseData.state === "verifying"
    readonly property string code: ChineseData.code

    function get() {
        if (languagesPage.confirmDownload(code))
            ChineseData.download()
    }

    // Here, not in the menu: the menu is gone when the remorse runs its callback.
    function removeData() {
        Remorse.popupAction(languagesPage, qsTr("Deleted %1").arg(ChineseData.name), function() { ChineseData.remove() })
    }

    contentHeight: Theme.itemSizeMedium
    onClicked: if (!busy) get()
    // A failed first download keeps its checked files for the next try: they can go.
    menu: ChineseData.state === "failed" && !ChineseData.ready ? deleteMenu : null

    Component {
        id: deleteMenu
        ContextMenu {
            MenuItem {
                text: qsTr("Delete")
                onClicked: item.removeData()
            }
        }
    }

    Column {
        anchors {
            left: parent.left
            leftMargin: Theme.horizontalPageMargin
            right: actionButton.left
            rightMargin: Theme.paddingMedium
            verticalCenter: parent.verticalCenter
        }

        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            text: ChineseData.name
            color: item.highlighted ? Theme.highlightColor : Theme.primaryColor
        }
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            font.pixelSize: Theme.fontSizeExtraSmall
            color: item.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
            text: {
                var page = item.languagesPage
                if (ChineseData.state !== "") {
                    var text = page.jobText({"state": ChineseData.state, "error": ChineseData.error,
                                             "received": ChineseData.received,
                                             "total": ChineseData.total > 0 ? ChineseData.total : ChineseData.downloadSize})
                    return ChineseData.state === "failed" ? text + ". " + qsTr("Tap to try again") : text
                }
                if (page.armed === item.code)
                    return qsTr("Mobile data: tap again to download (%1 MB)").arg(page.megabytes(ChineseData.downloadSize))
                return qsTr("For the 拼音 keyboard") + " · " + qsTr("%1 MB").arg(page.megabytes(ChineseData.downloadSize))
            }
        }
    }

    IconButton {
        id: actionButton
        anchors {
            right: parent.right
            rightMargin: Theme.horizontalPageMargin - Theme.paddingMedium
            verticalCenter: parent.verticalCenter
        }
        icon.source: item.busy ? "image://theme/icon-m-clear" : "image://theme/icon-m-cloud-download"
        onClicked: item.busy ? ChineseData.cancel() : item.get()
    }
}
