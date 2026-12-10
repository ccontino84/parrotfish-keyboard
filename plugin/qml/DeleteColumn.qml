// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// DeleteBar for the split keyboard's middle column: one step per line, the
// text before dimmed, the marked steps struck through below it; after the
// drag, the deleted steps, the whole column a tap that puts them back.
import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: deleteColumn

    property QtObject drag
    property string hintText   // the handler's (its translation context)
    readonly property bool covering: visible && drag !== null && drag.showing

    readonly property bool _previewing: drag !== null && drag.count > 0
    readonly property bool _offering: drag !== null && drag.offering
    // With more lines than room, the last two fade where the column ends.
    readonly property real _fadeFrom: Math.max(0, 1 - 2 * (Theme.fontSizeSmall + Theme.paddingMedium)
                                                      / Math.max(1, height))

    function _lineText(text) {
        var line = drag.oneLine(text).trim()
        return line !== "" ? line : "\u2423"   // spaces only
    }

    BackgroundItem {
        anchors.fill: parent
        visible: deleteColumn._offering
        onClicked: deleteColumn.drag.restore()
    }

    // The preview's steps ({ text, marked }), or the offer's, all marked but not struck.
    Item {
        id: linesBox
        anchors.fill: parent
        clip: true
        visible: deleteColumn._previewing || deleteColumn._offering

        Column {
            id: lines
            y: Theme.paddingMedium
            width: parent.width
            spacing: Theme.paddingMedium

            Repeater {
                model: deleteColumn._previewing ? deleteColumn.drag.tokens
                                                : deleteColumn._offering ? deleteColumn.drag.offerSteps : []

                Label {
                    id: stepLabel
                    readonly property bool offered: typeof modelData === "string"
                    readonly property bool marked: offered || modelData.marked
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, deleteColumn.width - 2 * Theme.paddingMedium)
                    color: marked ? Theme.highlightColor : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeSmall
                    font.strikeout: marked && !offered
                    truncationMode: TruncationMode.Fade
                    textFormat: Text.PlainText
                    text: deleteColumn._lineText(offered ? modelData : modelData.text)

                    Rectangle {
                        z: -1
                        visible: stepLabel.marked
                        anchors { fill: parent; margins: -Theme.paddingSmall / 2 }
                        radius: Theme.paddingSmall
                        color: Theme.highlightBackgroundColor
                        opacity: Theme.highlightBackgroundOpacity
                    }
                }
            }
        }
    }

    OpacityRampEffect {
        sourceItem: linesBox
        enabled: linesBox.visible && lines.y + lines.height > deleteColumn.height
        direction: 2   // top to bottom
        offset: deleteColumn._fadeFrom
        slope: 1 / Math.max(0.01, 1 - deleteColumn._fadeFrom)
    }

    BarHint {
        anchors.fill: parent
        visible: deleteColumn.drag !== null && deleteColumn.drag.hinting && !deleteColumn._previewing
        stacked: true
        text: deleteColumn.hintText
    }
}
