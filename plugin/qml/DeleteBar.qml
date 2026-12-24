// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The bar during a drag from Backspace (DeleteDrag): what it deletes, or
// the hint while Backspace is held. covering: the suggestions are hidden.
// After it: DeleteOffer.
import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: bar

    property QtObject drag
    readonly property bool covering: visible && drag !== null && drag.showing

    readonly property bool _previewing: drag !== null && drag.count > 0

    readonly property real _margin: 2 * Theme.paddingSmall
    readonly property real _space: Math.max(0, width - 2 * _margin)
    // At least a third of the bar for the text before, if it has as much.
    readonly property real _contextMin: Math.min(contextLabel.implicitWidth, _space / 3)
    readonly property bool _fits: markedLabel.implicitWidth <= _space - _contextMin
    readonly property real _contextWidth: _fits ? Math.min(contextLabel.implicitWidth, _space - markedLabel.implicitWidth)
                                                : _contextMin

    // Silica's Label elides only on the right: a plain Text.
    Text {
        id: contextLabel
        visible: bar._previewing
        anchors.verticalCenter: parent.verticalCenter
        x: bar._fits ? bar.width - bar._margin - markedLabel.implicitWidth - width
                         : bar._margin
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

    DeletedText {
        id: markedLabel
        visible: bar._previewing
        anchors.verticalCenter: parent.verticalCenter
        x: contextLabel.x + bar._contextWidth
        width: Math.min(implicitWidth, bar._space - bar._contextWidth)
        leftSpread: 0   // next to the text before
        font.strikeout: true
        text: bar._previewing ? bar.drag.oneLine(bar.drag.marked) : ""
    }

    BarHint {
        anchors.fill: parent
        visible: bar.drag !== null && bar.drag.hinting && !bar._previewing
        text: bar.drag !== null ? bar.drag.hintText : ""
    }
}
