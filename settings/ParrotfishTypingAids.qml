// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Typing aids, opened from the Typing page.
import QtQuick 2.0
import Sailfish.Silica 1.0

Page {
    id: page

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column

            width: parent.width

            PageHeader {
                title: qsTr("Typing aids")
            }

            SettingSwitch {
                key: "automatic-capitals"
                defaultValue: true
                text: qsTr("Automatic capitals")
                description: qsTr("A capital letter at the start of a sentence")
            }

            SettingSwitch {
                key: "double-space-period"
                defaultValue: true
                text: qsTr("Period on double space")
                description: qsTr("Space twice after a word types a period")
            }

            SettingSwitch {
                key: "replace-emoticons"
                text: qsTr("Replace emoticons")
                description: qsTr("Space turns :-) into 🙂. Otherwise the emoji button offers it")
            }

            SettingSwitch {
                key: "long-press-accent"
                text: qsTr("Accent on long press")
                description: qsTr("A long press selects the most used accent of the language you are typing in")
            }

            SettingSwitch {
                key: "offensive-words"
                text: qsTr("Suggest offensive words")
            }

            SettingSwitch {
                key: "clipboard-history"
                defaultValue: true
                text: qsTr("Clipboard history")
                description: qsTr("The last ten texts you copied, left of the paste button")
            }
        }

        VerticalScrollDecorator {}
    }
}
