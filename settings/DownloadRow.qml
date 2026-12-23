// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// A language to download or update, on ParrotfishLanguages.qml: its size
// or its download's state, and the download icon (✕ while it runs).
import QtQuick 2.0
import Sailfish.Silica 1.0

ListItem {
    id: item

    property Item languagesPage
    property string code
    property string name
    property bool experimental
    property string note
    property real size
    // Its download ({state, error, received, total}, as LanguageDownloads.jobs), or none.
    property var job
    // A failed download left files that can go.
    property bool leftovers: false
    signal download()
    signal cancel()
    signal removed()

    readonly property bool busy: !!job && job.state !== "failed"

    function get() {
        if (languagesPage.confirmDownload(code))
            download()
    }

    // Here, not in the menu: the menu is gone when the remorse runs its callback.
    function removeData() {
        languagesPage.confirmRemoval(name, false, function() { item.removed() })
    }

    function _errorText(error) {
        var parts = error.split(" ")
        var kind = parts[0]
        if (kind === "space")
            return qsTr("Not enough storage: %1 MB more needed").arg(languagesPage.megabytes(Number(parts[1])))
        if (kind === "network")
            return qsTr("The download failed")
        if (kind === "checksum")
            return qsTr("A downloaded file was damaged")
        if (kind === "write")
            return qsTr("The language couldn't be saved")
        if (kind === "unavailable")
            return qsTr("Not available for download")
        return qsTr("The download stopped")
    }

    function _jobText() {
        if (job.state === "queued")
            return qsTr("Waiting")
        if (job.state === "verifying")
            return qsTr("Checking")
        if (job.state === "failed")
            return _errorText(job.error) + ". " + qsTr("Tap to try again")
        return qsTr("%1 of %2 MB").arg((job.received / 1000000).toFixed(1)).arg(languagesPage.megabytes(job.total))
    }

    contentHeight: Theme.itemSizeMedium
    onClicked: if (!busy) get()
    menu: leftovers ? deleteMenu : null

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
            text: item.name
            color: item.highlighted ? Theme.highlightColor : Theme.primaryColor
        }
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            font.pixelSize: Theme.fontSizeExtraSmall
            color: item.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
            text: {
                if (item.job)
                    return item._jobText()
                var megabytes = item.languagesPage.megabytes(item.size)
                if (item.languagesPage.armed === item.code)
                    return qsTr("Mobile data: tap again to download (%1 MB)").arg(megabytes)
                return (item.experimental ? qsTr("Experimental") + " · " : "")
                       + (item.note !== "" ? item.note + " · " : "") + qsTr("%1 MB").arg(megabytes)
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
        onClicked: item.busy ? item.cancel() : item.get()
    }
}
