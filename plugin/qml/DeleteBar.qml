// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The bar during a drag from Backspace (DeleteDrag): what it deletes, or
// the hint while Backspace is held; after it, what it deleted, a tap puts
// it back. covering: the suggestions are hidden.
import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: bar

    property QtObject drag
    property string hintText   // the handler's (its translation context)
    readonly property bool covering: visible && drag !== null && drag.showing

    readonly property bool _previewing: drag !== null && drag.count > 0
    readonly property bool _offering: drag !== null && drag.offering

    readonly property real _space: Math.max(0, width - 2 * Theme.paddingLarge)
    // At least a third of the bar for the text before, if it has as much.
    readonly property real _contextMin: Math.min(contextLabel.implicitWidth, _space / 3)
    readonly property bool _fits: markedLabel.implicitWidth <= _space - _contextMin
    readonly property real _contextWidth: _fits ? Math.min(contextLabel.implicitWidth, _space - markedLabel.implicitWidth)
                                                : _contextMin

    BackgroundItem {
        anchors.fill: parent
        visible: bar._offering
        onClicked: bar.drag.restore()
    }

    // Silica's Label elides only on the right: a plain Text.
    Text {
        id: contextLabel
        visible: bar._previewing
        anchors.verticalCenter: parent.verticalCenter
        x: bar._fits ? bar.width - Theme.paddingLarge - markedLabel.implicitWidth - width
                         : Theme.paddingLarge
        width: bar._contextWidth
        color: Theme.secondaryColor
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        horizontalAlignment: Text.AlignRight   // next to the deleted part
        elide: Text.ElideLeft
        textFormat: Text.PlainText
        // A space at the end would hang past the right edge: a no-break one.
        text: (bar._previewing ? bar.drag.oneLine(bar.drag.context) : "").replace(/ +$/, function(spaces) {
            return spaces.replace(/ /g, "\u00a0")
        })
    }

    // What the drag deletes; after it, the offer in the same place (no text before).
    Label {
        id: markedLabel
        visible: bar._previewing || bar._offering
        anchors.verticalCenter: parent.verticalCenter
        x: contextLabel.x + bar._contextWidth
        width: Math.min(implicitWidth, bar._space - bar._contextWidth)
        color: Theme.highlightColor
        font.pixelSize: Theme.fontSizeSmall
        font.strikeout: bar._previewing
        truncationMode: TruncationMode.Fade
        textFormat: Text.PlainText
        text: bar._previewing ? bar.drag.oneLine(bar.drag.marked)
                              : bar._offering ? bar.drag.oneLine(bar.drag.offer) : ""

        Rectangle {
            z: -1
            anchors { fill: parent; topMargin: -Theme.paddingSmall; bottomMargin: -Theme.paddingSmall }
            radius: Theme.paddingSmall
            color: Theme.highlightBackgroundColor
            opacity: Theme.highlightBackgroundOpacity
        }
    }

    BarHint {
        anchors.fill: parent
        visible: bar.drag !== null && bar.drag.hinting && !bar._previewing
        text: bar.hintText
    }
}
