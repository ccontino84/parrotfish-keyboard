// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// DeleteBar for the split keyboard's middle column: one step per line, the
// text before dimmed, the marked steps struck through below it.
import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: deleteColumn

    property QtObject drag
    property string hintText   // the handler's (its translation context)
    readonly property bool covering: visible && drag !== null && drag.showing

    readonly property bool _previewing: drag !== null && drag.count > 0

    function _lineText(text) {
        var line = drag.oneLine(text).trim()
        return line !== "" ? line : "\u2423"   // spaces only
    }

    Column {
        id: lines
        visible: deleteColumn._previewing
        y: Theme.paddingMedium
        width: parent.width
        spacing: Theme.paddingMedium

        Repeater {
            model: deleteColumn._previewing ? deleteColumn.drag.tokens : []

            Label {
                id: tokenLabel
                readonly property bool marked: modelData.marked
                // The last lines fade out where the column ends.
                readonly property real _below: lines.y + y + height - deleteColumn.height
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, deleteColumn.width - 2 * Theme.paddingMedium)
                opacity: _below <= 0 ? 1 : Math.max(0, 1 - _below / height)
                color: marked ? Theme.highlightColor : Theme.secondaryColor
                font.pixelSize: Theme.fontSizeSmall
                font.strikeout: marked
                truncationMode: TruncationMode.Fade
                textFormat: Text.PlainText
                text: deleteColumn._lineText(modelData.text)

                Rectangle {
                    z: -1
                    visible: tokenLabel.marked
                    anchors { fill: parent; margins: -Theme.paddingSmall / 2 }
                    radius: Theme.paddingSmall
                    color: Theme.highlightBackgroundColor
                    opacity: Theme.highlightBackgroundOpacity
                }
            }
        }
    }

    BarHint {
        anchors.fill: parent
        visible: deleteColumn.drag !== null && deleteColumn.drag.hinting && !deleteColumn._previewing
        stacked: true
        text: deleteColumn.hintText
    }
}
