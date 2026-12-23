// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

// Parrotfish's handler for the Chinese pinyin layout: the letters go to
// CompositionEngine (the helper parrotfish-cjk), the field shows the
// reading as preedit, the bar its candidates; Space takes the first,
// Return the letters as typed. Password, e-mail and URL fields get the
// letters as they are.
import QtQuick 2.6
import com.meego.maliitquick 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.Background 1.0 as SilicaBackground
import Nemo.Configuration 1.0
import com.jolla.keyboard 1.0
import Parrotfish.Keyboard 1.0

InputHandler {
    id: inputHandler

    // Chinese is composed in web fields with autocomplete off too; the
    // layout gives fields where only Latin belongs to its plain handler
    // (handlerchoice.js).
    readonly property bool composesWithoutPrediction: true

    // The preedit the app shows ("" none).
    property string _shownPreedit: ""
    // A reset is clearing the state: the app drops the preedit itself.
    property bool _resetting: false
    // The candidate grid is open (only while letters are pending).
    property bool gridOpen: false
    property double _ownChangeTime: 0

    CompositionEngine {
        id: engine
        // "privacy" (undos only): Chinese has no corrections to undo, so nothing.
        learning: learningConfig.value === "on" && !MInputMethodQuick.extensions.parrotfishNoLearning
        onCommit: {
            engine.log("commit, length " + text.length)
            inputHandler._ownChangeTime = Clock.now()
            MInputMethodQuick.sendCommit(text)
            inputHandler._shownPreedit = ""
        }
        onStateChanged: {
            if (!engine.composing)
                inputHandler.gridOpen = false
            inputHandler._showPreedit()
        }
    }

    Loader {
        active: inputHandler.gridOpen
        sourceComponent: Component {
            CandidateGrid {
                // keyboard, not parent: parent is gone first when the grid closes.
                parent: keyboard
                // Under the bar (currentLayoutHeight includes it), down to the bottom.
                y: keyboard.height - keyboard.currentLayoutHeight
                   + (keyboard.layout && keyboard.layout.useTopItem === true ? Theme.itemSizeSmall : 0)
                z: 100
                width: keyboard.width
                height: keyboard.height - y
                columns: keyboard.portraitMode ? 5 : 8
                model: engine
                // The split's middle bar, with the grid's button, is under it.
                closeRowHeight: keyboard.layout && keyboard.layout.splitActive ? geometry.keyHeightLandscape : 0
                closeButtonWidth: geometry.middleBarWidth
                color: "transparent"
                onPicked: inputHandler.select("", index)
                onCloseRequested: inputHandler.gridOpen = false

                // The layout's own background (KeyboardBase's).
                SilicaBackground.KeyboardBackground {
                    z: -1
                    anchors.fill: parent
                    transformItem: keyboard
                }
            }
        }
    }

    ConfigurationValue {
        id: learningConfig
        key: "/apps/parrotfish-keyboard/learning"   // on, privacy, off
        defaultValue: "on"
    }

    // Stamps the settings set: after a download or deletion of data, and
    // after clearing learned data.
    ConfigurationValue {
        key: "/apps/parrotfish-keyboard/dictionaries-changed"
        defaultValue: ""
        onValueChanged: engine.dataChanged()
    }
    ConfigurationValue {
        key: "/apps/parrotfish-keyboard/learning-changed"
        defaultValue: ""
        onValueChanged: engine.reloadLearning()
    }

    Connections {
        target: MInputMethodQuick
        // Every handler hears the field: only the active one logs and checks.
        onFocusTargetChanged: {
            if (!inputHandler.active)
                return
            engine.log("focus target, active editor " + activeEditor)
            if (activeEditor)
                takeBackCheck.restart()
        }
        // Shown again (the handler stays active): the field may not report again.
        onActiveChanged: {
            if (!inputHandler.active)
                return
            engine.log("keyboard shown " + MInputMethodQuick.active)
            if (MInputMethodQuick.active)
                takeBackCheck.restart()
        }
        onInputMethodReset: {
            if (inputHandler.active)
                engine.log("input method reset")
        }
        onSurroundingTextChanged: {
            if (!inputHandler.active)
                return
            engine.log("app text, length " + MInputMethodQuick.surroundingText.length
                       + ", cursor " + MInputMethodQuick.cursorPosition)
            inputHandler.deleteDrag.fieldReported(FieldText.before(MInputMethodQuick))
            takeBackCheck.restart()
        }
        onCursorPositionChanged: {
            if (!inputHandler.active)
                return
            engine.log("app cursor " + MInputMethodQuick.cursorPosition)
            inputHandler.deleteDrag.fieldReported(FieldText.before(MInputMethodQuick))
            takeBackCheck.restart()
        }
    }

    Timer {
        id: takeBackCheck
        interval: 400
        onTriggered: {
            try {
                inputHandler._takeBackAtCursor()
            } catch (e) {
                console.warn("parrotfish: " + e)
            }
        }
    }

    function _isPinyinLetter(c) {
        return c.length === 1 && c >= "a" && c <= "z"
    }

    function _noTakeBackReason() {
        if (!active)
            return "inactive"
        if (engine.composing)
            return "composing"
        if (engine.problem !== "")
            return "problem"
        if (Clock.now() - _ownChangeTime < 500)
            return "own change"
        if (deleteDrag.dragging)
            return "drag"
        if (_cursorSliding)
            return "slide"
        if (!MInputMethodQuick.surroundingTextValid)
            return "no text"
        if (MInputMethodQuick.hasSelection)
            return "selection"
        if (keyboard.layout && keyboard.layout.emojiView === true)
            return "emoji"
        return ""
    }

    // Pinyin letters right before the cursor, with no letter right before or
    // after them, else "".
    function _pinyinBeforeCursor(text, cursor) {
        var pos = cursor
        while (pos > 0 && cursor - pos < 40 && _isPinyinLetter(text.charAt(pos - 1)))
            --pos
        if (pos === cursor || /[A-Za-z']/.test(text.charAt(pos - 1)) || /[A-Za-z]/.test(text.charAt(cursor)))
            return ""
        return text.substring(pos, cursor)
    }

    // As the Latin handler takes a word back: the letters become pinyin again.
    function _takeBackAtCursor() {
        var text = MInputMethodQuick.surroundingText
        var cursor = MInputMethodQuick.cursorPosition
        var why = _noTakeBackReason()
        var letters = why === "" ? _pinyinBeforeCursor(text, cursor) : ""
        if (letters === "") {
            engine.log("no take back: " + (why || "no pinyin at the cursor") + ", field " + text.length
                       + ", cursor " + cursor)
            return
        }
        engine.log("take back: " + letters.length + " letters, field " + text.length + ", cursor " + cursor)
        // The engine's preedit is these letters too: _showPreedit sends nothing more.
        MInputMethodQuick.sendPreedit(letters, undefined, -letters.length, letters.length)
        _shownPreedit = letters
        _ownChangeTime = Clock.now()
        engine.typeText(letters)
    }

    onActiveChanged: {
        try {
            engine.log("handler active " + active + ", composing " + engine.composing)
            gridOpen = false
            _cursorSliding = false
            if (active) {
                engine.prepare()
                takeBackCheck.restart()
            } else if (engine.composing) {
                engine.commitRaw("")
            } else {
                engine.clearPredictions()
            }
            _updateEnter()
        } catch (e) {
            console.warn("parrotfish: " + e)
        }
    }

    // Enter shows 输入 while letters wait (Jolla's EnterKey reads this).
    function _updateEnter() {
        if (typeof keyboard === "undefined")
            return
        var composing = active && engine.composing
        if (keyboard.chineseOverrideForEnter !== composing)
            keyboard.chineseOverrideForEnter = composing
    }

    function _hidePreedit() {
        MInputMethodQuick.sendPreedit("")
        _shownPreedit = ""
    }

    // Only when it changed: some Android apps reset the input method on a
    // preedit sent again. Without the syllables' spaces: a tap elsewhere
    // makes the app commit the preedit as shown, and the letters must stay
    // one word (taken back whole).
    function _showPreedit() {
        _updateEnter()
        var shown = engine.preedit.replace(/ /g, "")
        if (_resetting || shown === _shownPreedit)
            return
        engine.log("preedit, length " + shown.length)
        _ownChangeTime = Clock.now()
        MInputMethodQuick.sendPreedit(shown)
        _shownPreedit = shown
    }


    function _handleKey() {
        var key = pressedKey
        if (keyboard.layout && keyboard.layout.emojiView === true && key.text !== ""
                && (key.keyType === KeyType.CharacterKey || key.keyType === KeyType.PopupKey)
                && typeof keyboard.layout.emojiUsed === "function")
            keyboard.layout.emojiUsed(key.text)
        if (engine.debug)
            engine.log("key: problem '" + engine.problem + "'")
        if (engine.problem !== "") {
            if (engine.composing)
                engine.commitRaw("")
            return false
        }
        if (key.key === Qt.Key_Backspace) {
            if (!engine.composing) {
                engine.forgetContext()   // the app deletes: what's before the cursor changed
                return false
            }
            engine.backspace()
            return true
        }
        if (key.key === Qt.Key_Return) {
            if (!engine.composing)
                return false
            engine.commitRaw("")
            return true
        }
        if (key.key === Qt.Key_Space) {
            if (!engine.composing)
                return false
            engine.selectFirst("")
            return true
        }
        var text = key.text
        if (_isPinyinLetter(text)) {
            engine.typeText(text)
            return true
        }
        if (text.length > 0 && engine.composing) {
            engine.selectFirst(text)
            return true
        }
        engine.clearPredictions()
        return false
    }

    // A drag from Backspace (layouts/parrotfish/BackspaceDrag.qml): the
    // composition first, then one character at a time (words in Latin text).
    property alias deleteDrag: deleteDrag
    // No pinyin data, or the helper failed ("" neither).
    readonly property string _problemHint: engine.problem === "" ? ""
            : engine.problem === "nodata" ? qsTr("Add Chinese in Settings")
                                          : qsTr("Chinese input failed: letters as typed")
    DeleteDrag {
        id: deleteDrag
        active: inputHandler.active
        onShowPending: shown ? inputHandler._showPreedit() : inputHandler._hidePreedit()
        onEnded: inputHandler._dragEnded(gone)
        onRestored: inputHandler._dragRestored(pending)
        onNote: engine.log(message)
    }

    // The slide on the spacebar (layouts/parrotfish/SpaceCursor.qml); not
    // during a composition, where Space picks.
    property bool _cursorSliding: false
    function canSlideCursor() {
        return active && !engine.composing
    }
    function cursorSlideBegin() {
        deleteDrag.stop()
        _cursorSliding = true
    }
    function cursorSlideEnd() {
        _cursorSliding = false
        takeBackCheck.restart()
    }

    // repeated: Backspace has repeated (DeleteDrag.begin's settle).
    function dragBegin(repeated) {
        if (!active || !FieldText.draggable(MInputMethodQuick))
            return false
        return deleteDrag.begin(FieldText.before(MInputMethodQuick), engine.composing ? _shownPreedit : "", repeated === true)
    }

    function _dragEnded(gone) {
        _ownChangeTime = Clock.now()
        if (engine.composing && gone.pending === "")
            engine.reset()   // hidden already: _showPreedit sends nothing
        engine.forgetContext()
    }

    // The bar's offer after a drag: the Han characters are back as text, the
    // pinyin of a deleted composition composes again.
    function _dragRestored(pending) {
        _ownChangeTime = Clock.now()
        engine.forgetContext()
        var parts = /^(.*?)([a-z']*)$/.exec(pending)   // the pinyin may hold the separator '
        if (parts[1] !== "")
            MInputMethodQuick.sendCommit(parts[1])
        if (parts[2] !== "")
            engine.typeText(parts[2])
    }

    // A script error here would leave Jolla's keyboard with a stuck touch
    // point: the key goes through instead.
    function handleKeyClick() {
        try {
            deleteDrag.stop()
            return _handleKey()
        } catch (e) {
            console.warn("parrotfish: " + e)
            return false
        }
    }

    function reset() {
        try {
            engine.log("handler reset, composing " + engine.composing)
            deleteDrag.stop(true)
            _resetting = true
            engine.reset()
            _resetting = false
            _shownPreedit = ""
        } catch (e) {
            _resetting = false
            console.warn("parrotfish: " + e)
        }
    }

    onSelect: {
        deleteDrag.stop()
        engine.select(index)
    }

    // The bar's paste button: after the letters pending, if any.
    onPaste: {
        deleteDrag.stop()
        _ownChangeTime = Clock.now()   // no take-back of the pasted text's end
        if (engine.composing) {
            engine.commitRaw(text)
        } else {
            engine.forgetContext()
            MInputMethodQuick.sendCommit(text)
        }
    }

    topItem: Component {
        TopItem {
            // Above the candidates (z), which are clipped at its edge.
            EmojiBarButton {
                id: emojiButton
                z: 1
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                layout: keyboard.layout
                allowed: !engine.composing
                onToggleRequested: keyboard.layout.emojiView = !keyboard.layout.emojiView
            }

            GridButton {
                id: gridButton
                z: 1
                anchors { right: emojiButton.left; top: parent.top; bottom: parent.bottom }
                visible: engine.composing && engine.candidateCount > 1
                width: visible ? height : 0
                open: inputHandler.gridOpen
                onClicked: inputHandler.gridOpen = !inputHandler.gridOpen
            }

            // A drag from Backspace, or the hint, over the candidates.
            DeleteBar {
                id: deleteBar
                anchors { left: parent.left; right: gridButton.left; top: parent.top; bottom: parent.bottom }
                z: 3
                drag: inputHandler.deleteDrag
            }

            // Letters are typed as they are.
            BarHint {
                anchors { left: parent.left; right: gridButton.left; top: parent.top; bottom: parent.bottom }
                visible: inputHandler._problemHint !== "" && candidateList.count === 0
                         && !deleteBar.covering
                warning: engine.problem !== "nodata"
                text: inputHandler._problemHint
            }

            HorizontalPredictionListView {
                id: candidateList

                header: ClipboardButton {
                    bubbleParent: candidateList.parent
                    onPasteRequested: candidateList.handler.paste(Clipboard.text)
                }

                anchors.fill: undefined
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: gridButton.left }
                visible: !deleteBar.covering
                clip: true
                handler: inputHandler
                model: engine
                delegate: PredictionDelegate { candidates: true; highlightFirst: engine.composing }

                onAtXEndChanged: if (atXEnd && count > 0) engine.fetchMore()

                Connections {
                    target: engine
                    onModelReset: candidateList.predictionsChanged()
                }
            }
        }
    }

    verticalItem: Component {
        MiddleColumn {
            layout: keyboard.layout

            DeleteColumn {
                id: deleteColumn
                anchors.fill: parent
                z: 3
                drag: inputHandler.deleteDrag
            }

            BarHint {
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: verticalGridButton.top }
                visible: inputHandler._problemHint !== "" && verticalList.count === 0
                         && !deleteColumn.covering
                stacked: true
                warning: engine.problem !== "nodata"
                text: inputHandler._problemHint
            }

            GridButton {
                id: verticalGridButton
                anchors.bottom: parent.bottom
                width: parent.width
                height: visible ? geometry.keyHeightLandscape : 0
                visible: !deleteColumn.covering && engine.composing && engine.candidateCount > 1
                onClicked: inputHandler.gridOpen = true
            }

            VerticalPredictionListView {
                id: verticalList

                header: ClipboardButton {
                    stacked: true
                    bubbleParent: verticalList.parent
                    onPasteRequested: verticalList.handler.paste(Clipboard.text)
                }

                anchors.fill: undefined
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: verticalGridButton.top }
                visible: !deleteColumn.covering
                handler: inputHandler
                model: engine
                delegate: PredictionColumnDelegate {
                    height: geometry.keyHeightLandscape
                    candidates: true
                    highlightFirst: engine.composing
                }

                onAtYEndChanged: if (atYEnd && count > 0) engine.fetchMore()

                Connections {
                    target: engine
                    onModelReset: verticalList.predictionsChanged()
                }
            }
        }
    }
}
