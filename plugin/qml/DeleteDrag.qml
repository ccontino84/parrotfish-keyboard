// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// A drag from Backspace (layouts/parrotfish/BackspaceDrag.qml) deleting
// live in the field. Some apps report the field late or ignore a change:
// a change waits for the last one's report, nothing is written on a guess.
import QtQuick 2.6
import com.meego.maliitquick 1.0
import "emojiutil.js" as EmojiUtil
import "fieldtext.js" as FieldText

QtObject {
    id: drag

    property bool dragging: false
    // What the bar shows: the deleted text, and some text before it.
    property string marked: ""
    property string context: ""
    property int count: 0
    // The same, one step each, for the split keyboard's middle column: two
    // steps before the cut, then the first marked ones ({ text, marked }).
    property var tokens: []
    // The bar's hint (Backspace held).
    property bool hinting: false
    readonly property string hintText: qsTr("Drag to delete words")
    // The host handler's active: false dismisses the offer.
    property bool active: true
    onActiveChanged: if (!active) dismiss()
    // After a drag, what it deleted (and its steps, for the column), offered
    // back until a key, a pick, another drag or another text in the field.
    property string offer: ""
    property var offerSteps: []
    readonly property bool offering: offer !== "" && !dragging && !_finishing
    // A preview or the hint: the views cover the suggestions and the clipboard.
    readonly property bool showing: count > 0 || hinting
    // The pending text the drag deleted, and the text it left before the cursor.
    property string _offerPending: ""
    property string _offerBefore: ""

    // The handler shows (true) or hides its pending text in the field.
    signal showPending(bool shown)
    // The text before the pending text changed in the field.
    signal fieldChanged()
    // The drag ended having marked something: pending, the pending text
    // left ("" none); before, the text before it at the start; remaining,
    // what is left of that; sure, the field showed it (else it follows).
    signal ended(var gone)
    // A debug log line (no text, lengths only).
    signal note(string message)
    // restore() committed what the drag deleted from the text before the
    // pending text; the handler takes `pending` back; `before`: the text now.
    signal restored(string pending, string before)

    // The text before the pending text, and the pending text.
    property string _before: ""
    property string _pending: ""
    // Where each step starts, from the end: _cuts[0] is the text's length.
    property var _cuts: []
    // What the field shows, as sent: that many characters of _before, and
    // the pending text or not. _target: where the finger wants the text to end.
    property int _committed: 0
    property bool _pendingVisible: false
    property int _target: 0
    // The field reported what was sent; else nothing more is sent until it
    // has reported and gone quiet (_quietTimer), then it is taken as it is.
    property bool _inSync: true
    property var _lastReport: null
    property bool _sending: false
    // After Backspace repeated: each report is the text, until quiet.
    property bool _rebasing: false
    // The finger has lifted, the field not yet shown the end.
    property bool _finishing: false

    property Connections _focus: Connections {
        target: MInputMethodQuick
        onFocusTargetChanged: drag.stop()
    }

    property Timer _quietTimer: Timer {
        interval: 300
        onTriggered: drag._quiet()
    }

    // A report comes as two signals (text, cursor): the next change after both.
    property Timer _syncLater: Timer {
        interval: 0
        onTriggered: drag._sync()
    }

    property Timer _finishTimer: Timer {
        interval: 2000
        onTriggered: {
            drag.note("drag: the field never showed the end, left as it is")
            drag._finishing = false
            drag._quietTimer.stop()
        }
    }

    // settle: Backspace has repeated, its last deletions may still be on
    // their way to the field.
    function begin(before, pending, settle) {
        abandon()
        dismiss()
        _syncLater.stop()
        // Apps that show the pending text in their text.
        if (pending !== "" && before.slice(-pending.length) === pending)
            before = before.slice(0, -pending.length)
        _pending = pending
        _rebase(before)
        _pendingVisible = pending !== ""
        _rebasing = !!settle
        _inSync = !settle
        _lastReport = null
        if (_rebasing)
            _quietTimer.restart()
        count = 0
        marked = ""
        context = ""
        tokens = []
        dragging = before + pending !== ""
        return dragging
    }

    function _rebase(before) {
        _before = before
        var text = before + _pending
        _cuts = [text.length]
        if (_pending !== "")
            _cuts.push(before.length)
        _committed = before.length
        _target = text.length
    }

    // Deletes `n` steps (fewer if the text ends first); returns the number
    // marked, -1 once the drag has ended.
    function mark(n) {
        if (!dragging)
            return -1
        n = _mark(n)
        _sync()
        return n
    }

    function _mark(n) {
        var text = _before + _pending
        var cuts = _cuts
        while (cuts.length <= n && cuts[cuts.length - 1] > 0)
            cuts.push(_unitStart(text, cuts[cuts.length - 1]))
        _cuts = cuts
        n = Math.max(0, Math.min(n, cuts.length - 1))
        var cut = cuts[n]
        _target = cut
        count = n
        marked = text.substring(cut)
        context = n > 0 ? text.substring(Math.max(0, cut - 100), cut) : ""
        tokens = n > 0 ? _tokens(text, cuts, n) : []
        return n
    }

    // Text for one line of a view: line breaks as ↵.
    function oneLine(text) {
        return text.replace(/ *(?:\r\n|[\n\r\u2028\u2029]) */g, " \u21b5 ")
    }

    function _tokens(text, cuts, n) {
        var starts = [cuts[n]]
        while (starts.length <= 2 && starts[0] > 0)
            starts.unshift(_unitStart(text, starts[0]))
        var tokens = []
        for (var i = 0; i + 1 < starts.length; ++i)
            tokens.push({ "text": text.substring(starts[i], starts[i + 1]), "marked": false })
        for (i = n; i > 0 && i > n - 40; --i)   // more than the column shows
            tokens.push({ "text": text.substring(cuts[i], cuts[i - 1]), "marked": true })
        return tokens
    }

    // Ends the drag (ended()); the field follows if it hasn't shown it yet.
    function end() {
        if (!dragging)
            return
        var text = _before + _pending
        var done = _inSync && _target === _shown()
        if (!done) {
            note("drag: ended before the field showed it: " + (text.length - _target) + " of "
                 + text.length + " to go, " + (text.length - _shown()) + " sent")
            // The pending text as the handler now has it, at once.
            var keep = _target > _before.length
            if (keep !== _pendingVisible && (!keep || _committed === _before.length)) {
                _pendingVisible = keep
                showPending(keep)
            }
            _finishing = true
            _finishTimer.restart()
        }
        dragging = false
        var gone = null
        if (_target < text.length) {
            var remaining = _before.substring(0, Math.min(_target, _before.length))
            gone = {"pending": _target > _before.length ? _pending : "", "before": _before,
                    "remaining": remaining, "sure": done}
            if (/\S/.test(text.substring(remaining.length))) {
                offer = text.substring(remaining.length)
                offerSteps = tokens.filter(function(t) { return t.marked }).map(function(t) { return t.text })
                _offerPending = gone.pending === "" ? _pending : ""
                _offerBefore = remaining
            }
        }
        count = 0
        marked = ""
        context = ""
        tokens = []
        if (gone !== null)
            ended(gone)
    }

    // Another key, a pick or a paste; appReset: the app's reset, after which
    // the field is still followed (only what it shows is acted on).
    function stop(appReset) {
        end()
        if (appReset !== true) {
            abandon()
            dismiss()
        }
    }

    // Puts back what the drag deleted: one commit (the safe change in every
    // app), the pending text through the handler (restored()).
    function restore() {
        if (!offering)
            return
        var pending = _offerPending
        var text = offer.substring(0, offer.length - pending.length)
        var before = _offerBefore
        dismiss()
        note("drag: " + (text.length + pending.length) + " characters restored")
        if (text !== "")
            MInputMethodQuick.sendCommit(text)
        restored(pending, before + text)
    }

    function dismiss() {
        offer = ""
        offerSteps = []
        _offerPending = ""
        _offerBefore = ""
    }

    function abandon() {
        if (_finishing && _target > _before.length && !_pendingVisible) {
            _pendingVisible = true
            showPending(true)   // the handler has it as the word being typed
        }
        _finishing = false
        _rebasing = false
        _finishTimer.stop()
        _quietTimer.stop()
    }

    function _shown() {
        return _pendingVisible ? _before.length + _pending.length : _committed
    }

    // The field's text before the cursor, reported while dragging.
    function fieldReported(textBefore) {
        if (offer !== "" && !dragging && !_finishing && textBefore.slice(-100) !== _offerBefore.slice(-100))
            dismiss()   // the cursor moved, or another field
        if (!dragging && !_finishing)
            return
        if (_pendingVisible && _pending !== "" && textBefore.slice(-_pending.length) === _pending)
            textBefore = textBefore.slice(0, -_pending.length)
        if (_rebasing) {
            if (textBefore !== _before) {
                _rebase(textBefore)
                _mark(count)
            }
            _quietTimer.restart()
            return
        }
        if (textBefore.slice(-100) === _before.substring(0, _committed).slice(-100)) {
            _lastReport = null
            _quietTimer.stop()
            if (_finishing && _target === _shown())
                abandon()   // caught up
            else if (!_inSync)
                _syncLater.restart()
            _inSync = true
            return
        }
        _lastReport = textBefore
        _inSync = false
        _quietTimer.restart()
    }

    // The field reported, then nothing for a while: take it as it is.
    function _quiet() {
        if (_rebasing) {
            _rebasing = false
            _inSync = true
            _sync()
            return
        }
        if (_inSync)
            return
        if (_lastReport === null) {
            note("drag: no report yet, the bar alone follows")
            return
        }
        var at = _locate(_lastReport)
        note("drag: the field shows " + _lastReport.length + " characters before the cursor, "
             + _committed + " sent" + (at < 0 ? ": no step, nothing more sent" : ", step at " + at))
        _lastReport = null
        if (at < 0) {
            if (_finishing)
                abandon()
            return
        }
        _committed = at
        _inSync = true
        _sync()
    }

    // How much of _before the field shows: a step's start, or -1.
    function _locate(textBefore) {
        var tail = textBefore.slice(-100)
        for (var i = 0; i < _cuts.length; ++i) {
            var c = Math.min(_cuts[i], _before.length)
            if (_before.substring(0, c).slice(-100) === tail)
                return c
        }
        return -1
    }

    function _sync() {
        if (!_inSync || _sending || _target === _shown())
            return
        _show(_target)
    }

    // The field to end at `cut`: one message for the text before the
    // pending text (fast in Android apps, which also delete an emoji whole).
    function _show(cut) {
        var before = _before
        var had = _committed
        var want = Math.min(cut, before.length)
        var pendingWanted = cut > before.length
        // The app may report at once (re-entering fieldReported).
        _sending = true
        if (want !== had) {
            _inSync = false
            _quietTimer.restart()
        }
        if (_pendingVisible && (!pendingWanted || want !== had)) {
            _pendingVisible = false
            showPending(false)
        }
        _committed = want
        if (want < had)
            _remove(before.substring(0, had), had - want)
        else if (want > had)
            MInputMethodQuick.sendCommit(before.substring(had, want))
        if (want !== had)
            fieldChanged()
        if (pendingWanted && !_pendingVisible) {
            _pendingVisible = true
            showPending(true)
        }
        _sending = false
        _sync()
    }

    // Deletes the last `n` characters of `text`, the text before the cursor.
    // Android apps drop an empty commit: the character before stays as the
    // commit's text.
    function _remove(text, n) {
        var rest = text.length - n
        // A line break as the commit's text may be taken as Enter: as at the start.
        if (rest > 0 && !/[\n\r\u2028\u2029]/.test(text.charAt(rest - 1))) {
            var keep = text.substring(rest - EmojiUtil.codePointBefore(text, rest).length, rest)
            MInputMethodQuick.sendCommit(keep, -(n + keep.length), n + keep.length)
            return
        }
        // At the start or after a line break: all but the first character, then it.
        var gone = text.substring(rest)
        var first = gone.substring(0, gone.length >= 2 && EmojiUtil.codePointBefore(gone, 2).length === 2 ? 2 : 1)
        if (n > first.length)
            MInputMethodQuick.sendCommit(first, -n, n)
        MInputMethodQuick.sendKey(Qt.Key_Backspace, 0, "\b", Maliit.KeyClick)
    }

    // Where the step that ends at `end` starts: the spaces before `end`, and
    // before them a chunk that starts with a sign (an emoticon such as :-) or
    // :D, a tag), else the signs and the word before them (or one Han or kana
    // character).
    function _unitStart(text, end) {
        var i = end
        while (i > 0 && /\s/.test(text.charAt(i - 1)))
            --i
        var chunk = i
        while (chunk > 0 && !/\s/.test(text.charAt(chunk - 1)) && _singleAt(text, chunk) === 0)
            --chunk
        if (chunk < i && (chunk === 0 || /\s/.test(text.charAt(chunk - 1))) && _isSeparator(text.charAt(chunk)))
            return chunk
        while (i > 0 && _isSeparator(text.charAt(i - 1)))
            --i
        if (i === 0)
            return 0
        var single = _singleAt(text, i)
        if (single > 0)
            return i - single
        while (i > 0 && (!_isSeparator(text.charAt(i - 1)) || FieldText.middleDotInWord(text, i - 1)) && _singleAt(text, i) === 0)
            --i
        return i
    }

    function _isSeparator(c) {
        if (/\s/.test(c))
            return true
        var code = c.charCodeAt(0)
        if (code < 0x80)
            return "!\"#$%&()*+,./:;<>=?@[\\]^_\u0060{|}~".indexOf(c) >= 0   // ' and - join words
        return c === "¡" || c === "«" || c === "·" || c === "»" || c === "¿"
                || (code >= 0x2010 && code <= 0x205E)    // dashes, quotes, ellipsis
                || (code >= 0x3000 && code <= 0x303F)    // 、。「」 and the ideographic space
                || (code >= 0xFF01 && code <= 0xFF0F) || (code >= 0xFF1A && code <= 0xFF20)
                || (code >= 0xFF3B && code <= 0xFF40) || (code >= 0xFF5B && code <= 0xFF65)
    }

    // The length (1 or 2) of the Han or kana character that ends at `end`, else 0.
    function _singleAt(text, end) {
        var code = text.charCodeAt(end - 1)
        if ((code >= 0x3040 && code <= 0x30FF) || (code >= 0x3400 && code <= 0x4DBF)
                || (code >= 0x4E00 && code <= 0x9FFF) || (code >= 0xF900 && code <= 0xFAFF))
            return 1
        if (code >= 0xDC00 && code <= 0xDFFF && end >= 2) {
            var high = text.charCodeAt(end - 2)
            if (high >= 0xD840 && high <= 0xD88F)    // Han extensions B to H
                return 2
        }
        return 0
    }
}
