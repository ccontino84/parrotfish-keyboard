// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND LGPL-2.1-or-later

// Parrotfish prediction handler for jolla-keyboard.
//
// Based on PreeditHandler.qml of jolla-keyboard 0.10.4 (Jolla Ltd.,
// BSD-3-Clause): the word being typed is kept as preedit and committed on
// Space, punctuation or Return. Changes: suggestions, autocorrect with undo,
// next words and learning from our engine (Parrotfish.Keyboard), which gets
// the real key geometry and the text before the cursor; the typing aids;
// emoji and emoticons; voice input; the typing language on the spacebar;
// the bar's delegates in Parrotfish.Keyboard.
import QtQuick 2.6
import com.meego.maliitquick 1.0
import Sailfish.Silica 1.0
import Sailfish.Silica.private 1.0 as SilicaPrivate
import Nemo.Configuration 1.0
import com.jolla.keyboard 1.0
import Parrotfish.Keyboard 1.0

InputHandler {
    id: inputHandler

    property var engine: predictionEngine

    readonly property string language: keyboard.language
    property string preedit

    readonly property bool showApplicationSuggestions: (MInputMethodQuick.surroundingText.length + preedit.length) < 1
                                                       && suggestionModel.count > 0
    readonly property string combinedText: {
        if (showApplicationSuggestions) {
            var surrounding = MInputMethodQuick.surroundingText
            var position = MInputMethodQuick.cursorPosition
            return surrounding.substr(0, position) + preedit + surrounding.substr(position)
        }

        return ""
    }

    // What a picked suggestion committed, with its space, while punctuation
    // can still replace that space; and the text before the cursor at the
    // pick (Android apps report the new text late).
    property string _autoSpaced: ""
    property string _autoSpacedBefore: ""
    // That space came after a sign that replaced the pick's (word. ).
    property bool _autoSpacedSign: false
    // The last autocorrection, while Backspace can still undo it:
    // { typed, corrected, suffix }.
    property var _correction: null
    // The undo just done ({ before, corrected, typed, suffix, shown }; before:
    // the text before the word; shown: the field reported it), or null: the
    // next Backspace goes back into `typed`, reported or not.
    property var _undone: null
    property string _lastPreedit: ""
    // True while commit() runs: an emptied preedit is then a committed word,
    // not a word deleted with Backspace.
    property bool _committing: false
    // The text before the cursor once the app has what commit() sent; taken
    // before sending, as maliit updates its copy at once without a signal.
    property string _committedContext: ""
    // The text before the word being typed, from when it started.
    property string _wordContext: ""
    // A commit was sent and the app hasn't reported its text since (Android
    // apps: maliit's copy isn't updated either): use _committedContext.
    property bool _awaitingReport: false
    // The field had text (it emptying ends a text, for learning).
    property bool _fieldHadText: false
    property string _loggedContext: ""   // debug log only
    // The layout has digit keys among the letters (the number row).
    property bool _digitKeys: false
    // The word being typed comes right after a digit (2nd): typed as it is.
    property bool _afterDigit: false
    // The last text we committed ends with a digit (maybe not reported yet).
    property bool _committedDigit: false
    // The word Backspace went back into ({ word }), until the next word is
    // committed: if that differs, the user corrected it by hand.
    property var _reopened: null
    // The text before a word taken back as preedit (the app still reports
    // the word before the cursor); null: the field's (FieldText.before).
    property var _contextBefore: null
    // The word being typed when the keyboard last closed, or dropped by a
    // reset (an app switch: Android apps may keep it as their composing text).
    property string _interrupted: ""
    // _interrupted came from a reset and the field still ends with it: Android
    // may still compose it (app switch) or have committed it (close).
    property bool _resetKept: false
    // The app committed _interrupted itself (a reset right after our preedit,
    // a page that rewrote it): it goes on as plain text.
    property bool _interruptedCommitted: false
    // A word taken back where the cursor was put ({ word, next }; next: the
    // character after it, "" if unknown), or null.
    property var _tappedBack: null
    // When a key, a pick or a commit of ours last changed the field (ms).
    property double _ownChangeTime: 0
    // The field reported its text since our last change. Apps that show the
    // preedit in it may not report a preedit change: their text is stale.
    property bool _reported: true
    property QtObject _fieldWriter: fieldWriter   // for the tests
    // An emoji being deleted ({ rest, before }), or null: apps delete one
    // code point per Backspace event, so the next is sent once one is done.
    property var _emojiDeleting: null
    // An emoticon Space just replaced ({ text, emoji }), or null.
    property var _emoticonReplaced: null
    // When the last key was a Space (or a pick added one), else 0; and
    // whether that Space just typed the double-space period.
    property double _spaceTime: 0
    property bool _periodAdded: false
    // Per letter of preedit: "" or the tap's other key and "1"/"0" (the
    // letter is where the finger lifted / touched down): preeditKeys.
    property var _tapKeys: []
    // The word being typed if it was swiped and not changed since, or "":
    // the next letter or swipe starts a new word.
    property string _swiped: ""
    property string _lastTapKey: ""   // the same for the last tap
    // The last autocorrections ({ typed, corrected }, newest last).
    property var _recentCorrections: []
    // The last undone autocorrections ({ typed, corrected }, newest last),
    // to recognise a redo.
    property var _recentUndos: []
    // The layout whose keys the engine has, and its first and last letter
    // keys with their geometry then: if neither moved, the keys are unchanged.
    property Item _probeLayout: null
    property Item _probeFirst: null
    property Item _probeLast: null
    property string _probeFirstAt: ""
    property string _probeLastAt: ""
    // The layout's keysRevision when the keys were read (letters changed in
    // place, as the language keys do, bump it).
    property int _probeRevision: -1
    property Item _spacebar: null
    // The spacebar's text item (styled text, for italics), or null.
    property Item _spacebarLabel: null
    // Voice input (startVoice()): the text before the cursor when it
    // started, and the space put before the dictation.
    property string _voiceBefore: ""
    property string _voicePrefix: ""
    readonly property bool voiceActive: Voice.state !== "off"
    readonly property bool _emptyField: preedit === "" && MInputMethodQuick.surroundingText === ""

    // The layout's arrangement (qwerty, azerty, jcuken...): the language it
    // was last used for is remembered per layout.
    readonly property string _layoutKey: keyboard.layout && typeof keyboard.layout.arrangementKey === "string"
                                         ? keyboard.layout.arrangementKey : "qwerty"
    // The layout's script (Latn, Cyrl, Grek): its typing languages are loaded.
    readonly property string _script: keyboard.layout && typeof keyboard.layout.script === "string"
                                      ? keyboard.layout.script : "Latn"

    PredictionEngine {
        id: predictionEngine
        // Other scripts: the language of the keys shown (Cyrillic: ru, uk or bg).
        language: keyboard.layout && keyboard.layout.keysLanguage ? keyboard.layout.keysLanguage : inputHandler.language
        languages: languagesConfig.value
        script: inputHandler._script
        strength: strengthConfig.value
        newTones: tonePlacementConfig.value === "new"
        offensiveWords: offensiveWordsConfig.value === true || offensiveWordsConfig.value === "true"
        capitals: (!keyboard.layout || keyboard.layout.automaticCapitals !== false) && !fieldWriter.maybeTerminal()
        learning: learningConfig.value
        // A field can ask not to be learned from (the settings' preview); what
        // is typed in a terminal are commands, or a password.
        learnPaused: !!MInputMethodQuick.extensions.parrotfishNoLearning || fieldWriter.maybeTerminal()
        slipsConfig: {
            var layout = keyboard.layout
            if (!layout || layout.keyHeightPercent === undefined)
                return ""
            return layout.arrangementName.replace(/ /g, "-") + " "
                    + (keyboard.portraitMode ? "portrait" : "landscape")
                    + " height=" + layout.keyHeightPercent
                    + (layout.numberRowOn ? " numbers=" + layout.numberRowPercent : "")
        }
        onLeadingLanguageChanged: inputHandler._updateSpacebar()
        // New parameters reset the engine: pass the keys again.
        onStrengthChanged: inputHandler._probeLayout = null
        onNewTonesChanged: inputHandler._probeLayout = null
        onOffensiveWordsChanged: inputHandler._probeLayout = null
    }

    ConfigurationValue {
        id: lastLanguageConfig
        // en, it, pt_BR...; one per layout (last-language-azerty), as the layout's.
        key: "/apps/parrotfish-keyboard/last-language" + (inputHandler._layoutKey === "qwerty" ? ""
                                                          : "-" + inputHandler._layoutKey)
        defaultValue: ""
    }

    ConfigurationValue {
        id: languagesConfig
        // "en it de": the typing languages; "": the system language
        key: "/apps/parrotfish-keyboard/languages"
        defaultValue: ""
    }

    ConfigurationValue {
        // Written by the settings after a dictionary download or delete.
        key: "/apps/parrotfish-keyboard/dictionaries-changed"
        defaultValue: ""
        onValueChanged: predictionEngine.reloadDictionaries()
    }

    ConfigurationValue {
        id: replaceEmoticonsConfig
        key: "/apps/parrotfish-keyboard/replace-emoticons"   // false, true
        defaultValue: false
    }

    ConfigurationValue {
        id: doubleSpacePeriodConfig
        key: "/apps/parrotfish-keyboard/double-space-period"   // true (the default), false
        defaultValue: true
    }

    ConfigurationValue {
        id: spaceBeforeConfig
        key: "/apps/parrotfish-keyboard/space-before-punctuation"   // false, true
        defaultValue: false
    }

    // Set by the settings page after it changed learning.db: what it did.
    ConfigurationValue {
        id: learningChangedConfig
        key: "/apps/parrotfish-keyboard/learning-changed"
        defaultValue: ""
        property string _seen   // the value last acted on (not a binding)
        Component.onCompleted: _seen = String(value)
        onValueChanged: {
            if (String(value) === _seen)
                return
            _seen = String(value)
            predictionEngine.reloadLearned(_seen)
        }
    }

    ConfigurationValue {
        id: learningConfig
        key: "/apps/parrotfish-keyboard/learning"   // on, privacy, off
        defaultValue: "on"
    }

    ConfigurationValue {
        id: strengthConfig
        key: "/apps/parrotfish-keyboard/autocorrect"   // off, gentle, normal, strong
        defaultValue: "normal"
    }

    ConfigurationValue {
        id: offensiveWordsConfig
        key: "/apps/parrotfish-keyboard/offensive-words"   // false, true
        defaultValue: false
    }

    ConfigurationValue {
        id: tonePlacementConfig
        key: "/apps/parrotfish-keyboard/tone-placement"   // old (hòa), new (hoà)
        defaultValue: "old"
    }

    onSelect: {
        deleteDrag.stop()
        _ownChange()
        if (showApplicationSuggestions) {
            MInputMethodQuick.sendCommit(text, -MInputMethodQuick.cursorPosition,
                                         MInputMethodQuick.surroundingText.length)
            _awaitingReport = false   // not followed: the field's text
        } else {
            applyPrediction(text, index)
        }
    }

    onRemove: {
        deleteDrag.stop()
        _ownChangeTime = Clock.now()
        // We're using an unused key modifier flag as a back channel.
        MInputMethodQuick.sendKey(Qt.Key_Delete, 0x80000000, text)
        _awaitingReport = false
    }

    onPaste: {
        deleteDrag.stop()
        inputHandler._ownChange()
        inputHandler.commit(inputHandler.preedit)
        MInputMethodQuick.sendCommit(text)
        inputHandler._awaitingReport = false
    }

    onActiveChanged: {
        if (!active && Voice.state !== "off")
            Voice.cancel()
        if (!active && preedit !== "") {
            _interrupted = preedit
            commit(preedit)
        }
        _leaveField()
        _cursorSliding = false
        if (!active)
            predictionEngine.endText(true)   // the keyboard closed: a text ends, fading is done if due
        else
            predictionEngine.opened()        // fading still due if the keyboard didn't close cleanly
        _correction = null
        _reopened = null
        _recentCorrections = []
        _recentUndos = []
        if (active) {
            _updateLayout()
            _contextChanged("open")
            takeBackCheck.restart()
        }
    }

    onPreeditChanged: {
        if (preedit.length > 0 && _lastPreedit.length === 0) {
            // A new word: refresh the keys and the language context first.
            _updateLayout()
            _wordContext = _contextBefore !== null ? _contextBefore : _currentTextBefore()
            _setContext(_wordContext, "word")
            _contextBefore = null
        } else if (preedit.length === 0 && _lastPreedit.length > 0 && _committing) {
            // The word was committed: until the app reports it, assume what was sent.
            _setContext(_committedContext, "commit")
            _rememberLanguage()
            predictionEngine.countWord()
        } else if (preedit.length === 0 && _lastPreedit.length > 0) {
            // Deleted letter by letter: its last letter is not a word typed.
            _setContext(FieldText.before(MInputMethodQuick), "deleted")
        }
        _lastPreedit = preedit
        if (preedit !== _swiped)
            _swiped = ""
        if (preedit === "")
            _tappedBack = null
        fieldWriter.noteWord(preedit)
        var keys = _tapKeys.slice(0, preedit.length)
        while (keys.length < preedit.length)
            keys.push("")
        _tapKeys = keys
        predictionEngine.preeditKeys = keys
        predictionEngine.preedit = preedit
    }

    Connections {
        target: MInputMethodQuick
        onSurroundingTextChanged: {
            // The field emptied (a message sent): a text ends.
            var empty = MInputMethodQuick.surroundingTextValid && MInputMethodQuick.surroundingText === ""
            if (empty && inputHandler._fieldHadText)
                predictionEngine.endText()
            inputHandler._fieldHadText = !empty
            inputHandler._fieldReported("text")
        }
        onCursorPositionChanged: {
            inputHandler._fieldReported("cursor")
        }
        // Debug log only: what the field tells, and the keyboard's handler then.
        onHiddenTextChanged: inputHandler._logField("hidden text")
        onContentTypeChanged: inputHandler._logField("content type")
        onPredictionEnabledChanged: inputHandler._logField("prediction enabled")
        onFocusTargetChanged: {
            inputHandler._leaveField()
            inputHandler._awaitingReport = false   // else a terminal's text would stay the context
            inputHandler._logField("focus target, active editor " + activeEditor)
        }
    }

    // The keyboard's own handlers react to the same signals: log after them.
    Timer {
        id: fieldLog
        interval: 0
        property string why
        onTriggered: {
            var layoutHandler = keyboard.layout ? keyboard.layout.handler : null
            predictionEngine.log("field (" + why + "): hidden " + MInputMethodQuick.hiddenText
                                 + ", content type " + MInputMethodQuick.contentType
                                 + ", prediction " + MInputMethodQuick.predictionEnabled
                                 + ", autocapitalization " + MInputMethodQuick.autoCapitalizationEnabled
                                 + ", layout changes allowed " + keyboard.allowLayoutChanges
                                 + ", keyboard handler is " + (keyboard.inputHandler === inputHandler ? "ours" : "another")
                                 + ", layout wants " + (layoutHandler === inputHandler ? "ours" : "another")
                                 + ", active " + active
                                 + ", anchor " + MInputMethodQuick.anchorPosition)   // -1 in Android apps
        }
    }

    function _logField(why) {
        if (!predictionEngine.debug)
            return
        fieldLog.why = fieldLog.running ? fieldLog.why + ", " + why : why
        fieldLog.restart()
    }

    function formatText(text) {
        if (text === undefined) {
            return ""
        } else if (showApplicationSuggestions) {
            return Theme.highlightText(text, combinedText, palette.highlightColor)
        }

        if (preedit !== "" && text === predictionEngine.autocorrection && _autocorrects()) {
            // What Space will type: highlighted as a whole.
            return "<b><font color=\"" + palette.highlightColor + "\">" + _escape(text) + "</font></b>"
        }

        var preeditLength = preedit.length
        if (preeditLength > 0 && text.substr(0, preeditLength) === preedit) {
            return "<font color=\"" + palette.highlightColor + "\">" + _escape(preedit) + "</font>"
                    + _escape(text.substr(preeditLength))
        }

        return _escape(text)
    }

    // The emoticon right before the cursor ({ text, emoji }), or null; the
    // word being typed counts (:P). Some apps report that word in their text.
    readonly property var emoticonBefore: Emoticons.atEnd(_textBeforeWord() + preedit)

    function _textBeforeWord() {
        return preedit !== "" ? _wordContext : _currentTextBefore()
    }

    // A drag from Backspace (layouts/parrotfish/BackspaceDrag.qml).
    property alias deleteDrag: deleteDrag
    // No dictionary, or one to update ("" neither).
    readonly property string _dictionaryHint: predictionEngine.dictionaryProblem === "" ? ""
            : predictionEngine.dictionaryProblem === "none" ? qsTr("Add a language in Settings")
            : predictionEngine.dictionaryProblem === "off" ? qsTr("Turn on a language in Settings")
                                                             : qsTr("Update languages in Settings")
    // In an empty field the hint takes the suggestions' place.
    readonly property bool _hintFirst: _dictionaryHint !== "" && _emptyField && !deleteDrag.offering
    DeleteDrag {
        id: deleteDrag
        active: inputHandler.active
        onShowPending: fieldWriter.show(shown ? inputHandler.preedit : "", 0)
        onFieldChanged: inputHandler._ownChange()
        onEnded: inputHandler._dragEnded(gone)
        onRestored: inputHandler._dragRestored(pending, before)
        onNote: predictionEngine.log(message)
    }

    // The bar's offer after a drag: the deleted text is back, its word being typed again.
    function _dragRestored(pending, before) {
        _ownChange()
        _committedOutside(before, pending === "" ? "restore" : "")
        if (pending === "")
            return
        _contextBefore = _committedContext
        preedit = pending
        fieldWriter.show(preedit, 0)
    }

    // repeated: Backspace has repeated (DeleteDrag.begin's settle).
    function dragBegin(repeated) {
        if (!active || voiceActive || !FieldText.draggable(MInputMethodQuick) || fieldWriter.maybeTerminal())
            return false
        _leaveField()   // a plain word (Android apps) is text in the field
        keyboard.expandedPaste = false
        return deleteDrag.begin(_textBeforeWord(), preedit, repeated === true)
    }

    function _dragEnded(gone) {
        _ownChangeTime = Clock.now()
        _forgetRecent()
        preedit = gone.pending   // the field shows it already
        var context = gone.before
        if (!gone.sure) {
            predictionEngine.dropKept()
            _awaitingReport = false   // the field's text, whatever it did
            context = FieldText.before(MInputMethodQuick)
        } else if (gone.remaining !== gone.before) {
            predictionEngine.dropKept()   // not a word typed
            _committedOutside(gone.remaining, "")
            context = gone.remaining
        }
        if (preedit === "")
            _setContext(context, "drag")
        _setShift(preedit === "" ? ShiftState.AutoShift : ShiftState.NoShift)
    }

    FieldWriter { id: fieldWriter }

    // The field changed under a plain word: it is no longer being typed.
    Timer {
        id: shownCheck
        interval: 0
        onTriggered: {
            if (inputHandler.preedit !== "" && fieldWriter.dropIfMoved(FieldText.before(MInputMethodQuick), inputHandler._wordContext)) {
                predictionEngine.log("plain word dropped: the field changed")
                inputHandler.preedit = ""
            }
        }
    }

    // The emoticon before the cursor becomes its emoji, then `after` (Space's
    // space), in one change.
    function replaceEmoticon(after) {
        var found = emoticonBefore
        if (!found)
            return
        _ownChange()
        var before = _textBeforeWord()
        commit(found.emoji + (after || ""),
               before.substring(before.length - (found.text.length - preedit.length)))
        if (keyboard.layout && typeof keyboard.layout.emojiUsed === "function")
            keyboard.layout.emojiUsed(found.emoji)
    }

    function applyPrediction(replacement, index) {
        deleteDrag.stop()
        var typed = preedit
        var picked = typed !== "" && replacement !== typed
        var swiped = picked && typed === _swiped   // no typing slip
        if (picked && !swiped)
            predictionEngine.acceptCorrection(typed)   // forgets earlier undos
        if (!_checkManual(replacement, true) && picked && !swiped)
            predictionEngine.logSlips(typed, replacement, "picked")
        predictionEngine.countUse(typed === "" ? "next" : "picked", replacement)
        // A word taken back in the text keeps a sign after it (a space is
        // replaced by the pick's, in commit()).
        var spaced = _tappedBack === null || _tappedBack.next === "" || _tappedBack.next === " "
        if (spaced)
            replacement = replacement + " "
        var before = FieldText.before(MInputMethodQuick)
        commit(replacement)
        if (!spaced)
            return
        _autoSpaced = replacement
        _autoSpacedBefore = before
        _autoSpacedSign = false
        // A next word: as a committed word, and Shift back to automatic now
        // (Jolla does it only when the app reports the cursor).
        if (typed === "") {
            _rememberLanguage()
            predictionEngine.countWord()
        }
        _setShift(ShiftState.AutoShift)
        _spaceTime = Clock.now()
    }

    // The field reported its text or cursor (`why`).
    function _fieldReported(why) {
        var late = _awaitingReport
        _reported = true
        if (_undone !== null
                && FieldText.sameEnd(FieldText.before(MInputMethodQuick), _undone.before + _undone.typed + _undone.suffix))
            _undone.shown = true
        _awaitingReport = false
        if (!late)
            _checkWordInField()
        resetKeptCheck.restart()
        shownCheck.restart()
        _contextChanged(why)
        deleteDrag.fieldReported(FieldText.before(MInputMethodQuick))
        takeBackCheck.restart()
        if (_emojiDeleting !== null)
            emojiDeletingCheck.restart()
    }

    // A page rewrote the word being typed (Gecko then ignores preedits until
    // a commit): the field's letters are the word now.
    function _checkWordInField() {
        if (!active || preedit === "" || _committing || deleteDrag.dragging || Voice.state !== "off"
                || !FieldText.readable(MInputMethodQuick) || FieldText.android(MInputMethodQuick))
            return
        var before = FieldText.before(MInputMethodQuick)
        var start = _wordStart(before, before.length)
        var word = start < 0 ? "" : fieldWriter.rewritten(before, start, _wordContext)
        if (word === "")
            return
        predictionEngine.log("the field changed the word being typed: " + preedit.length
                             + " letters, now " + word.length)
        fieldWriter.endComposition()
        _correction = null
        _reopened = null
        _dropWord(word, true)   // taken back as plain text by the next key
    }

    // The word being typed is no longer the handler's but stays in the
    // field: the next key takes `word` back; `committed`: the app may have
    // committed it.
    function _dropWord(word, committed) {
        _interrupted = word
        _resetKept = true
        _interruptedCommitted = committed
        preedit = ""
    }

    // A key, a pick or a commit of ours changes the field.
    function _ownChange() {
        _ownChangeTime = Clock.now()
        _reported = false
    }

    // A script error here would leave Jolla's keyboard with a stuck touch
    // point: the key goes through instead.
    function handleKeyClick() {
        try {
            return _keyClick()
        } catch (e) {
            console.warn("parrotfish: " + e)
            return false
        }
    }

    // A key or a swipe starts: the last input's one-shot state ends (the
    // state it had is returned).
    function _inputBegins(keepsCorrection, endsAutoSpace) {
        deleteDrag.stop()
        var last = {"correction": _correction, "emoticonReplaced": _emoticonReplaced,
                    "spaceTime": _spaceTime, "periodAdded": _periodAdded, "autoSpaced": _autoSpaced,
                    "undone": _undone}
        _clearOneShots()
        if (keepsCorrection)
            _correctionKept(last.correction)
        if (endsAutoSpace)
            _autoSpaced = ""
        keyboard.expandedPaste = false
        if (preedit === "" && _resetKept && _interruptedBefore())
            _adoptInterrupted()
        return last
    }

    function _keyClick() {
        var key = pressedKey
        var fieldReported = _reported
        // Shift, ?123 and the like leave the field as it is: no report follows.
        if (key.text !== "" || key.key === Qt.Key_Backspace || key.key === Qt.Key_Return || key.key === Qt.Key_Paste)
            _ownChange()
        else
            _ownChangeTime = Clock.now()
        // Only the next key (after Shift or ?123) may replace an automatic space.
        var last = _inputBegins(!(key.key === Qt.Key_Backspace && preedit === ""),
                                key.keyType !== KeyType.ShiftKey && key.keyType !== KeyType.SymbolKey)
        if (keyboard.layout && keyboard.layout.emojiView === true && key.text !== ""
                && (key.keyType === KeyType.CharacterKey || key.keyType === KeyType.PopupKey)
                && typeof keyboard.layout.emojiUsed === "function")
            keyboard.layout.emojiUsed(key.text)

        if (key.key === Qt.Key_Space)
            return _space(last.spaceTime)
        if (key.key === Qt.Key_Return)
            return _return()
        if (key.key === Qt.Key_Backspace)
            return _backspace(last, fieldReported)
        if (key.text === "")
            return false
        var text = key.text   // now: Shift can change with the commit
        if (_swiped !== "" && (predictionEngine.isLetter(text) || _isDigit(text)))
            commit(preedit + " ")
        if (/^[lL]·[lL]$/.test(text))   // L's long press: col + l·l, or coll + ·l
            return _letter(/[lL]$/.test(preedit) ? text.slice(1) : text)
        return isInputCharacter(text) || _digitInWord(text) || (text === "·" && /[lL]$/.test(preedit))
                ? _letter(text) : _sign(text, last.autoSpaced)
    }

    // What only the next key may use (an undo, the double space's period,
    // the time of the last space); _autoSpaced is left to the caller (Shift
    // and ?123 keep it).
    function _clearOneShots() {
        _correction = null
        _undone = null
        _emojiDeleting = null
        _emoticonReplaced = null
        _spaceTime = 0
        _periodAdded = false
    }

    // The user went on after an autocorrection: it stays.
    function _correctionKept(correction) {
        if (correction === null)
            return
        predictionEngine.acceptCorrection(correction.typed)
        if (!correction.redone)   // already logged as redone
            predictionEngine.logSlips(correction.typed, correction.corrected, "kept")
    }

    // Nothing typed before is undone or reopened any more.
    function _forgetRecent() {
        _clearOneShots()
        _autoSpaced = ""
        _reopened = null
        _tappedBack = null
        _interrupted = ""
    }

    function _setShift(state) {
        if (keyboard.shiftState !== ShiftState.LockedShift)
            keyboard.shiftState = state
    }

    function _space(spaceTime) {
        var emoticon = emoticonBefore
        if (emoticon !== null && !fieldWriter.maybeTerminal() && (replaceEmoticonsConfig.value === true
                                  || replaceEmoticonsConfig.value === "true")) {
            replaceEmoticon(" ")
            _emoticonReplaced = emoticon
        } else if (preedit !== "") {
            _commitWord(" ")
            keyboard.autocaps = false // assuming no autocaps after input
        } else if (_periodOnDoubleSpace(spaceTime)) {
            commit(". ", " ")   // "word " → "word. "
            _periodAdded = true
        } else {
            commit(" ")
        }
        _setShift(ShiftState.AutoShift)
        if (!_periodAdded)
            _spaceTime = Clock.now()
        return true
    }

    // Jolla's keyboard sends the Return key itself (false).
    function _return() {
        if (preedit !== "") {
            _checkManual(preedit)
            commit(preedit)
        }
        if (fieldWriter.maybeTerminal())
            _committedOutside("", "return")   // a new line, never reported
        _setShift(ShiftState.AutoShift)
        return false
    }

    // `last`: what the key before left (one-shots). False: Jolla's
    // keyboard sends a Backspace key.
    function _backspace(last, fieldReported) {
        if (preedit !== "")
            return _deleteLetter()
        return _undoCorrection(last.correction) || _undoEmoticon(last.emoticonReplaced)
                || _undoPeriod(last.periodAdded) || _reopenUndone(last.undone) || _reopenWordBehind(fieldReported)
                || _deleteEmoji() || _deleteUnseen()
    }

    // In a terminal: the last character, which no report tells of.
    function _deleteUnseen() {
        if (!fieldWriter.maybeTerminal())
            return false
        fieldWriter.backspace()
        _committedOutside(EmojiUtil.withoutLastCodePoint(_currentTextBefore()), "deleted")
        return true
    }

    // Undo, keeping the space or punctuation.
    function _undoCorrection(correction) {
        if (correction === null || !_canUndo(correction))
            return false
        var length = correction.corrected.length + correction.suffix.length
        var before = _currentTextBefore()
        _undone = { "before": before.substring(0, before.length - length), "corrected": correction.corrected,
                    "typed": correction.typed, "suffix": correction.suffix, "shown": false }
        fieldWriter.replace(correction.corrected + correction.suffix, correction.typed + correction.suffix)
        _awaitingReport = false
        predictionEngine.replaceKept(correction.corrected, correction.typed)
        _recentUndos = _recentUndos.slice(-4).concat([{ "typed": correction.typed,
                                                        "corrected": correction.corrected }])
        predictionEngine.rejectCorrection(correction.typed)
        predictionEngine.logSlips(correction.typed, correction.corrected, "undone")
        predictionEngine.log("undo: " + length + " characters replaced by "
                             + (correction.typed.length + correction.suffix.length))
        return true
    }

    function _undoEmoticon(replaced) {
        if (replaced === null || _currentTextBefore().slice(-replaced.emoji.length - 1) !== replaced.emoji + " ")
            return false
        commit(replaced.text + " ", replaced.emoji + " ")
        return true
    }

    // The period on double space: back to the one space.
    function _undoPeriod(periodAdded) {
        if (!periodAdded || _currentTextBefore().slice(-2) !== ". ")
            return false
        commit(" ", ". ")
        _setShift(ShiftState.AutoShift)
        return true
    }

    function _deleteLetter() {
        preedit = preedit.substr(0, preedit.length - 1)
        fieldWriter.show(preedit, 0)
        _setShift(preedit.length === 0 ? ShiftState.AutoShift : ShiftState.NoShift)
        return true
    }

    // Backspace right after an undo: back into the word as it was typed.
    function _reopenUndone(undone) {
        if (undone === null || !FieldText.readable(MInputMethodQuick))
            return false
        var now = FieldText.before(MInputMethodQuick)
        var corrected = undone.corrected + undone.suffix
        var typed = undone.typed + undone.suffix
        // An Android app may not show the undo yet, or only its deletion.
        // Once it did, the same text means that the cursor moved.
        var late = FieldText.android(MInputMethodQuick) && !undone.shown
        if (!FieldText.sameEnd(now, undone.before + typed)
                && !(late && (FieldText.sameEnd(now, undone.before + corrected) || FieldText.sameEnd(now, undone.before))))
            return false
        var text = undone.before + typed
        return _reopenBefore(text, text.length - 1, [corrected])
    }

    // Backspace right after a word: the character goes, the word is typed again.
    function _reopenWordBehind(fieldReported) {
        if (!fieldReported || !FieldText.readable(MInputMethodQuick))
            return false
        return _reopenBefore(MInputMethodQuick.surroundingText, MInputMethodQuick.cursorPosition - 1, [])
    }

    // The character at `end` of the field's `text` goes, the word before it
    // is typed again; `late`: what a late report may show in their place.
    function _reopenBefore(text, end, late) {
        var start = end > 0 ? _wordStart(text, end) : -1
        if (start < 0 || start === end)
            return false
        var word = text.substring(start, end)
        var deleted = text.charAt(end)
        _reopened = { "word": word + (isInputCharacter(deleted) ? deleted : "") }
        _takeBack(text, start, word, function() {
            fieldWriter.reopenAfterBackspace(word, FieldText.android(MInputMethodQuick), late.concat([word + deleted]))
            _awaitingReport = false
            predictionEngine.dropKept()   // being typed again
        })
        return true
    }

    function _letter(text) {
        var resumed = 0
        if (preedit === "") {
            var before = _wordAtCursor()
            resumed = before.length
            if (resumed > 0) {
                predictionEngine.dropKept()   // the word goes on
                if (FieldText.android(MInputMethodQuick)) {
                    // No text after the cursor there: the word is the interrupted one.
                    _adoptInterrupted()
                } else {
                    _interrupted = ""
                    _takeBack(MInputMethodQuick.surroundingText, MInputMethodQuick.cursorPosition - resumed, before)
                }
            } else {
                _afterDigit = _committedDigit || _isDigit(FieldText.before(MInputMethodQuick).slice(-1))
                fieldWriter.beginWord()
            }
        }
        var tapped = _tappedText(text)
        var keys = _tapKeys.slice(0, preedit.length).concat([_lastTapKey])
        while (keys.length < preedit.length + tapped.length)
            keys.push("")
        _tapKeys = keys
        preedit += tapped
        _setShift(ShiftState.NoShift)
        fieldWriter.show(preedit, resumed)
        return true
    }

    // Swipe typing (layouts/parrotfish/SwipeTyping.qml).
    function canSwipe() {
        return active && !voiceActive && predictionEngine.leadingLanguage !== ""
    }

    // For the plain handler (search fields, address bars), not active: the
    // words for `path` after `before`, best first; none if no language.
    function swipeWords(path, capitals, before, doubles) {
        if (voiceActive || predictionEngine.leadingLanguage === "")
            return []
        _updateLayout()
        _setContext(before, "plain swipe")
        var word = predictionEngine.swipe(path, capitals, doubles || "")
        if (word === "")
            return []
        var words = [word]
        var others = predictionEngine.swipeOthers()   // Qt 5.6: concat() doesn't spread a QStringList
        for (var i = 0; i < others.length; ++i)
            words.push(others[i])
        return words
    }

    // `path`: the finger's over the keys, x, y, x, y..., in the layout's
    // coordinates. Its word is typed as the taps of a word would be, after
    // a space where one is needed. `doubles`: the letters of looped keys.
    function swipeWord(path, doubles) {
        _ownChange()
        _inputBegins(true, true)
        // Now: Shift can change with the commit.
        var capitals = keyboard.shiftState === ShiftState.LockedShift ? 2 : keyboard.isShifted ? 1 : 0
        if (_swipeSpace() && capitals === 0 && predictionEngine.capitals)
            capitals = 1
        _interrupted = ""
        _resetKept = false
        _updateLayout()
        _setContext(_currentTextBefore(), "swipe")
        var word = predictionEngine.swipe(path, capitals, doubles || "")
        if (word === "")
            return
        _afterDigit = false
        _tapKeys = []
        _swiped = word
        fieldWriter.beginWord()
        preedit = word
        _setShift(ShiftState.NoShift)
        fieldWriter.show(preedit, 0)
    }

    // Ends the word before a swiped one, with a space where one belongs.
    // Returns whether the space ended a sentence.
    function _swipeSpace() {
        if (preedit !== "") {
            if (/['’-]$/.test(preedit))
                commit(preedit)   // l'amico
            else
                _commitWord(" ")
            return false
        }
        var before = _currentTextBefore()
        var last = before.slice(-1)
        // An opening quote: after a space or at the start.
        if (last === "" || /[\s(\[{'’“„«¿¡\/@#-]/.test(last) || (last === "\"" && /^$|\s/.test(before.slice(-2, -1))))
            return false
        commit(" ")
        return /[.!?…]/.test(last)
    }

    // A sign: ends the word being typed; after an auto space, takes the
    // space's place where it belongs before it.
    function _sign(sign, autoSpaced) {
        if (preedit !== "") {
            if (".,;:!?)\"".indexOf(sign) >= 0) {
                _commitWord(sign)
            } else {
                _checkManual(preedit)
                commit(preedit + sign)
            }
            return true
        }
        var afterSign = _autoSpacedSign
        if (autoSpaced !== "" && !fieldWriter.maybeTerminal() && (afterSign ? ".?!" : ",.;:?!").indexOf(sign) >= 0
                && (_endsTextBefore(autoSpaced) || FieldText.before(MInputMethodQuick) === _autoSpacedBefore)) {
            var reported = FieldText.before(MInputMethodQuick)   // as at a pick: unchanged if the app is late
            commit(sign + " ", afterSign || !_spaceBefore(sign) ? " " : "")
            if (".?!".indexOf(sign) >= 0) {
                _autoSpaced = sign + " "
                _autoSpacedBefore = reported
                _autoSpacedSign = true
            }
        } else {
            commit(sign)
        }
        return true
    }

    // An emoji of several code points: all of them (see _emojiDeleting).
    function _deleteEmoji() {
        if (!FieldText.readable(MInputMethodQuick))
            return false
        var before = FieldText.before(MInputMethodQuick)
        var emoji = EmojiUtil.emojiAtEnd(before)
        if (emoji === "")
            return false
        _emojiDeleting = { "rest": EmojiUtil.withoutLastCodePoint(emoji),
                           "before": EmojiUtil.withoutLastCodePoint(before) }
        emojiDeletingTimeout.restart()
        fieldWriter.backspace()
        return true
    }

    function _emojiDeletingNext() {
        var deleting = _emojiDeleting
        if (deleting === null)
            return
        var now = FieldText.before(MInputMethodQuick)
        var expected = deleting.before
        if (!FieldText.sameEnd(now, expected))
            return   // not yet, or the app did something else: stop at the timeout
        if (deleting.rest === "") {
            _emojiDeleting = null
            return
        }
        _emojiDeleting = { "rest": EmojiUtil.withoutLastCodePoint(deleting.rest),
                           "before": EmojiUtil.withoutLastCodePoint(deleting.before) }
        emojiDeletingTimeout.restart()
        fieldWriter.backspace()
    }

    // The text and the cursor are reported one after the other: checked
    // once both are in.
    Timer {
        id: emojiDeletingCheck
        interval: 0
        onTriggered: inputHandler._emojiDeletingNext()
    }

    Timer {
        id: emojiDeletingTimeout
        interval: 1000
        onTriggered: inputHandler._emojiDeleting = null
    }

    // The word the cursor is right at the end of (at least one letter), or
    // "". Android apps report only the text before the cursor, so there only
    // the word interrupted when the keyboard closed is taken back.
    function _wordAtCursor() {
        if (!FieldText.readable(MInputMethodQuick))
            return ""
        var text = MInputMethodQuick.surroundingText
        var cursor = MInputMethodQuick.cursorPosition
        if (cursor >= text.length) {
            var interrupted = _interrupted
            if (interrupted === "" || text.substr(cursor - interrupted.length, interrupted.length) !== interrupted
                    || _inputAt(text, cursor - interrupted.length - 1))
                return ""
        } else if (_inputAt(text, cursor)) {
            return ""
        }
        return _wordBefore(text, cursor)
    }

    // Where the word ending at `end` of `text` starts: its input characters,
    // at most 40; -1 if more (too long to be a word).
    function _wordStart(text, end) {
        var start = end
        while (start > 0 && end - start < 40 && _inputAt(text, start - 1))
            --start
        return start > 0 && _inputAt(text, start - 1) ? -1 : start
    }

    // The word ending at `end` of `text` if it holds a letter, else "".
    function _wordBefore(text, end) {
        var start = _wordStart(text, end)
        var word = start < 0 ? "" : text.substring(start, end)
        for (var i = 0; i < word.length; ++i)
            if (predictionEngine.isLetter(word.charAt(i)))
                return word
        return ""
    }

    // Takes back `word`, at `start` of the field's `text`, as the word being
    // typed; `write` (optional) puts it in the field first.
    function _takeBack(text, start, word, write) {
        _afterDigit = _isDigit(text.charAt(start - 1))
        _contextBefore = FieldText.beforeAt(text, start)
        if (write)
            write()
        preedit = word
    }

    // The cursor is right after the whole word _interrupted.
    function _interruptedBefore() {
        var word = _interrupted
        if (word === "" || !FieldText.readable(MInputMethodQuick))
            return false
        var text = MInputMethodQuick.surroundingText
        var start = MInputMethodQuick.cursorPosition - word.length
        return start >= 0 && text.substr(start, word.length) === word && !_inputAt(text, start - 1)
    }

    // A Qt app commits the word and leaves the field (invalid text). Checked
    // once both the text and the cursor are in.
    Timer {
        id: resetKeptCheck
        interval: 0
        onTriggered: if (inputHandler._resetKept && !inputHandler._interruptedBefore()) inputHandler._resetKept = false
    }

    // The word a reset dropped is taken back before any key: a replacement
    // is right whether the app still composes it or committed it.
    function _adoptInterrupted() {
        var word = _interrupted
        // Sailfish Browser on 5.2 resets after every preedit: a replacing one loses letters.
        var plain = _interruptedCommitted && !FieldText.android(MInputMethodQuick)
        _interrupted = ""
        _resetKept = false
        _interruptedCommitted = false
        predictionEngine.log("word after a reset taken back: " + word.length + " letters")
        _takeBack(MInputMethodQuick.surroundingText, MInputMethodQuick.cursorPosition - word.length, word, function() {
            if (plain)
                fieldWriter.reopen(word, true)
            else
                fieldWriter.takeBack(word, FieldText.android(MInputMethodQuick))
        })
    }

    // The cursor was put right after a word (its letters before the cursor):
    // the word is taken back as preedit, for the bar's corrections.
    function _takeBackAtCursor() {
        if (!active || preedit !== "" || Voice.state !== "off" || _emojiDeleting !== null || deleteDrag.dragging
                || _cursorSliding || Clock.now() - _ownChangeTime < 500 || !FieldText.readable(MInputMethodQuick)
                || (keyboard.layout && keyboard.layout.emojiView === true))
            return
        if (_resetKept && _interruptedBefore()) {
            _adoptInterrupted()
            return
        }
        var text = MInputMethodQuick.surroundingText
        var cursor = MInputMethodQuick.cursorPosition
        var word = _wordBefore(text, cursor)
        if (word === "")
            return
        _reopened = { "word": word }
        _interrupted = ""
        predictionEngine.dropKept(word)   // only if it is the last word committed
        predictionEngine.log("take back: " + word.length + " letters, field " + text.length + ", cursor " + cursor
                             + (cursor >= text.length ? ", end unknown" : ""))
        _takeBack(text, cursor - word.length, word, function() { fieldWriter.reopen(word, FieldText.android(MInputMethodQuick)) })
        _tappedBack = { "word": word, "next": text.charAt(cursor), "nextInWord": _inputAt(text, cursor) }
    }

    // Space autocorrects a word taken back only once changed, and only where
    // its end is known (a sign after it): else it may be inside a word.
    // Nothing in a terminal: commands.
    function _autocorrects() {
        return !fieldWriter.maybeTerminal() && (_tappedBack === null
                || (preedit !== _tappedBack.word && _tappedBack.next !== "" && !_tappedBack.nextInWord))
    }

    // Only once the field is quiet: a tap on a word being shown is reported
    // in steps (its commit, then the new cursor), and a take-back between
    // them would replace letters at the new cursor.
    Timer {
        id: takeBackCheck
        interval: 400
        onTriggered: inputHandler._takeBackAtCursor()
    }

    function isInputCharacter(character) {
        return character !== "" && (predictionEngine.isLetter(character) || "\'-".indexOf(character) >= 0)
    }

    // The character at `i` belongs to a word.
    function _inputAt(text, i) {
        return isInputCharacter(text.charAt(i)) || FieldText.middleDotInWord(text, i)
    }

    function startVoice() {
        if (Voice.state !== "off" || !Voice.available)
            return
        deleteDrag.stop()
        if (preedit !== "")
            commit(preedit)
        _voiceBefore = _currentTextBefore()
        _voicePrefix = _voiceBefore !== "" && !/\s$/.test(_voiceBefore) ? " " : ""
        _setVoiceView(true)
        Voice.start()
    }

    function _setVoiceView(on) {
        if (keyboard.layout && keyboard.layout.voiceView !== undefined)
            keyboard.layout.voiceView = on
    }

    function _voiceDone(text) {
        _setVoiceView(false)
        if (text === "")
            return
        var sent = _voicePrefix + text
        _ownChange()
        MInputMethodQuick.sendCommit(sent)
        _committedOutside(_voiceBefore + sent, "voice")
    }

    // Text sent outside the word being typed: `before` is the text before the
    // cursor until the app reports it; `why` ("" none) sets the context.
    function _committedOutside(before, why) {
        _committedContext = FieldText.tail(before)
        _awaitingReport = true
        if (why !== "")
            _setContext(_committedContext, why)
    }

    Connections {
        target: Voice
        onFinished: inputHandler._voiceDone(text)
        onFailed: inputHandler._voiceDone(Voice.text)
        onStateChanged: if (Voice.state === "off") inputHandler._setVoiceView(false)
    }

    // Hidden: the microphone pauses. Shown: the model may have been
    // downloaded meanwhile.
    Connections {
        target: MInputMethodQuick
        onActiveChanged: {
            if (inputHandler.active)
                predictionEngine.log("keyboard " + (MInputMethodQuick.active ? "shown" : "hidden"))
            if (!MInputMethodQuick.active) {
                Voice.pause()
                return
            }
            Voice.refresh()
            if (inputHandler.active && Voice.state !== "off")
                inputHandler._setVoiceView(true)
        }
    }

    // The slide on the spacebar (layouts/parrotfish/SpaceCursor.qml): the
    // word being typed goes in as typed, not autocorrected.
    property bool _cursorSliding: false
    function canSlideCursor() {
        return active && !voiceActive
    }
    function cursorSlideBegin() {
        deleteDrag.stop()
        if (preedit !== "") {
            _ownChange()
            commit(preedit)
        }
        _correctionKept(_correction)
        _forgetRecent()
        _resetKept = false
        _committedDigit = false
        _cursorSliding = true
    }
    function cursorSlideEnd() {
        _cursorSliding = false
        takeBackCheck.restart()
    }

    // A plain word stays in the field as it is; another field gets none of it.
    function _leaveField() {
        _undone = null
        if (fieldWriter.leave())
            preedit = ""
    }

    function reset() {
        deleteDrag.stop(true)
        fieldWriter.reset()
        if (preedit !== "") {
            predictionEngine.log("reset: preedit of " + preedit.length + (_tappedBack !== null ? " taken back" : ""))
            _dropWord(preedit, Clock.now() - _ownChangeTime < 300)
        }
        _correction = null
        _reopened = null
        _committedDigit = false
    }

    // `text` in place of the word being typed and of `replaced`, the text
    // right before it (optional).
    function commit(text, replaced) {
        var hadWord = preedit !== ""
        _undone = null
        if (!hadWord)
            _reopened = null   // the word went back into was deleted and not retyped
        replaced = replaced || ""
        _committing = true
        // Some apps report the word being typed in their text, others don't.
        var base = preedit !== "" ? _wordContext : _currentTextBefore()
        base = base.substring(0, base.length - replaced.length)
        _committedContext = FieldText.tail(base + text)
        var back = _tappedBack
        if (back === null || preedit !== back.word || text.substr(0, preedit.length) !== preedit)
            predictionEngine.committed(base, text)   // learned once kept (not again if taken back unchanged)
        _awaitingReport = true
        // A word taken back before a space: a space typed after it replaces that one.
        if (hadWord)
            fieldWriter.commitWord(text, back !== null && back.next === " " && text.slice(-1) === " ", replaced)
        else if (replaced !== "")
            fieldWriter.replace(replaced, text)
        else
            MInputMethodQuick.sendCommit(text)
        _committedDigit = _isDigit(text.slice(-1))
        preedit = ""
        _committing = false
        // A word's commit sets the context in onPreeditChanged.
        if (!hadWord && active)
            _setContext(_committedContext, "commit")
    }

    // Commits the word being typed, or its autocorrection, then `suffix`.
    function _commitWord(suffix) {
        predictionEngine.flush()
        var typed = preedit
        var word = predictionEngine.autocorrection !== "" && !_afterDigit && _autocorrects()
                ? predictionEngine.autocorrection : typed
        // A single letter only at Space: i. (i.e.) and i) (a list) stay.
        if (typed.length === 1 && suffix !== " ")
            word = typed
        // Retyped as before in an autocorrected word: a late undo.
        if (word !== typed && _reopened !== null && _recentCorrection(_reopened.word, typed))
            word = typed
        var redone = _checkManual(word)
        commit(word + suffix)
        if (word !== typed) {
            predictionEngine.countUse("fixed", word)
            _correction = { "typed": typed, "corrected": word, "suffix": suffix, "redone": redone }
            _recentCorrections = _recentCorrections.slice(-4).concat([{ "typed": typed, "corrected": word }])
        }
    }

    // Whether `typed` was recently autocorrected into `corrected`.
    function _recentCorrection(corrected, typed) {
        for (var i = 0; i < _recentCorrections.length; ++i) {
            var c = _recentCorrections[i]
            if (c.corrected.toLowerCase() === corrected.toLowerCase()
                    && c.typed.toLowerCase() === typed.toLowerCase())
                return true
        }
        return false
    }

    // A word is committed: logs a manual correction of a word Backspace went
    // back into (a late undo if it was autocorrected), a pick (`picked`) or a
    // redo of an undone autocorrection. Returns whether it was a redo.
    function _checkManual(word, picked) {
        var reopened = _reopened
        _reopened = null
        if (reopened === null || word.toLowerCase() === reopened.word.toLowerCase())
            return false
        for (var u = _recentUndos.length - 1; u >= 0; --u) {
            var undo = _recentUndos[u]
            if (undo.typed.toLowerCase() === reopened.word.toLowerCase()
                    && undo.corrected.toLowerCase() === word.toLowerCase()) {
                _recentUndos = _recentUndos.slice(0, u).concat(_recentUndos.slice(u + 1))
                predictionEngine.acceptCorrection(undo.typed)
                predictionEngine.logSlips(undo.typed, undo.corrected, "redone")
                return true
            }
        }
        var corrections = _recentCorrections
        for (var i = corrections.length - 1; i >= 0; --i) {
            var c = corrections[i]
            if (c.corrected.toLowerCase() === reopened.word.toLowerCase()) {
                _recentCorrections = corrections.slice(0, i).concat(corrections.slice(i + 1))
                predictionEngine.rejectCorrection(c.typed)
                predictionEngine.logSlips(c.typed, c.corrected, "undone late")
                if (!picked && word.toLowerCase() !== c.typed.toLowerCase())
                    predictionEngine.logSlips(c.typed, word, "manual")   // what was meant
                return false
            }
        }
        if (!picked)
            predictionEngine.logSlips(reopened.word, word, "manual")
        return false
    }

    // Whether this Space, within a second of the last after a word, types a period.
    function _periodOnDoubleSpace(spaceTime) {
        if (spaceTime === 0 || Clock.now() - spaceTime > 1000 || fieldWriter.maybeTerminal()
                || doubleSpacePeriodConfig.value === false || doubleSpacePeriodConfig.value === "false")
            return false
        var before = _currentTextBefore()
        var last = before.charAt(before.length - 2)
        return before.slice(-1) === " " && (predictionEngine.isLetter(last) || _isDigit(last))
    }

    // Whether the sign is written after a space (space-before-punctuation):
    // in French text only, so with French and English both on English
    // keeps its spacing (and Greek its ; question mark).
    function _spaceBefore(sign) {
        return "!?:;".indexOf(sign) >= 0 && predictionEngine.leadingLanguage === "fr"
                && (spaceBeforeConfig.value === true || spaceBeforeConfig.value === "true")
    }

    function _isDigit(character) {
        return character.length === 1 && character >= "0" && character <= "9"
    }

    // With the number row, one digit after letters stays in the word, so
    // that the engine can fix a slip onto it (h3llo).
    function _digitInWord(character) {
        return _digitKeys && _isDigit(character) && preedit !== ""
                && predictionEngine.isLetter(preedit.slice(-1)) && !/[0-9]/.test(preedit)
    }

    // Only right before the cursor (a tap in the text moves it, unseen).
    function _canUndo(correction) {
        return _endsTextBefore(correction.corrected + correction.suffix)
    }

    // Whether the text right before the cursor is `text`; true if unknown.
    function _endsTextBefore(text) {
        if (!MInputMethodQuick.surroundingTextValid)
            return true
        var before = FieldText.before(MInputMethodQuick)
        return before.length >= text.length
                && before.substr(before.length - text.length) === text
    }

    // The tapped key's text; for a tap that slid from a neighbouring letter,
    // the letter that fits the word better.
    function _tappedText(text) {
        var initial = keyboard.lastInitialKey
        _lastTapKey = ""
        // With a second finger down, lastInitialKey is already its key while
        // the first finger's key is typed: then lastPressedKey isn't this key.
        if (initial && initial !== pressedKey && keyboard.lastPressedKey === pressedKey
                && initial.keyType === pressedKey.keyType
                && typeof initial.text === "string" && initial.text.length === 1
                && text.length === 1 && isInputCharacter(initial.text)
                && _adjacent(initial, pressedKey)) {
            var resolved = predictionEngine.resolveTap(preedit, text, initial.text)
            _lastTapKey = resolved === text ? initial.text + "1" : text + "0"
            text = resolved
        }
        return text
    }

    // Whether two keys are neighbours (a finger can roll from one to the other).
    function _adjacent(a, b) {
        var pa = a.mapToItem(keyboard, a.width / 2, a.height / 2)
        var pb = b.mapToItem(keyboard, b.width / 2, b.height / 2)
        var dx = (pa.x - pb.x) / b.width
        var dy = (pa.y - pb.y) / b.height
        return dx * dx + dy * dy <= 1.6 * 1.6
    }

    function _escape(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    function _contextChanged(why) {
        if (active && preedit.length === 0)
            _setContext(FieldText.before(MInputMethodQuick), why)
    }

    // `why`: what changed (debug log only).
    function _setContext(text, why) {
        if (predictionEngine.debug) {
            // Lengths only, never the text.
            var last = _loggedContext, same = 0
            var n = Math.min(text.length, last.length)
            while (same < n && text.charCodeAt(same) === last.charCodeAt(same))
                ++same
            predictionEngine.log("context from " + why + ": " + text.length + " characters"
                                 + (text === last ? ", unchanged" : ", was " + last.length + ", first " + same + " the same")
                                 + "; field " + (MInputMethodQuick.surroundingTextValid ? MInputMethodQuick.surroundingText.length : -1)
                                 + ", cursor " + MInputMethodQuick.cursorPosition)
            _loggedContext = text
        }
        predictionEngine.rememberedLanguage = lastLanguageConfig.value
        predictionEngine.setContext(text)
    }

    // The text before the cursor, or what it will be once the app reports
    // the last commit.
    function _currentTextBefore() {
        return _awaitingReport ? _committedContext : FieldText.before(MInputMethodQuick)
    }

    // The keys words are typed with: letters, the number row's digits and
    // the apostrophe key (the sticky key: as ' unless it types a letter).
    function _isLetterKey(item) {
        return item.keyType !== undefined && typeof item.caption === "string"
                && item.caption.length === 1
                && (predictionEngine.isLetter(item.caption) || item.caption === "'"
                    || item.sticky === true || _isDigit(item.caption))
                && item.visible && item.width > 0
    }

    function _scan(item, root, keys, items) {
        var children = item.children
        if (!children)
            return
        for (var i = 0; i < children.length; ++i) {
            var child = children[i]
            if (_isLetterKey(child)) {
                var p = child.mapToItem(root, child.width / 2, child.height / 2)
                keys.push({ "ch": child.sticky === true && !predictionEngine.isLetter(child.caption) ? "'" : child.caption, "x": p.x, "y": p.y,
                            "width": child.width, "height": child.height })
                items.push(child)
            } else if (child.key === Qt.Key_Space && child.languageLabel !== undefined
                       && child.languageLabel !== "" && _spacebar === null) {
                _spacebar = child
                _spacebarLabel = _findLabel(child)
            } else {
                _scan(child, root, keys, items)
            }
        }
    }

    // The text item that shows the spacebar's languageLabel.
    function _findLabel(spacebar) {
        for (var i = 0; i < spacebar.children.length; ++i) {
            var c = spacebar.children[i]
            if (c.textFormat !== undefined && c.text === spacebar.languageLabel) {
                c.textFormat = Text.StyledText
                return c
            }
        }
        return null
    }

    // Where a key is, relative to the layout, and its size.
    function _geometry(key, layout) {
        if (!key || !key.visible)
            return ""
        var p = key.mapToItem(layout, 0, 0)
        return p.x + "," + p.y + "," + key.width + "," + key.height
    }

    // At every new word, as kept geometry can go stale. Reading all keys
    // costs 2-3 ms on the phone, so two are checked and all read if either moved.
    function _updateLayout() {
        var layout = keyboard.layout
        if (!layout || layout.numpadShown === true)
            return   // the numpad hides the letter rows: keep their keys
        var started = Date.now()
        if (layout === _probeLayout && _probeFirstAt !== ""
                && _geometry(_probeFirst, layout) === _probeFirstAt
                && _geometry(_probeLast, layout) === _probeLastAt
                && (layout.keysRevision === undefined || layout.keysRevision === _probeRevision)) {
            predictionEngine.log("layout unchanged, checked in " + (Date.now() - started) + " ms")
            return
        }
        var keys = []
        var items = []
        _spacebar = null
        _spacebarLabel = null
        try {
            _scan(layout, layout, keys, items)
        } catch (e) {
            predictionEngine.log("scanning the layout failed: " + e)
        }
        predictionEngine.log("layout " + layout.languageCode + ": " + keys.length
                             + " letter keys in " + (Date.now() - started) + " ms, spacebar "
                             + (_spacebar !== null) + ", spacebar label " + (_spacebarLabel !== null))
        _digitKeys = false
        for (var i = 0; i < keys.length; ++i)
            if (_isDigit(keys[i].ch))
                _digitKeys = true
        if (predictionEngine.setKeys(keys) > 0) {
            _probeLayout = layout
            _probeFirst = items[0]
            _probeLast = items[items.length - 1]
            _probeFirstAt = _geometry(_probeFirst, layout)
            _probeLastAt = _geometry(_probeLast, layout)
            _probeRevision = layout.keysRevision !== undefined ? layout.keysRevision : -1
        } else {
            _probeLayout = null
        }
        _updateSpacebar()
    }

    // After a committed word only: while deleting, fragments can look like
    // another language.
    function _rememberLanguage() {
        var lead = predictionEngine.leadingLanguage
        if (lead !== "" && predictionEngine.confidence >= 0.7 && lead !== lastLanguageConfig.value)
            lastLanguageConfig.value = lead
    }

    // The typing language on the spacebar (italics while unsure: Jolla's
    // label switched to styled text, if found). Other scripts: BottomRow
    // shows the layout's rowsLabel.
    function _updateSpacebar() {
        if (!_spacebar || !keyboard.layout
                || (typeof keyboard.layout.rowsLabel === "string" && keyboard.layout.rowsLabel !== ""))
            return
        var lead = predictionEngine.leadingLanguage
        var unsure = predictionEngine.confidence < 0.7
        var label = typeof keyboard.layout.arrangementName === "string"
                ? keyboard.layout.arrangementName : keyboard.layout.languageCode
        if (lead !== "") {
            lead = lead.split("_")[0]   // pt_BR: pt
            label = unsure && _spacebarLabel ? "<i>" + lead + "</i>" : lead
        }
        if (_spacebar.languageLabel !== label)
            _spacebar.languageLabel = label
    }

    topItem: Component {
        TopItem {
            // The emoji button, above the suggestions (z), which are clipped at its edge.
            EmojiBarButton {
                id: emojiButton

                z: 1
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                layout: keyboard.layout
                allowed: !inputHandler.voiceActive
                // The emoji for the emoticon before the cursor, or "".
                offer: !open && inputHandler.emoticonBefore ? inputHandler.emoticonBefore.emoji : ""
                onOfferTaken: inputHandler.replaceEmoticon()
                onToggleRequested: keyboard.layout.emojiView = !keyboard.layout.emojiView
            }

            Item {
                anchors.fill: parent
                visible: inputHandler.voiceActive
                z: 2

                BackgroundItem {
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                    width: height * 1.5
                    onClicked: Voice.cancel()
                    Icon {
                        anchors.centerIn: parent
                        source: "image://theme/icon-m-dismiss"
                        highlighted: parent.highlighted
                    }
                }

                Label {
                    anchors.centerIn: parent
                    color: Theme.secondaryHighlightColor
                    font.pixelSize: Theme.fontSizeSmall
                    text: Voice.state === "finishing" ? qsTr("Finishing…")
                          : Voice.state === "paused" ? qsTr("Paused") : qsTr("Listening…")
                }
            }

            // A drag from Backspace, or the hint, over the suggestions.
            DeleteBar {
                id: deleteBar
                anchors { left: parent.left; right: emojiButton.left; top: parent.top; bottom: parent.bottom }
                z: 3
                visible: !inputHandler.voiceActive
                drag: inputHandler.deleteDrag
            }

            // No dictionary, or one to update: in an empty field, else only in an
            // empty bar. Centred with an icon, unlike a suggestion.
            BarHint {
                id: hintArea
                anchors { left: parent.left; right: emojiButton.left; top: parent.top; bottom: parent.bottom }
                visible: inputHandler._dictionaryHint !== "" && !inputHandler.voiceActive
                         && (inputHandler._emptyField || predictionList.count === 0)
                         && !deleteBar.covering && !inputHandler.deleteDrag.offering
                warning: predictionEngine.dictionaryProblem === "unusable"
                text: inputHandler._dictionaryHint
            }

            SuggestionList {
                id: predictionList

                visible: !inputHandler.voiceActive && !deleteBar.covering
                         && !inputHandler._hintFirst
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: emojiButton.left }
                endArrow: true
                handler: inputHandler
                drag: inputHandler.deleteDrag
                model: inputHandler.showApplicationSuggestions ? suggestionModel: predictionEngine
                canRemove: inputHandler.showApplicationSuggestions
                           && !!MInputMethodQuick.extensions.autoFillCanRemove

                Connections {
                    target: predictionEngine
                    onPredictionsChanged: {
                        if (!inputHandler.showApplicationSuggestions) {
                            predictionList.predictionsChanged()
                        }
                    }
                }

                Connections {
                    target: suggestionModel
                    onStringsChanged: {
                        if (inputHandler.showApplicationSuggestions) {
                            predictionList.predictionsChanged()
                        }
                    }
                }
            }
        }
    }

    verticalItem: Component {
        MiddleColumn {
            id: verticalContainer
            layout: keyboard.layout

            property int inactivePadding: Theme.paddingMedium

            DeleteColumn {
                id: deleteColumn
                anchors.fill: parent
                z: 3
                visible: !inputHandler.voiceActive
                drag: inputHandler.deleteDrag
            }

            BarHint {
                anchors.fill: parent
                visible: inputHandler._dictionaryHint !== "" && !inputHandler.voiceActive
                         && (inputHandler._emptyField || verticalList.count === 0)
                         && !deleteColumn.covering && !inputHandler.deleteDrag.offering
                stacked: true
                warning: predictionEngine.dictionaryProblem === "unusable"
                text: inputHandler._dictionaryHint
            }

            SuggestionList {
                id: verticalList
                stacked: true

                anchors.fill: parent
                visible: !inputHandler.voiceActive && !deleteColumn.covering
                         && !inputHandler._hintFirst
                handler: inputHandler
                drag: inputHandler.deleteDrag
                model: inputHandler.showApplicationSuggestions ? suggestionModel: predictionEngine
                canRemove: inputHandler.showApplicationSuggestions
                        && !!MInputMethodQuick.extensions.autoFillCanRemove

                Connections {
                    target: predictionEngine
                    onPredictionsChanged: {
                        if (!inputHandler.showApplicationSuggestions) {
                            verticalList.predictionsChanged()
                        }
                    }
                }

                Connections {
                    target: suggestionModel
                    onStringsChanged: {
                        if (inputHandler.showApplicationSuggestions) {
                            verticalList.predictionsChanged()
                        }
                    }
                }

                MouseArea {
                    height: parent.height
                    width: verticalContainer.inactivePadding
                }
                MouseArea {
                    height: parent.height
                    width: verticalContainer.inactivePadding
                    anchors.right: parent.right
                }
            }
        }
    }

    SilicaPrivate.StringListModel {
        id: suggestionModel

        propertyName: "text"
        strings: MInputMethodQuick.extensions.autoFillSuggestions || []
    }
}
