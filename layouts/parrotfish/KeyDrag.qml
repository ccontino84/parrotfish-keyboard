// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The touch of a drag that starts on a key. Jolla's keyboard takes all
// touches and tells keys only of press and release: this item listens in
// (KeyTouches), and once the drag starts cancels the touch in Jolla's
// keyboard, so that the key types nothing. Which touch to claim(), when it
// is a drag (start()) and what that does is the owner's.
import QtQuick 2.6
import "toucharea.js" as TouchArea

Item {
    id: drag

    property bool listening: true
    property Item key: null   // stays lit during the drag; null: none does
    property bool ownMenuOpen: false   // the owner's long-press menu

    // The touch is then the menu's.
    readonly property bool menuOpen: ownMenuOpen || keyboard.languageSelectionPopupVisible === true
    readonly property Item area: _area
    readonly property real keyWidth: keyboard.layout ? keyboard.layout.width / 10 : 1   // a letter key's
    readonly property bool held: _held
    readonly property bool dragging: _dragging
    // Where and when the claimed touch started, in this item's coordinates.
    readonly property real startX: _startX
    readonly property real startY: _startY
    readonly property double pressTime: _pressTime

    signal pressed(var points)       // any touch, also while one is held
    signal moved(var point)          // the held touch
    signal lifted(var point)         // it ended, not canceled; stopped() follows
    signal stopped(bool wasDrag)     // no longer held

    property Item _area: null
    property int _pointId: -1        // the claimed touch until it ends, held or not; -1 if none
    property bool _held: false
    property bool _dragging: false
    property real _startX
    property real _startY
    property double _pressTime: 0

    Component.onCompleted: _area = TouchArea.find(keyboard)

    KeyTouches {
        listening: drag.listening && drag._area !== null
        area: drag._area
        pager: keyboard
        onPressed: drag.pressed(points)
        onUpdated: drag._updated(points)
        onReleased: drag._released(points, canceled)
    }

    // A touch point in this item's coordinates.
    function at(point) {
        return mapFromItem(_area, point.x, point.y)
    }

    function claim(point) {
        var p = at(point)
        _startX = p.x
        _startY = p.y
        _pressTime = Date.now()
        _pointId = point.pointId
        _dragging = false
        _held = true
        // A touch that starts here never swipes to another layout; Jolla's
        // keyboard allows it again when all fingers lift.
        keyboard.interactive = false
    }

    // Claims the one of `points` that is on the key (which this item fills);
    // whether there is one.
    function claimOnKey(points) {
        if (menuOpen || !key.visible || key.width <= 0 || !TouchArea.within(key, keyboard.layout))
            return false
        for (var i = 0; i < points.length; ++i) {
            var p = at(points[i])
            if (p.x >= 0 && p.x < width && p.y >= 0 && p.y < height) {
                claim(points[i])
                return true
            }
        }
        return false
    }

    // Whether the touch, now at `p`, went more than `distance` up or down, and
    // more so than `sideways`: a swipe down to close the keyboard, or a slip.
    function slipped(p, distance, sideways) {
        var up = Math.abs(p.y - _startY)
        return up > distance && up > sideways
    }

    function start() {
        _dragging = true
        cancelKey()
        if (key)
            key.pressed = true   // still held: keep it lit
    }

    // Releases the key in Jolla's keyboard: it does nothing.
    function cancelKey() {
        keyboard.cancelTouchPoint(_pointId)
    }

    function stop() {
        if (!_held)
            return
        var wasDrag = _dragging
        _held = false
        _dragging = false
        if (wasDrag && key)
            key.pressed = false
        stopped(wasDrag)
    }

    function _updated(points) {
        var point = _held ? TouchArea.point(points, _pointId) : null
        if (!point)
            return
        if (menuOpen)
            stop()
        else
            moved(point)
    }

    function _released(points, canceled) {
        var point = TouchArea.point(points, _pointId)
        if (!point)
            return
        if (_held && !canceled)
            lifted(point)
        stop()
        _pointId = -1
        // Jolla's keyboard does it only at a lift, and not from its popup.
        if (canceled || menuOpen)
            keyboard.interactive = true
    }
}
