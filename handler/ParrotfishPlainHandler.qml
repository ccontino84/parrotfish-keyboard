// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND LGPL-2.1-or-later
//
// The Parrotfish layouts' plain handler (handlerchoice.js picks it): Jolla's
// PasteInputHandler.qml (jolla-keyboard 0.10.4, Jolla Ltd., BSD-3-Clause),
// which 5.2 doesn't export, plus the emoji button and our paste button. No
// recent emoji: most of these fields ask not to be stored (shown passwords,
// autocomplete off).
// Swipe typing where the field allows it (search fields, address bars):
// the word goes straight in, its others fill the bar until the next key.
import QtQuick 2.6
import com.meego.maliitquick 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as SilicaPrivate
import com.jolla.keyboard 1.0
import Parrotfish.Keyboard 1.0

InputHandler {
    id: plain

    readonly property var _own: keyboard.layout && keyboard.layout.ownHandler ? keyboard.layout.ownHandler : null
    // SwipeTyping.qml reads letters and logs with it.
    readonly property var engine: _own ? _own.engine : null
    // The last swiped word while it is just before the cursor, and the others.
    property string _swiped: ""
    property var _others: []

    SilicaPrivate.StringListModel {
        id: suggestionModel

        propertyName: "text"
        strings: plain._others.length > 0 ? plain._others
                                          : MInputMethodQuick.extensions.autoFillSuggestions || []
    }

    function canSwipe() {
        return keyboard.layout && keyboard.layout.swipeAllowed === true && _own !== null
                && typeof _own.swipeWords === "function"
    }

    // `path` as for ParrotfishHandler.swipeWord().
    function swipeWord(path, doubles) {
        var before = FieldText.before(MInputMethodQuick)
        var last = before.slice(-1)
        var url = MInputMethodQuick.contentType === Maliit.UrlContentType
        var space = last !== "" && (engine.isLetter(last) || /[0-9,;!?)\]]/.test(last) || (last === "." && !url))
                ? " " : ""
        var capitals = keyboard.shiftState === ShiftState.LockedShift ? 2 : keyboard.isShifted ? 1 : 0
        var words = _own.swipeWords(path, capitals, before + space, doubles)
        if (words.length === 0)
            return
        MInputMethodQuick.sendCommit(space + words[0])
        if (capitals === 1)
            keyboard.shiftState = ShiftState.NoShift
        _swiped = words[0]
        _others = words.slice(1)
    }

    function _clearSwipe() {
        _swiped = ""
        if (_others.length > 0)
            _others = []
    }

    Connections {
        target: MInputMethodQuick
        onFocusTargetChanged: plain._clearSwipe()
    }

    signal keyClicked()

    // Held by the layout, not parented to Jolla's canvas: its palette (the
    // app's colours) is read from there.
    function formatText(text) {
        var colour = typeof canvas !== "undefined" ? canvas.palette.highlightColor : palette.highlightColor
        return Theme.highlightText(text, MInputMethodQuick.surroundingText, colour)
    }

    function handleKeyClick() {
        _clearSwipe()
        keyboard.expandedPaste = false
        keyClicked()
        if (pressedKey && pressedKey.key === Qt.Key_Backspace && !MInputMethodQuick.hiddenText
                && FieldText.androidEmpty(MInputMethodQuick)) {
            // App Support drops a Backspace key there; a deleting commit gets through.
            MInputMethodQuick.sendCommit("", -1, 1)
            return true
        }
        return false
    }

    onSelect: {
        if (_others.length > 0) {
            // Another word for the swiped one, if the field still ends with it.
            if (_swiped !== "" && FieldText.before(MInputMethodQuick).slice(-_swiped.length) === _swiped)
                MInputMethodQuick.sendCommit(text, -_swiped.length, _swiped.length)
            _clearSwipe()
            return
        }
        MInputMethodQuick.sendCommit(text, -MInputMethodQuick.cursorPosition,
                                     MInputMethodQuick.surroundingText.length)
    }
    // We're using an unused key modifier flag as a back channel.
    onRemove: MInputMethodQuick.sendKey(Qt.Key_Delete, 0x80000000, text)
    onPaste: {
        if (keyboard.pasteEnabled)
            MInputMethodQuick.sendCommit(Clipboard.text)
    }

    topItem: Component {
        TopItem {
            EmojiBarButton {
                id: emojiButton
                z: 1
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                layout: keyboard.layout
                onToggleRequested: keyboard.layout.emojiView = !keyboard.layout.emojiView
            }

            HorizontalPredictionListView {
                id: horizontalList

                header: ClipboardButton {
                    bubbleParent: horizontalList.parent
                    onPasteRequested: horizontalList.handler.paste(Clipboard.text)
                }

                anchors.fill: undefined
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: emojiButton.left }
                clip: true
                handler: plain
                model: suggestionModel
                canRemove: plain._others.length === 0 && !!MInputMethodQuick.extensions.autoFillCanRemove
                Connections {
                    target: suggestionModel
                    onStringsChanged: horizontalList.showRemoveButton = false
                }
                Connections {
                    target: plain
                    onKeyClicked: horizontalList.showRemoveButton = false
                }
            }
        }
    }

    // The landscape split's middle bar: its emoji key is in the third row.
    verticalItem: Component {
        MiddleColumn {
            layout: keyboard.layout

            VerticalPredictionListView {
                id: verticalList

                header: ClipboardButton {
                    stacked: true
                    bubbleParent: verticalList.parent
                    onPasteRequested: verticalList.handler.paste(Clipboard.text)
                }

                handler: plain
                model: suggestionModel
                canRemove: plain._others.length === 0 && !!MInputMethodQuick.extensions.autoFillCanRemove
                Connections {
                    target: suggestionModel
                    onStringsChanged: verticalList.showRemoveButton = false
                }
                Connections {
                    target: plain
                    onKeyClicked: verticalList.showRemoveButton = false
                }
            }
        }
    }
}
