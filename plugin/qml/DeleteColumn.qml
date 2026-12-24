// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// DeleteBar for the split keyboard's middle column: one step per line, the
// text before dimmed, the marked steps struck through below it.
import QtQuick 2.6

Item {
    id: deleteColumn

    property QtObject drag
    readonly property bool covering: visible && drag !== null && drag.showing

    readonly property bool _previewing: drag !== null && drag.count > 0

    DeleteLines {
        anchors.fill: parent
        visible: deleteColumn._previewing
        drag: deleteColumn.drag
        steps: deleteColumn._previewing ? deleteColumn.drag.tokens : []
    }

    BarHint {
        anchors.fill: parent
        visible: deleteColumn.drag !== null && deleteColumn.drag.hinting && !deleteColumn._previewing
        stacked: true
        text: deleteColumn.drag !== null ? deleteColumn.drag.hintText : ""
    }
}
