// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Slide on the spacebar to move the cursor (spacecursor.js has the
// numbers). How far the cursor may go: CursorRoom.qml. Not in Android apps:
// they ignore every cursor move a keyboard can send.
import QtQuick 2.6
import QtFeedback 5.0
import Sailfish.Silica 1.0
import com.meego.maliitquick 1.0
import Nemo.Configuration 1.0
import Parrotfish.Keyboard 1.0
import "spacecursor.js" as Slide

Item {
    id: spaceCursor

    property Item key: parent
    // The Parrotfish layout: its spacebar menu (voice) may hold the touch.
    property Item layout: null
    readonly property bool _repeatOn: _on(repeatConfig.value)

    // Characters closer together than this (ms) count as fast: one stronger
    // pulse, then quiet.
    readonly property int _fastInterval: 166

    property QtObject _handler: null   // the handler told of the slide
    property int _way: 0               // the way it last went: -1 or 1; 0 not yet
    // Finger movement not yet turned into characters; where and when the
    // finger was last seen; its smoothed speed.
    property real _pending: 0
    property real _lastX
    property double _lastTime: 0
    property real _speed: 0
    // Past an end (edge repeat): -1 or 1, else 0.
    property int _dir: 0
    property double _lastMove: 0
    property bool _fast: false
    // For the debug log.
    property int _sent: 0
    property int _refused: 0

    anchors.fill: parent

    function _on(value) {
        return value === true || value === "true"
    }

    ConfigurationValue {
        id: config
        key: "/apps/parrotfish-keyboard/space-cursor"   // false, true (experimental)
        defaultValue: false
    }
    ConfigurationValue {
        id: repeatConfig
        key: "/apps/parrotfish-keyboard/space-cursor-repeat"   // false, true
        defaultValue: false
    }

    // Cancelling the touch in Jolla's keyboard also stops its long press.
    KeyDrag {
        id: touch
        anchors.fill: parent
        listening: spaceCursor._on(config.value)
        key: spaceCursor.key
        ownMenuOpen: spaceCursor.layout !== null && spaceCursor.layout.spaceMenuOpen === true
        onPressed: spaceCursor._pressed(points)
        onMoved: spaceCursor._moved(touch.at(point))
        onStopped: spaceCursor._stopped(wasDrag)
    }

    Connections {
        target: touch.held ? MInputMethodQuick : null
        onFocusTargetChanged: touch.stop()
    }

    CursorRoom {
        id: room
        field: MInputMethodQuick
        onArrow: {
            ++spaceCursor._sent
            MInputMethodQuick.sendKey(way < 0 ? Qt.Key_Left : Qt.Key_Right, 0, "", Maliit.KeyClick)
        }
        onReady: spaceCursor._moveSteps()
        onNote: spaceCursor._log(message)
    }

    Timer {
        id: repeatTimer
        repeat: true
        onTriggered: spaceCursor._repeat()
    }

    ThemeEffect {
        id: tickEffect
        effect: ThemeEffect.PressWeak   // as Jolla's key presses
    }

    ThemeEffect {
        id: fastEffect
        effect: ThemeEffect.PressStrong
    }

    // The room an arrow takes at each end of the spacebar.
    readonly property real arrowRoom: _inset + arrowMetrics.advanceWidth
    readonly property real _inset: (keyboard.layout && keyboard.layout.keyGap !== undefined
                                    ? keyboard.layout.keyGap : Theme.paddingMedium) + Theme.paddingSmall
    TextMetrics {
        id: arrowMetrics
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeLarge
        font.bold: true
        text: "‹"
    }

    Repeater {
        model: [-1, 1]

        Label {
            readonly property bool repeating: spaceCursor._dir === modelData

            text: modelData < 0 ? "‹" : "›"
            x: modelData < 0 ? spaceCursor._inset : spaceCursor.width - spaceCursor._inset - width
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: Theme.fontSizeLarge
            font.bold: repeating
            color: repeating ? spaceCursor.key.palette.highlightColor : spaceCursor.key.palette.primaryColor
            opacity: !touch.held || spaceCursor._way === -modelData ? 0
                     : (repeating ? 1 : (spaceCursor._way === modelData ? 0.7 : 0.4))
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
    }

    function _allowed() {
        if (FieldText.android(MInputMethodQuick))
            return false
        var handler = keyboard.inputHandler
        return !handler || typeof handler.canSlideCursor !== "function" || handler.canSlideCursor()
    }

    function _pressed(points) {
        if (touch.held) {
            touch.stop()   // a second finger types: no slide goes on, or starts, under it
            return
        }
        if (!_allowed() || !touch.claimOnKey(points))
            return
        _lastX = touch.startX
        _lastTime = touch.pressTime
        _way = 0
        _lastMove = 0
    }

    function _moved(p) {
        var dx = p.x - touch.startX
        var now = Date.now()
        var moved = (p.x - _lastX) / touch.keyWidth
        if (!touch.dragging) {
            if (!_start(p, dx))
                return
            moved = 0
        } else {
            _speed = Slide.smoothSpeed(_speed, moved, now - _lastTime)
        }
        _lastX = p.x
        _lastTime = now
        if (_repeatOn && _edgeRepeat(p, dx))
            return
        _pending += moved / Slide.charDistance * Slide.gain(_speed)
        _moveSteps()
    }

    // The whole characters in _pending; those that must wait stay there, so
    // that moving back meanwhile cancels them.
    function _moveSteps() {
        var steps = Slide.whole(_pending)
        var way = steps < 0 ? -1 : 1
        while (steps !== 0 && _moveOne(way)) {
            steps -= way
            _pending -= way
        }
    }

    // Whether the slide has started (at `p`, `dx` from the touch's start).
    function _start(p, dx) {
        var distance = Slide.startDistance * touch.keyWidth
        if (touch.slipped(p, distance, Math.abs(dx))) {
            touch.stop()
            return false
        }
        if (Math.abs(dx) < distance || Math.abs(dx) < Math.abs(p.y - touch.startY))
            return false
        if (!_begin()) {
            touch.stop()
            return false
        }
        touch.start()
        _speed = 0
        _pending = dx < 0 ? -1 : 1   // the first character, however fast
        _moveSteps()
        return true
    }

    // Past an end, towards where the finger went, the cursor keeps moving at
    // the rate it came with. Whether the finger is past an end or just came
    // back from there.
    function _edgeRepeat(p, dx) {
        var dir = p.x < 0 && dx < 0 ? -1 : (p.x > width && dx > 0 ? 1 : 0)
        if (dir !== 0) {
            if (dir !== _dir) {
                _stopRepeat()
                _dir = dir
                repeatTimer.interval = Slide.edgeInterval(_speed)
                repeatTimer.start()
            }
            return true
        }
        if (_dir === 0)
            return false
        _stopRepeat()   // back on the spacebar: step by step again
        _pending = 0
        return true
    }

    function _begin() {
        if (!_allowed())
            return false
        var handler = keyboard.inputHandler
        _handler = handler && typeof handler.cursorSlideBegin === "function" ? handler : null
        _sent = 0
        _refused = 0
        if (_handler)
            _handler.cursorSlideBegin()
        room.begin()
        return true
    }

    // One character past an end, at the rate the finger came with.
    function _repeat() {
        _moveOne(_dir)
    }

    function _stopRepeat() {
        repeatTimer.stop()
        _dir = 0
    }

    // Whether the move is done with; false: it must wait (room.ready()).
    function _moveOne(dir) {
        _way = dir
        var result = room.move(dir)
        if (result === "moved")
            _haptics()
        else if (result === "end")
            ++_refused
        return result !== "wait"
    }

    // A tick per character; one stronger pulse where they come fast.
    function _haptics() {
        var now = Date.now()
        var fast = now - _lastMove < _fastInterval
        if (!fast)
            tickEffect.play()
        else if (!_fast)
            fastEffect.play()
        _fast = fast
        _lastMove = now
    }

    // Through the handler's engine, which logs only with the debug file.
    function _log(message) {
        var handler = keyboard.inputHandler
        if (handler && handler.engine && typeof handler.engine.log === "function")
            handler.engine.log("space cursor: " + message)
    }

    function _stopped(wasDrag) {
        _stopRepeat()
        room.stop()
        _fast = false
        if (!wasDrag)
            return
        _log(_sent + " moves sent, " + _refused + " refused at an end of the text")
        var handler = _handler
        _handler = null
        if (handler && typeof handler.cursorSlideEnd === "function") {
            try {
                handler.cursorSlideEnd()
            } catch (e) {
                console.warn("parrotfish: " + e)
            }
        }
    }
}
