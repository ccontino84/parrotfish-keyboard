// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// All the candidates in a grid; longer ones take several cells. Touches are
// its own: a Flickable doesn't scroll in Jolla's keyboard. closeRowHeight:
// a row with a keyboard button, where the grid covers the host's own button.
import QtQuick 2.6
import Sailfish.Silica 1.0

Rectangle {
    id: grid

    property var model: null   // CompositionEngine
    property real barHeight: Theme.itemSizeSmall
    property real closeRowHeight: 0
    property real closeButtonWidth: barHeight
    property int columns: 5
    signal picked(int index)
    signal closeRequested()

    readonly property real cellWidth: Math.floor(cells.width / columns)
    readonly property real maxScroll: Math.max(0, flow.height - cells.height)
    property real scrollY: 0

    color: Theme.highlightDimmerColor

    Item {
        id: cells
        anchors { fill: parent; bottomMargin: grid.closeRowHeight }
        clip: true

        Flow {
            id: flow
            width: cells.width
            y: -grid.scrollY
            onHeightChanged: grid._fill()

            Repeater {
                model: grid.model
                Item {
                    id: cell
                    readonly property int index: model.index
                    width: Math.min(flow.width, Math.ceil((label.implicitWidth + 2 * Theme.paddingMedium)
                                                          / grid.cellWidth) * grid.cellWidth)
                    height: grid.barHeight

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.highlightBackgroundColor
                        opacity: Theme.highlightBackgroundOpacity
                        visible: touch.pressedCell === cell
                    }
                    Label {
                        id: label
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, cell.width - 2 * Theme.paddingSmall)
                        text: model.text
                        color: touch.pressedCell === cell || model.index === 0 ? Theme.highlightColor
                                                                               : Theme.primaryColor
                        font.pixelSize: Theme.fontSizeMedium
                        font.bold: model.whole === true
                        truncationMode: TruncationMode.Fade
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Math.max(1, Math.round(Theme.pixelRatio))
                        color: Theme.primaryColor
                        opacity: 0.1
                    }
                }
            }
        }

        // Where the view is.
        Rectangle {
            visible: grid.maxScroll > 0
            anchors.right: parent.right
            width: Math.max(2, Math.round(3 * Theme.pixelRatio))
            radius: width / 2
            height: Math.max(Theme.paddingLarge, cells.height * cells.height / Math.max(1, flow.height))
            y: (cells.height - height) * grid.scrollY / Math.max(1, grid.maxScroll)
            color: Theme.rgba(Theme.primaryColor, 0.4)
        }
    }

    // More candidates near the end, and while the grid isn't full.
    function _fill() {
        if (model && scrollY >= maxScroll - barHeight && model.rowCount() < model.candidateCount)
            model.fetchMore()
    }
    onMaxScrollChanged: {
        if (scrollY > maxScroll)
            scrollY = maxScroll
        _fill()
    }
    onScrollYChanged: _fill()
    // New candidates (a pick left some pinyin): from the top.
    Connections {
        target: grid.model
        onModelReset: {
            glide.stop()
            grid.scrollY = 0
        }
    }

    // A fling: from the finger's speed to a stop at a constant deceleration.
    NumberAnimation {
        id: glide
        target: grid
        property: "scrollY"
        easing.type: Easing.OutQuad
    }
    function _fling(velocity) {   // px/s of scrollY
        var deceleration = 1500 * Theme.pixelRatio
        var limit = 5000 * Theme.pixelRatio
        var v = Math.max(-limit, Math.min(limit, velocity))
        var target = Math.max(0, Math.min(maxScroll, scrollY + v * Math.abs(v) / (2 * deceleration)))
        var distance = Math.abs(target - scrollY)
        if (Math.abs(v) < 50 * Theme.pixelRatio || distance < 1)
            return
        glide.to = target
        // OutQuad starts at 2 * distance / duration: the finger's speed.
        glide.duration = Math.round(2000 * distance / Math.abs(v))
        glide.restart()
    }
    Component.onCompleted: _fill()

    // Over the whole grid, so that no touch reaches the keys underneath.
    MultiPointTouchArea {
        id: touch
        anchors.fill: parent
        maximumTouchPoints: 1

        property Item pressedCell: null
        property real startY
        property real startScroll
        property bool dragging: false
        property bool stopped: false   // the press stopped a glide: no pick
        property var samples: []       // [time, y] of the last moves

        function cellAt(x, y) {
            var p = mapToItem(flow, x, y)
            var item = flow.childAt(p.x, p.y)
            return item && item.index !== undefined && y < cells.height ? item : null
        }

        onPressed: {
            var p = touchPoints[0]
            startY = p.y
            stopped = glide.running
            glide.stop()
            startScroll = grid.scrollY
            dragging = false
            samples = [[Date.now(), p.y]]
            pressedCell = stopped ? null : cellAt(p.x, p.y)
        }
        onUpdated: {
            var p = touchPoints[0]
            if (!dragging && Math.abs(p.y - startY) > Theme.startDragDistance) {
                dragging = true
                pressedCell = null
                startY = p.y
            }
            if (dragging)
                grid.scrollY = Math.max(0, Math.min(grid.maxScroll, startScroll - (p.y - startY)))
            var now = Date.now()
            var recent = samples.filter(function(s) { return now - s[0] <= 100 })
            recent.push([now, p.y])
            samples = recent
        }
        onReleased: {
            var cell = pressedCell
            pressedCell = null
            if (dragging) {
                var now = Date.now()
                var first = samples[0]
                if (now - first[0] > 0 && now - samples[samples.length - 1][0] <= 100)
                    grid._fling(-(touchPoints[0].y - first[1]) * 1000 / (now - first[0]))
            } else if (!stopped && cell !== null && cell === cellAt(touchPoints[0].x, touchPoints[0].y))
                grid.picked(cell.index)
        }
        onCanceled: pressedCell = null
    }

    Item {
        visible: grid.closeRowHeight > 0
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: grid.closeRowHeight

        Rectangle {
            width: parent.width
            height: Math.max(1, Math.round(Theme.pixelRatio))
            color: Theme.primaryColor
            opacity: 0.1
        }
        GridButton {
            anchors.horizontalCenter: parent.horizontalCenter
            width: grid.closeButtonWidth
            height: parent.height
            open: true
            onClicked: grid.closeRequested()
        }
    }
}
