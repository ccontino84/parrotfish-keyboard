// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// What a drag from Backspace deletes, or offers back, on its highlight.
import QtQuick 2.6
import Sailfish.Silica 1.0

Label {
    id: deleted

    property bool marked: true
    // The highlight around the text.
    property real spread: Theme.paddingSmall
    property real leftSpread: spread

    color: marked ? Theme.highlightColor : Theme.secondaryColor
    font.pixelSize: Theme.fontSizeSmall
    elide: Text.ElideRight   // Silica's fade would take the highlight's end with it
    textFormat: Text.PlainText

    Rectangle {
        z: -1
        visible: deleted.marked
        x: -deleted.leftSpread
        y: -deleted.spread
        width: deleted.width + deleted.leftSpread + deleted.spread
        height: deleted.height + 2 * deleted.spread
        radius: Theme.paddingSmall
        color: Theme.highlightBackgroundColor
        opacity: Theme.highlightBackgroundOpacity
    }
}
