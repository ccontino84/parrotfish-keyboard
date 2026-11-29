// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Our additions to Jolla's long-press menu (the Popper): the arrows to a
// key's other letters (› and ‹, after `dwell` ms), the key's own letter in
// its place (_fixOrder), picked(sign) for the sticky key, our long-press
// `delay` on our keys (Jolla's 500 ms on its layouts' keys), and the start
// on an accent while the finger holds still (layout.accentFirst,
// _startOnAccent).
//
// The Popper isn't an exported type: it is found among the keyboard's
// children (two levels deep). Its cells are a ListModel ({labelText,
// inputText}), swapped here; release() types the active cell through a key
// of its own (PopupKey), passed to the input handler.
import QtQuick 2.6
import Sailfish.Silica 1.0
import com.jolla.keyboard 1.0
import "arrangements.js" as Arrangements

Item {
    id: menu

    property Item keyboardItem   // Jolla's keyboard (KeyboardBase)
    property Item layout         // the layout: only its keys are changed
    property int delay: 500
    property int dwell: Math.round(delay * 0.8)
    // How far the finger can move while holding still: sideways (fingers
    // roll more that way) and up or down.
    property real stillX: geometry.accentPopperCellWidth / 2
    property real stillY: Theme.paddingMedium
    signal picked(string sign)

    property Item _popper: null
    property Item _popupKey: null
    property Item _row: null       // the Popper's row of cells
    property var _cells: null      // the Popper's ListModel
    property var _expandTimer: null
    // Jolla's touch areas (MultiPointTouchArea, MouseArea): finger moves.
    property Item _touchArea: null
    property Item _mouseArea: null
    property var _point: null      // the finger's last place: {id, x, y}
    // While the other letters show: the menu's cells and the Popper's place.
    property var _saved: null
    // A switch was made: none until the finger leaves the arrow.
    property bool _switched: false
    // Started on an accent, while the finger holds still: {cell, accent
    // (cells), text (the first cell's), first and shown (their items), at
    // (the finger's place then, or null)}.
    property var _start: null

    onKeyboardItemChanged: _find()
    Component.onCompleted: _find()
    Component.onDestruction: if (_expandTimer) _expandTimer.interval = 500

    function _find() {
        _popper = _findPopper(keyboardItem, 0)
        _popupKey = null
        _row = null
        _cells = null
        _expandTimer = null
        _touchArea = null
        _mouseArea = null
        var own = keyboardItem ? keyboardItem.children : []
        for (var j = 0; j < own.length; ++j) {
            if (own[j].touchPoints !== undefined && own[j].minimumTouchPoints !== undefined)
                _touchArea = own[j]
            else if (own[j].pressedButtons !== undefined && own[j].hoverEnabled !== undefined
                     && own[j].anchors.fill === keyboardItem)
                _mouseArea = own[j]
        }
        if (!_popper)
            return
        var children = _popper.children
        for (var i = 0; i < children.length; ++i) {
            var c = children[i]
            if (c.keyType === KeyType.PopupKey)
                _popupKey = c
            else if (c.spacing !== undefined && c.layoutDirection !== undefined)
                _row = c
        }
        for (i = 0; i < _popper.resources.length; ++i) {
            var r = _popper.resources[i]
            if (r && typeof r.move === "function" && r.count !== undefined)
                _cells = r
            else if (r && r.interval !== undefined && r.triggeredOnStart !== undefined)
                _expandTimer = r
        }
    }

    function _findPopper(item, depth) {
        var children = item ? item.children : null
        if (!children || depth > 2)
            return null
        for (var i = 0; i < children.length; ++i) {
            var c = children[i]
            if (c.target !== undefined && typeof c.release === "function"
                    && typeof c.setActiveCell === "function")
                return c
        }
        for (i = 0; i < children.length; ++i) {
            var found = _findPopper(children[i], depth + 1)
            if (found)
                return found
        }
        return null
    }

    function _inLayout(item) {
        for (; item; item = item.parent)
            if (item === layout)
                return true
        return false
    }

    // A key of any Parrotfish layout: each one's menu then sets the same delay.
    function _ours(item) {
        for (; item; item = item.parent)
            if (item.longPressDelay !== undefined && item.accentLetters !== undefined)
                return true
        return false
    }

    // The arrow in cell `i` (Arrangements.more or back), or "".
    function _arrowAt(i) {
        if (!_cells || i < 0 || i >= _cells.count)
            return ""
        var c = _cells.get(i).labelText
        return c === Arrangements.more || c === Arrangements.back ? c : ""
    }

    function _watchArrow() {
        var onArrow = _popper.expanded && _arrowAt(_popper.activeCell) !== ""
        if (!onArrow)
            _switched = false
        if (onArrow && !_switched)
            dwellTimer.restart()
        else
            dwellTimer.stop()
    }

    Timer {
        id: dwellTimer
        interval: menu.dwell
        onTriggered: menu._switch()
    }

    function _fill(cells) {
        _cells.clear()
        for (var i = 0; i < cells.length; ++i)
            _cells.append(typeof cells[i] === "string" ? {"labelText": cells[i], "inputText": cells[i]} : cells[i])
    }

    function _switch() {
        var popper = _popper
        var key = popper.target
        var arrow = _arrowAt(popper.activeCell)
        if (!popper.expanded || arrow === "" || !key || typeof key.moreAccents !== "string" || !_inLayout(key))
            return
        var cell = geometry.accentPopperCellWidth
        var margin = geometry.accentPopperMargin
        // The middle of the arrow's cell, where the finger is.
        var fingerX = popper.x + margin + (popper.activeCell + 0.5) * cell
        if (arrow === Arrangements.more) {
            var saved = []
            for (var i = 0; i < _cells.count; ++i)
                saved.push({"labelText": _cells.get(i).labelText, "inputText": _cells.get(i).inputText})
            _saved = {"cells": saved, "width": popper.expandedWidth, "x": popper.expandedX,
                      "initial": popper.initialActiveCell}
            var letters = (keyboardItem.isShifted ? key.moreAccentsShifted : key.moreAccents).split("")
            // ‹ where › was, the letters on its left, or first if they don't fit.
            var first = fingerX - (letters.length + 0.5) * cell - margin < geometry.popperMargin
            var at = first ? 0 : letters.length
            letters.splice(at, 0, Arrangements.back)
            _fill(letters)
            popper.expandedWidth = letters.length * cell + 2 * margin
            popper.expandedX = fingerX - (at + 0.5) * cell - margin
            popper.initialActiveCell = 1   // the expanded state places the Popper at expandedX
        } else if (_saved) {
            _fill(_saved.cells)
            popper.expandedWidth = _saved.width
            popper.expandedX = _saved.x
            popper.initialActiveCell = _saved.initial
            _saved = null
        } else {
            return
        }
        // The arrow if still under the finger, else nothing until it moves.
        var under = Math.floor((fingerX - popper.x - margin) / cell)
        _switched = true
        popper.activeCell = _arrowAt(under) !== "" ? under : -1
        _drawArrows(popper)
        _feedback()
    }

    // As the Popper's on a new active cell.
    function _feedback() {
        if (typeof SampleCache !== "undefined")
            SampleCache.play("/usr/share/sounds/jolla-ambient/stereo/keyboard_letter.wav")
        if (typeof buttonPressEffect !== "undefined")
            buttonPressEffect.play()
    }

    Connections {
        target: menu._popper
        onTargetChanged: {
            // A running timer restarts with a new interval.
            if (menu._expandTimer)
                menu._expandTimer.interval = menu._ours(menu._popper.target) ? menu.delay : 500
            dwellTimer.stop()
            menu._saved = null
            menu._switched = false
            menu._start = null   // its cells are gone
            menu._fixOrder()
        }
        onExpandedChanged: {
            if (menu._popper.expanded) {
                menu._drawArrows(menu._popper)
                menu._startOnAccent()
            }
            menu._watchArrow()
        }
        onActiveCellChanged: {
            if (menu._start && menu._popper.activeCell !== menu._start.cell)
                menu._endStart()
            menu._watchArrow()
        }
    }

    // Connected after Jolla's handlers: a move to another cell has ended the
    // start already.
    Connections {
        target: menu._touchArea
        onPressed: menu._touched(touchPoints)
        onUpdated: menu._touched(touchPoints)
    }

    Connections {
        target: menu._mouseArea
        onPressed: menu._moved(1, mouse.x, mouse.y)
        onPositionChanged: menu._moved(1, mouse.x, mouse.y)
    }

    function _touched(points) {
        for (var i = 0; i < points.length; ++i)
            _moved(points[i].pointId, points[i].x, points[i].y)
    }

    // A move ends the start: the cell under the finger is active again.
    function _moved(id, x, y) {
        _point = {"id": id, "x": x, "y": y}
        var s = _start
        if (!s)
            return
        if (!s.at) {
            s.at = _point
            return
        }
        var dx = (x - s.at.x) / stillX, dy = (y - s.at.y) / stillY
        if (id !== s.at.id || dx * dx + dy * dy <= 1)
            return
        _endStart()
        if (_popper && _popper.activeCell === s.cell)
            _feedback()
    }

    Connections {
        target: menu._popupKey
        onTextChanged: {
            var text = menu._popupKey.text
            if (text === Arrangements.more || text === Arrangements.back) {
                menu._popupKey.text = ""   // a key without text types nothing (ours and Jolla's handler)
                return
            }
            var key = menu._popper ? menu._popper.target : null
            if (key && key.sticky === true && text !== "")
                menu.picked(text)
        }
    }

    // Popper.qml's setup() counts half the key's width twice: on keys wider
    // than two cells the key's letter lands a cell off and the menu's order
    // changes. Puts it back; runs after setup().
    function _fixOrder() {
        var popper = _popper
        var key = popper ? popper.target : null
        if (!key || !popper.hasAccents || !_inLayout(key) || !_cells)
            return
        var text = keyboardItem.isShifted ? key.accentsShifted : key.accents
        if (_cells.count !== text.length || (keyboardItem.inSymView || keyboardItem.inSymView2))
            return   // combining characters, or a symbol view: as it is
        var want = text.indexOf(key.text)
        if (want < 0)
            want = Math.floor(_cells.count / 2)
        var have = popper.activeCell
        if (have === want || have < 0 || have >= _cells.count)
            return
        _cells.move(have, want, 1)
        popper.activeCell = want
        popper.initialActiveCell = want
        // The row as setup() places it for the active cell (before expanding).
        if (_row)
            _row.x = popper.radius - want * geometry.accentPopperCellWidth
                     + Math.floor((popper.width - 2 * popper.radius - geometry.accentPopperCellWidth) * .5)
    }

    // The Popper's cell item showing `text`.
    function _cellItem(text) {
        var children = _row ? _row.children : []
        for (var i = 0; i < children.length; ++i)
            if (children[i].character === text && children[i].active !== undefined)
                return children[i]
        return null
    }

    // The cells stay as they are: the accent shows as the active one, and
    // the finger's cell types it until the finger moves.
    function _startOnAccent() {
        var popper = _popper
        var key = popper.target
        if (!layout.accentFirst || !key || typeof key.moreAccents !== "string" || key.sticky === true
                || !_inLayout(key) || keyboardItem.inSymView || keyboardItem.inSymView2 || !_cells)
            return
        var at = Arrangements.startAccent(key.accents, key.caption, layout.startLetters)
        var text = keyboardItem.isShifted ? key.accentsShifted : key.accents
        if (at < 0 || text.length !== key.accents.length)
            return
        var letter = text.charAt(at)
        var cell = popper.activeCell, accent = -1
        for (var i = 0; i < _cells.count; ++i)
            if (_cells.get(i).labelText === letter)
                accent = i
        if (cell < 0 || cell >= _cells.count || accent < 0 || accent === cell)
            return
        var first = _cellItem(_cells.get(cell).labelText), shown = _cellItem(letter)
        if (!first || !shown)
            return
        _start = {"cell": cell, "accent": accent, "text": _cells.get(cell).inputText, "first": first, "shown": shown,
                  "at": _point}
        _cells.setProperty(cell, "inputText", letter)
        first.active = false
        shown.active = true
    }

    function _endStart() {
        var s = _start
        if (!s)
            return
        _start = null
        if (_cells && s.cell < _cells.count)
            _cells.setProperty(s.cell, "inputText", s.text)
        s.first.active = Qt.binding(function() { return menu._popper.activeCell === s.cell })
        s.shown.active = Qt.binding(function() { return menu._popper.activeCell === s.accent })
    }

    // The arrows' cells show a MoreArrow (cells are made anew every time).
    function _drawArrows(item) {
        var children = item.children
        for (var i = 0; i < children.length; ++i) {
            var cell = children[i]
            if ((cell.character === Arrangements.more || cell.character === Arrangements.back)
                    && cell.textVisible !== undefined) {
                cell.textVisible = false
                arrowComponent.createObject(cell, {"cell": cell,
                                                   "direction": cell.character === Arrangements.back ? -1 : 1})
            } else if (cell.character === undefined) {
                _drawArrows(cell)
            }
        }
    }

    Component {
        id: arrowComponent
        MoreArrow {
            property Item cell
            active: cell !== null && cell.active
        }
    }
}
