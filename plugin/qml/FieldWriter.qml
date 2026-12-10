// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// How the word being typed reaches the field: a preedit, or plain text for a
// word already in an Android app's field (it applies replacing preedits late
// and redraws the word). Every change is one message: per letter is slow there.
import QtQuick 2.6
import com.meego.maliitquick 1.0

QtObject {
    // The word being typed is plain text in the field (_shown).
    property bool _plain: false
    property string _shown: ""
    // Its longest state since letters were last added: a late report may show it.
    property string _longest: ""

    // The word being typed; its first `replaced` letters are in the field
    // already (a word taken back).
    function show(text, replaced) {
        if (_plain) {
            _update(text)
            if (text === "")
                reset()
        } else if (replaced > 0) {
            MInputMethodQuick.sendPreedit(text, undefined, -replaced, replaced)
        } else {
            MInputMethodQuick.sendPreedit(text)
        }
    }

    // `text` in place of the word being typed, which ends, and of `before`,
    // the text right before it (optional); spaceAfter: it ends with a space
    // that replaces the one after the cursor.
    function commitWord(text, spaceAfter, before) {
        if (_plain) {
            if (before)
                replace(before + _shown, text, spaceAfter)
            else
                _update(text, spaceAfter)
        } else if (before) {
            // Some Android apps ignore a commit's replacement while a preedit is shown.
            MInputMethodQuick.sendPreedit("")
            replace(before, text, spaceAfter)
        } else {
            _commit(text, spaceAfter)
        }
        reset()
    }

    // `text` in place of the `old` text right before the cursor (spaceAfter:
    // and of the space after it). Backspace events where a replacing commit
    // may not work: a field that doesn't report its text, and an empty
    // commit (Android apps drop those).
    function replace(old, text, spaceAfter) {
        if (MInputMethodQuick.surroundingTextValid && text !== "") {
            MInputMethodQuick.sendCommit(text, -old.length, old.length + (spaceAfter ? 1 : 0))
            return
        }
        var codePoints = old.replace(/[\uDC00-\uDFFF]/g, "").length   // one Backspace each
        for (var n = 0; n < codePoints; ++n)
            MInputMethodQuick.sendKey(Qt.Key_Backspace, 0, "\b", Maliit.KeyClick)
        _commit(text, spaceAfter)
    }

    function _commit(text, spaceAfter) {
        if (spaceAfter)
            MInputMethodQuick.sendCommit(text, 0, 1)
        else
            MInputMethodQuick.sendCommit(text)
    }

    function _update(text, spaceAfter) {
        if (text.substring(0, _shown.length) === _shown) {
            if (text.length > _shown.length)
                _commit(text.substring(_shown.length), spaceAfter)   // letters added
        } else if (_shown.substring(0, text.length) === text && _shown.length - text.length === 1) {
            MInputMethodQuick.sendKey(Qt.Key_Backspace, 0, "\b", Maliit.KeyClick)
        } else {
            replace(_shown, text, spaceAfter)
        }
        _shown = text
        if (_longest.substring(0, text.length) !== text)
            _longest = text
    }

    // The app reset the input method, or the word ended.
    function reset() {
        _plain = false
        _shown = ""
        _longest = ""
    }

    // Ends the app's composition (an empty commit) and forgets the word.
    function endComposition() {
        reset()
        MInputMethodQuick.sendCommit("")
    }

    function _plainWord(word) {
        _plain = true
        _shown = word
        _longest = word
    }

    // The word right before the cursor is typed again: underlined, or
    // (`plain`: an Android app, a word an app committed) plain text, with nothing sent.
    function reopen(word, plain) {
        if (plain)
            _plainWord(word)
        else
            MInputMethodQuick.sendPreedit(word, undefined, -word.length, word.length)
    }

    // The word a reset dropped, taken back. The app may still compose it or
    // have committed it: a replacement is right either way.
    function takeBack(word, android) {
        if (android) {
            MInputMethodQuick.sendCommit(word, -word.length, word.length)
            _plainWord(word)
        } else {
            MInputMethodQuick.sendPreedit(word, undefined, -word.length, word.length)
        }
    }

    // True, and the word forgotten, if the field's text before the cursor no
    // longer ends with `context` and a state of the plain word, late or not.
    function dropIfMoved(before, context) {
        if (!_plain || _shown === "")
            return false
        var expected = (context + _longest).slice(-1000)   // as long as the handler's context
        var tail = before.slice(-20)
        // + 2: a late report may also miss the space or sign before the word.
        for (var lag = 0; lag <= _longest.length + 2 && lag <= expected.length; ++lag) {
            var state = expected.substring(0, expected.length - lag)
            if (tail.length > 0 ? state.slice(-tail.length) === tail : state === "")
                return false
        }
        reset()
        return true
    }

    // Another field, or the handler made inactive or active again. True: a
    // plain word is left in the field as it is.
    function leave() {
        var left = _plain && _shown !== ""
        reset()
        return left
    }
}
