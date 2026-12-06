// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Drag from Backspace to delete words (DeleteDrag). Jolla's keyboard takes
// all touches and tells keys only of press and release: this item listens
// to the same touch area without taking them, and once the drag starts
// cancels the touch in Jolla's keyboard, so that Backspace deletes nothing.
import QtQuick 2.6
import QtFeedback 5.0
import com.meego.maliitquick 1.0
import Nemo.Configuration 1.0
import Parrotfish.Keyboard 1.0
import "toucharea.js" as TouchArea

Item {
    id: backspaceDrag

    property Item key: parent
    readonly property var _handler: keyboard.inputHandler
    readonly property bool active: config.value !== false && config.value !== "false" && _touchArea !== null

    // Distances in letter-key widths: the drag starts after half a key to
    // the left; every further step marks one more.
    readonly property real _keyWidth: keyboard.layout ? keyboard.layout.width / 10 : width
    readonly property real _startDistance: 0.5 * _keyWidth
    readonly property real _stepDistance: 0.8 * _keyWidth
    // Jolla's keyboard clicks on every key the finger moves onto: near the
    // key's left edge the drag starts sooner, while still on Backspace.
    readonly property real _edgeMargin: 0.05 * _keyWidth
    readonly property real _minStartDistance: 0.1 * _keyWidth
    // Jolla's Backspace repeats after 500 ms (a little earlier: to be safe).
    readonly property int _repeatDelay: 450

    property Item _touchArea: null
    property int _pointId: -1   // the touch that started on this key; -1 if none
    property real _startX
    property real _startY
    property double _pressTime: 0
    property bool _dragging: false
    // The handler's DeleteDrag, or ownDrag in fields where Jolla's handler types.
    property QtObject _drag: null
    property int _marked: 0

    anchors.fill: parent

    Component.onCompleted: _touchArea = TouchArea.find(keyboard)

    ConfigurationValue {
        id: config
        key: "/apps/parrotfish-keyboard/backspace-drag"   // true, false
        defaultValue: true
    }

    Connections {
        target: backspaceDrag.active ? backspaceDrag._touchArea : null
        onPressed: backspaceDrag._pressed(touchPoints)
        onUpdated: backspaceDrag._updated(touchPoints)
        onReleased: backspaceDrag._released(touchPoints)
        onCanceled: backspaceDrag._released(touchPoints)
    }

    DeleteDrag {
        id: ownDrag
    }

    Connections {
        target: backspaceDrag._drag === ownDrag ? MInputMethodQuick : null
        onSurroundingTextChanged: ownDrag.fieldReported(backspaceDrag._textBefore())
        onCursorPositionChanged: ownDrag.fieldReported(backspaceDrag._textBefore())
    }

    function _textBefore() {
        var pos = MInputMethodQuick.cursorPosition
        return MInputMethodQuick.surroundingText.substring(Math.max(0, pos - 1000), pos)
    }

    function _begin(repeated) {
        if (!_handler)
            return false
        if (typeof _handler.dragBegin === "function") {
            _drag = _handler.deleteDrag
            return _handler.dragBegin(repeated)
        }
        if (MInputMethodQuick.hiddenText || !MInputMethodQuick.surroundingTextValid
                || MInputMethodQuick.hasSelection || (_handler.preedit !== undefined && _handler.preedit !== ""))
            return false
        _drag = ownDrag
        return ownDrag.begin(_textBefore(), "", repeated)
    }

    // The bar's hint while Backspace is held, once it repeats.
    Timer {
        id: holdHint
        interval: backspaceDrag._repeatDelay
        onTriggered: {
            if (backspaceDrag._pointId !== -1 && !backspaceDrag._dragging)
                backspaceDrag._hint(true)
        }
    }

    function _hint(shown) {
        if (_handler && _handler.deleteDrag)
            _handler.deleteDrag.hinting = shown
    }

    ThemeEffect {
        id: tickEffect
        effect: ThemeEffect.PressWeak   // as Jolla's key presses
    }

    function _inCurrentLayout() {
        for (var item = key; item; item = item.parent) {
            if (item === keyboard.layout)
                return true
        }
        return false
    }

    function _find(points) {
        for (var i = 0; i < points.length; ++i) {
            if (points[i].pointId === _pointId)
                return points[i]
        }
        return null
    }

    function _pressed(points) {
        ownDrag.abandon()   // another key: the field is no longer the drag's
        if (_pointId !== -1 || !key.visible || key.width <= 0 || !_inCurrentLayout())
            return
        for (var i = 0; i < points.length; ++i) {
            var p = mapFromItem(_touchArea, points[i].x, points[i].y)
            if (p.x >= 0 && p.x < width && p.y >= 0 && p.y < height) {
                _pointId = points[i].pointId
                _startX = p.x
                _startY = p.y
                _pressTime = Date.now()
                holdHint.restart()
                _dragging = false
                _marked = 0
                // A touch that starts here never swipes to another layout;
                // Jolla's keyboard allows it again when all fingers lift.
                keyboard.interactive = false
                return
            }
        }
    }

    function _updated(points) {
        var point = _pointId !== -1 ? _find(points) : null
        if (!point)
            return
        if (keyboard.languageSelectionPopupVisible) {
            _stop()
            return
        }
        var p = mapFromItem(_touchArea, point.x, point.y)
        var left = _startX - p.x
        if (!_dragging) {
            var up = Math.abs(p.y - _startY)
            if (up > _startDistance && up > left) {
                _pointId = -1   // a swipe down to close the keyboard, or a slip
                _hint(false)
                return
            }
            var startAt = Math.min(_startDistance, Math.max(_minStartDistance, _startX - _edgeMargin))
            if ((left < startAt && p.x >= 0) || left < up)
                return
            var repeated = Date.now() - _pressTime >= _repeatDelay
            if (!_begin(repeated)) {
                // Nothing to mark (an empty field, a password). After a
                // repeat the finger moving on types no letter.
                if (repeated)
                    keyboard.cancelTouchPoint(_pointId)
                _pointId = -1
                _hint(false)
                return
            }
            _dragging = true
            holdHint.stop()
            _hint(false)
            keyboard.cancelTouchPoint(_pointId)   // releases the key without deleting
            key.pressed = true                    // still held: keep it lit
        }
        var steps = left < _startDistance ? 0 : 1 + Math.floor((left - _startDistance) / _stepDistance)
        var marked = _drag.mark(steps)
        if (marked < 0) {
            _stop()   // the handler ended it (another key, a reset)
            return
        }
        if (marked !== _marked) {
            _marked = marked
            tickEffect.play()
        }
    }

    function _released(points) {
        if (_pointId !== -1 && _find(points))
            _stop()
    }

    function _stop() {
        holdHint.stop()
        _hint(false)
        var dragging = _dragging
        _pointId = -1
        _dragging = false
        _marked = 0
        if (!dragging)
            return
        key.pressed = false
        try {
            _drag.end()
        } catch (e) {
            console.warn("parrotfish: " + e)
        }
    }
}
