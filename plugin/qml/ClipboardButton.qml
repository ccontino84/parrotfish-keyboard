// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND LGPL-2.1-or-later
//
// The paste button at the start of the bar: Jolla's PasteButtonBase.qml,
// PasteButton.qml and PasteButtonVertical.qml (jolla-keyboard, Jolla Ltd.,
// BSD-3-Clause). Changes: the text from ClipboardHistory (dots for a
// secret, with its time); the bubble clears the older entries too; its
// parent is the host's, whose list clips.
import QtQuick 2.6
import Sailfish.Silica 1.0
import com.jolla.keyboard 1.0
import Parrotfish.Keyboard 1.0

BackgroundItem {
    id: button

    property bool stacked   // landscape's column: the icon first, centred
    property alias bubbleParent: bubble.parent

    property bool available
    property int older   // entries before it
    // Along the bar.
    readonly property real length: !available ? 0 : stacked ? geometry.keyHeightLandscape
                                   : _expanded ? row.width + 2 * Theme.paddingMedium + (_arrowRoom ? Theme.paddingMedium : 0)
                                   : iconLength
    readonly property real iconLength: icon.width + Theme.paddingMedium

    signal pasteRequested()

    // For the list's arrow at the edge: the icon has it in its own margin, the text needs some.
    readonly property bool _arrowRoom: older > 0 && !stacked
    readonly property bool _expanded: ClipboardHistory.preview !== "" && (stacked || keyboard.expandedPaste)

    visible: available
    preventStealing: bubble.visible
    highlighted: down || bubble.visible

    onClicked: pasteRequested()
    onPressAndHold: {
        bubble.place()
        bubble.visible = true
        keyboard.cancelGesture()
    }
    onReleased: {
        if (bubble.visible && bubble.selected)
            ClipboardHistory.clear()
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

    SecretTime { stacked: button.stacked; until: ClipboardHistory.until }

    Row {
        id: row

        height: parent.height
        anchors.right: button.stacked ? undefined : parent.right
        anchors.rightMargin: button._arrowRoom ? Theme.paddingSmall : Theme.paddingMedium
        anchors.horizontalCenter: button.stacked ? parent.horizontalCenter : undefined
        layoutDirection: button.stacked ? Qt.LeftToRight : Qt.RightToLeft

        Icon {
            id: icon
            anchors.verticalCenter: parent.verticalCenter
            source: "image://theme/icon-m-clipboard"
        }

        Label {
            id: label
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
            text: button.older > 0 ? qsTr("Clear history") : qsTrId("text_input-la-clear_clipboard")
        }
    }
}
