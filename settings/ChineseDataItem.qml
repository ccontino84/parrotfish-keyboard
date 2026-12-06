// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The pinyin data (ChineseData) installed, on ParrotfishLanguages.qml: a
// language row with its switch, always on (the only Chinese one);
// downloaded (Delete) or from the package.
import QtQuick 2.0
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0

ListItem {
    id: item

    property Item languagesPage
    readonly property string code: ChineseData.code

    // Here, not in the menu: the menu is gone when the remorse runs its callback.
    function removeData() {
        Remorse.popupAction(languagesPage, ChineseData.packaged ? qsTr("Back to the package's copy")
                                                                : qsTr("Deleted %1").arg(ChineseData.name),
                            function() { ChineseData.remove() })
    }

    contentHeight: Theme.itemSizeMedium
    onClicked: languagesPage.keepOn(code)
    menu: ChineseData.downloaded ? deleteMenu : packageMenu

    Component {
        id: deleteMenu
        ContextMenu {
            MenuItem {
                text: qsTr("Delete")
                onClicked: item.removeData()
            }
        }
    }

    Component {
        id: packageMenu
        ContextMenu {
            MenuLabel {
                text: qsTr("Installed with a language package")
            }
        }
    }

    Switch {
        id: languageSwitch
        x: Theme.horizontalPageMargin - Theme.paddingLarge
        anchors.verticalCenter: parent.verticalCenter
        automaticCheck: false
        checked: true
        opacity: item.languagesPage.pinyinOn ? 1 : 0.4
        onClicked: item.languagesPage.keepOn(item.code)
    }

    Column {
        opacity: item.languagesPage.pinyinOn ? 1 : 0.4
        anchors {
            left: languageSwitch.right
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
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
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeExtraSmall
            color: item.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
            text: item.languagesPage.keptOn === item.code ? qsTr("The keyboard needs one language")
                  : (ChineseData.downloaded ? qsTr("Downloaded") : qsTr("Package")) + " · " + qsTr("For the 拼音 keyboard")
        }
    }
}
