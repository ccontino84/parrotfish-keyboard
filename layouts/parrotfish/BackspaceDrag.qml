// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Drag from Backspace to delete words (DeleteDrag).
import QtQuick 2.6
import QtFeedback 5.0
import com.meego.maliitquick 1.0
import Nemo.Configuration 1.0
import Parrotfish.Keyboard 1.0

Item {
    id: backspaceDrag

    property Item key: parent
    readonly property var _handler: keyboard.inputHandler

    // Distances in letter-key widths: the drag starts after half a key to
    // the left; every further step marks one more.
    readonly property real _startDistance: 0.5 * touch.keyWidth
    readonly property real _stepDistance: 0.8 * touch.keyWidth
    // Jolla's keyboard clicks on every key the finger moves onto: near the
    // key's left edge the drag starts sooner, while still on Backspace.
    readonly property real _edgeMargin: 0.05 * touch.keyWidth
    readonly property real _minStartDistance: 0.1 * touch.keyWidth
    // Jolla's Backspace repeats after 500 ms (a little earlier: to be safe).
    readonly property int _repeatDelay: 450

    // The handler's DeleteDrag, or ownDrag where the handler has none.
    property QtObject _drag: null
    property int _marked: 0

    anchors.fill: parent

    ConfigurationValue {
        id: config
        key: "/apps/parrotfish-keyboard/backspace-drag"   // true, false
        defaultValue: true
    }

    KeyDrag {
        id: touch
        anchors.fill: parent
        listening: config.value !== false && config.value !== "false"
        key: backspaceDrag.key
        onPressed: backspaceDrag._pressed(points)
        onMoved: backspaceDrag._moved(touch.at(point))
        onStopped: backspaceDrag._stopped(wasDrag)
    }

    DeleteDrag {
        id: ownDrag
    }

    Connections {
        target: backspaceDrag._drag === ownDrag ? MInputMethodQuick : null
        onSurroundingTextChanged: ownDrag.fieldReported(FieldText.before(MInputMethodQuick))
        onCursorPositionChanged: ownDrag.fieldReported(FieldText.before(MInputMethodQuick))
    }

    function _begin(repeated) {
        if (!_handler)
            return false
        if (typeof _handler.dragBegin === "function") {
            _drag = _handler.deleteDrag
            return _handler.dragBegin(repeated)
        }
        if (!FieldText.draggable(MInputMethodQuick) || (_handler.preedit !== undefined && _handler.preedit !== ""))
            return false
        _drag = ownDrag
        return ownDrag.begin(FieldText.before(MInputMethodQuick), "", repeated)
    }

    // The bar's hint while Backspace is held, once it repeats.
    Timer {
        id: holdHint
        interval: backspaceDrag._repeatDelay
        onTriggered: {
            if (touch.held && !touch.dragging)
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

    function _pressed(points) {
        ownDrag.abandon()   // another key: the field is no longer the drag's
        if (touch.held || !touch.claimOnKey(points))
            return
        holdHint.restart()
        _marked = 0
    }

    function _moved(p) {
        var left = touch.startX - p.x
        if (!touch.dragging && !_start(p, left))
            return
        var steps = left < _startDistance ? 0 : 1 + Math.floor((left - _startDistance) / _stepDistance)
        var marked = _drag.mark(steps)
        if (marked < 0) {
            touch.stop()   // the handler ended it (another key, a reset)
            return
        }
        if (marked !== _marked) {
            _marked = marked
            tickEffect.play()
        }
    }

    // Whether the drag has started (at `p`, `left` of the touch's start).
    function _start(p, left) {
        if (touch.slipped(p, _startDistance, left)) {
            touch.stop()
            return false
        }
        var startAt = Math.min(_startDistance, Math.max(_minStartDistance, touch.startX - _edgeMargin))
        if ((left < startAt && p.x >= 0) || left < Math.abs(p.y - touch.startY))
            return false
        var repeated = Date.now() - touch.pressTime >= _repeatDelay
        if (!_begin(repeated)) {
            // Nothing to mark (an empty field, a password). After a
            // repeat the finger moving on types no letter.
            if (repeated)
                touch.cancelKey()
            touch.stop()
            return false
        }
        holdHint.stop()
        _hint(false)
        touch.start()
        return true
    }

    function _stopped(wasDrag) {
        holdHint.stop()
        _hint(false)
        if (!wasDrag)
            return
        try {
            _drag.end()
        } catch (e) {
            console.warn("parrotfish: " + e)
        }
    }
}
