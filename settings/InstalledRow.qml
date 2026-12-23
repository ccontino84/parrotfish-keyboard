// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// A language on the phone, on ParrotfishLanguages.qml: its switch, where
// its data is from, and its menu (Delete for a download).
import QtQuick 2.0
import Sailfish.Silica 1.0

ListItem {
    id: item

    property Item languagesPage
    property string code
    property string name
    property bool on
    // Its layout is on in Jolla's Keyboards.
    property bool layoutOn: true
    property bool packaged
    property bool downloaded
    // The copy in use is the download.
    property bool downloadUsed: downloaded
    property bool experimental
    property string note
    signal toggled()
    signal removed()

    // Here, not in the menu: the menu is gone when the remorse runs its callback.
    function removeData() {
        languagesPage.confirmRemoval(name, packaged, function() { item.removed() })
    }

    contentHeight: Theme.itemSizeMedium
    onClicked: if (layoutOn) toggled()
    menu: ContextMenu {
        MenuLabel {
            visible: !item.downloaded
            text: qsTr("Installed with a language package")
        }
        MenuItem {
            visible: item.downloaded
            text: qsTr("Delete")
            onClicked: item.removeData()
        }
    }

    Switch {
        id: languageSwitch
        x: Theme.horizontalPageMargin - Theme.paddingLarge
        anchors.verticalCenter: parent.verticalCenter
        automaticCheck: false
        checked: item.on
        opacity: item.layoutOn ? 1 : 0.4
        onClicked: if (item.layoutOn) item.toggled()
    }

    Column {
        anchors {
            left: languageSwitch.right
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
            verticalCenter: parent.verticalCenter
        }
        opacity: item.layoutOn ? 1 : 0.4

        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            text: item.name
            color: item.highlighted ? Theme.highlightColor : Theme.primaryColor
        }
        Label {
            width: parent.width
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeExtraSmall
            color: item.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
            text: (item.experimental ? qsTr("Experimental") + " · " : "")
                  + (item.downloadUsed ? qsTr("Downloaded") : qsTr("Package"))
                  + (item.note !== "" ? " · " + item.note : "")
        }
    }
}
