// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// A drag's steps in the split keyboard's middle column, one per line.
import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: deleteLines

    property QtObject drag
    // The preview's steps ({ text, marked }), or the offer's (texts), all marked but not struck.
    property var steps: []

    // With more lines than room, the last two fade where the column ends.
    readonly property real _fadeFrom: Math.max(0, 1 - 2 * (Theme.fontSizeSmall + Theme.paddingMedium)
                                                      / Math.max(1, height))

    function _lineText(text) {
        var line = drag.oneLine(text).trim()
        return line !== "" ? line : "\u2423"   // spaces only
    }

    Item {
        id: linesBox
        anchors.fill: parent
        clip: true

        Column {
            id: lines
            y: Theme.paddingMedium
            width: parent.width
            spacing: Theme.paddingMedium

            Repeater {
                model: deleteLines.steps

                DeletedText {
                    readonly property bool offered: typeof modelData === "string"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, deleteLines.width - 2 * Theme.paddingMedium)
                    marked: offered || modelData.marked
                    spread: Theme.paddingSmall / 2
                    font.strikeout: marked && !offered
                    text: deleteLines._lineText(offered ? modelData : modelData.text)
                }
            }
        }
    }

    OpacityRampEffect {
        sourceItem: linesBox
        enabled: deleteLines.visible && lines.y + lines.height > deleteLines.height
        direction: 2   // top to bottom
        offset: deleteLines._fadeFrom
        slope: 1 / Math.max(0.01, 1 - deleteLines._fadeFrom)
    }
}
