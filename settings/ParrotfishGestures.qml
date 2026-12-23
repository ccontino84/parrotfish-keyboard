// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Gestures on the keys: dragging Backspace, sliding the spacebar, the swipe
// between keyboards.
import QtQuick 2.0
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0

Page {
    id: page

    SwipeSettings { id: swipes }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column

            width: parent.width

            PageHeader {
                title: qsTr("Gestures")
            }

            KeyboardPreview {
                page: page
            }

            SettingSwitch {
                key: "backspace-drag"
                defaultValue: true
                text: qsTr("Drag Backspace to delete words")
                description: qsTr("Slide left from Backspace to delete words, back right to bring them back")
            }

            SettingSwitch {
                id: spaceCursorSwitch
                key: "space-cursor"
                text: qsTr("Slide the spacebar to move the cursor")
                description: qsTr("Experimental. Not in Android apps")
            }

            SettingSwitch {
                key: "space-cursor-repeat"
                enabled: spaceCursorSwitch.on
                text: qsTr("Keep moving past the spacebar's ends")
                description: qsTr("Hold past an end of the spacebar: the cursor goes on at the slide's speed")
            }

            TextSwitch {
                automaticCheck: false
                enabled: !swipes.typing
                text: qsTr("Swipe to switch keyboards")
                description: swipes.typing ? qsTr("Off while swipe typing is on (Typing page)")
                                           : qsTr("Long-press the spacebar to switch too")
                checked: swipes.switching
                onClicked: swipes.setSwitching(!swipes.switching)
            }
        }

        VerticalScrollDecorator {}
    }
}
