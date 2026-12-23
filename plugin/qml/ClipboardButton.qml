// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND LGPL-2.1-or-later
//
// The paste button at the start of the bar: Jolla's PasteButtonBase.qml,
// PasteButton.qml and PasteButtonVertical.qml (jolla-keyboard, Jolla Ltd.,
// BSD-3-Clause). Changes: the text from ClipboardHistory (dots for a
// secret); the bubble's parent is the host's, whose list clips.
import QtQuick 2.6
import Sailfish.Silica 1.0
import com.jolla.keyboard 1.0
import Parrotfish.Keyboard 1.0

BackgroundItem {
    id: button

    property bool stacked   // landscape's column: the icon first, centred
    property alias bubbleParent: bubble.parent

    signal pasteRequested()

    readonly property bool _expanded: stacked || keyboard.expandedPaste

    visible: keyboard.pasteEnabled
    width: stacked ? (parent ? parent.width : 0) : !visible ? 0
           : _expanded ? row.width + 2 * Theme.paddingMedium : icon.width + Theme.paddingMedium
    height: stacked ? (visible ? geometry.keyHeightLandscape : 0) : parent ? parent.height : 0
    preventStealing: bubble.visible
    highlighted: down || bubble.visible

    onClicked: {
        pasteRequested()
        keyboard.expandedPaste = false
    }
    onPressAndHold: {
        bubble.place()
        bubble.visible = true
        keyboard.cancelGesture()
    }
    onReleased: {
        if (bubble.visible && bubble.selected)
            Clipboard.text = ""
        bubble.visible = false
    }
    onCanceled: bubble.visible = false
    onPositionChanged: {
        if (!bubble.visible)
            return
        var pos = mapToItem(bubble, mouse.x, mouse.y - geometry.clearPasteTouchDelta)
        var was = bubble.selected
        bubble.selected = bubble.contains(Qt.point(pos.x, pos.y))
        if (was !== bubble.selected) {
            SampleCache.play("/usr/share/sounds/jolla-ambient/stereo/keyboard_letter.wav")
            buttonPressEffect.play()
        }
    }

    Row {
        id: row

        height: parent.height
        anchors.right: button.stacked ? undefined : parent.right
        anchors.rightMargin: Theme.paddingMedium
        anchors.horizontalCenter: button.stacked ? parent.horizontalCenter : undefined
        layoutDirection: button.stacked ? Qt.LeftToRight : Qt.RightToLeft

        Icon {
            id: icon
            anchors.verticalCenter: parent.verticalCenter
            source: "image://theme/icon-m-clipboard"
        }

        Label {
            visible: button._expanded
            height: parent.height
            width: Math.min(button.stacked ? button.width - icon.width : Screen.width / 2, implicitWidth)
            font.pixelSize: Theme.fontSizeSmall
            truncationMode: TruncationMode.Fade
            verticalAlignment: Text.AlignVCenter
            maximumLineCount: 1
            textFormat: Text.PlainText
            text: ClipboardHistory.preview
        }
    }

    Rectangle {
        id: bubble

        property bool selected

        function place() {
            var at = button.mapToItem(parent, 0, 0)
            x = button.stacked ? at.x + (button.width - width) / 2 : Math.max(0, at.x)
            y = at.y - height
        }

        z: 10
        visible: false
        width: clearLabel.width + geometry.clearPasteMargin
        height: clearLabel.height + geometry.clearPasteMargin
        radius: geometry.popperRadius
        color: keyboard.popperBackgroundColor
        onVisibleChanged: selected = false

        Label {
            id: clearLabel
            anchors.centerIn: parent
            font.bold: bubble.selected
            color: bubble.selected ? button.palette.primaryColor : button.palette.secondaryColor
            text: qsTrId("text_input-la-clear_clipboard")
        }
    }
}
