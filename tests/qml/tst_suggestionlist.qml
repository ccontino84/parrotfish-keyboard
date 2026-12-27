// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

import QtQuick 2.15
import QtTest 1.2
import Sailfish.Silica 1.0
import com.meego.maliitquick 1.0
import Parrotfish.Keyboard 1.0

// The handlers' bar (SuggestionList) with the clipboard before the
// suggestions, on Qt's in-process clipboard, in a stand-in keyboard.
Item {
    id: root
    width: 1080; height: 1000

    Item {
        id: keyboard
        property bool expandedPaste: true
        property bool _pasteDisabled: false
        property color popperBackgroundColor: "blue"
        property int gesturesCanceled: 0
        function cancelGesture() { ++gesturesCanceled }
    }
    QtObject {
        id: geometry
        property int keyHeightLandscape: 100
        property int clearPasteMargin: 50
        property int clearPasteTouchDelta: 20
        property int popperRadius: 10
        property int keyRadius: 4
    }
    QtObject { id: buttonPressEffect; function play() {} }

    ListModel { id: words }
    TextEdit { id: source; visible: false }

    Item {
        id: handler
        property var pasted: []
        signal paste(string text)
        onPaste: pasted = pasted.concat([text])
        function formatText(text) { return text }
        function select(text, index) {}
    }

    // A handler's DeleteDrag after a drag.
    QtObject {
        id: deleteDrag
        readonly property bool offering: offer !== ""
        property string offer
        property var offerSteps: []
        property int restored: 0
        function oneLine(text) { return text }
        function restore() { ++restored; offer = "" }
    }

    SuggestionList {
        id: bar
        drag: deleteDrag
        anchors { left: parent.left; right: parent.right; rightMargin: 180 }
        y: 400; height: 140
        endArrow: true
        handler: handler
        model: words
    }
    SuggestionList {
        id: column
        drag: deleteDrag
        y: 550; width: 300; height: 400
        stacked: true
        handler: handler
        model: words
    }

    TestCase {
        name: "SuggestionList"
        when: windowShown

        // An app copies `text`: Qt's clipboard, then Jolla's keyboard.
        function copy(text) {
            source.text = text
            source.selectAll()
            source.copy()
            follow(text)
        }
        // Silica's Clipboard and Jolla's keyboard after a change.
        function follow(text) {
            var changed = Clipboard.text !== text
            Clipboard.text = text
            if (changed && text !== "")
                keyboard.expandedPaste = true
            wait(30)
        }
        function suggest(list) {
            words.clear()
            for (var i = 0; i < list.length; ++i)
                words.append({ "text": list[i] })
            bar.predictionsChanged()
            column.predictionsChanged()
            wait(20)
        }
        function find(item, test) {
            if (test(item))
                return item
            for (var i = 0; i < item.children.length; ++i) {
                var found = find(item.children[i], test)
                if (found)
                    return found
            }
            return null
        }
        function clipboard(list) {
            return find(list.contentItem, function(i) { return i.olderLength !== undefined })
        }
        function label(list, text) {
            return find(clipboard(list), function(i) { return i.text === text && i.visible })
        }
        function button(list) {
            return find(clipboard(list), function(i) { return i.iconLength !== undefined && i.available !== undefined })
        }
        function arrow(list) {
            var own = list.stacked ? 180 : 90
            return find(root, function(i) {
                return i.rotation === own && i.source !== undefined && String(i.source).indexOf("icon-s-arrow") !== -1
            })
        }
        function cutterOf(list) {
            return clipboard(list).parent.parent
        }
        // Where the paste button starts, in the list.
        function buttonAt(list) {
            var p = button(list).mapToItem(list, 0, 0)
            return Math.round(list.stacked ? p.y : p.x)
        }
        function pull(list, from, distance) {
            var x = list.stacked ? 150 : from, y = list.stacked ? from : 70
            mousePress(list, x, y)
            for (var i = 1; i <= 10; ++i)
                mouseMove(list, list.stacked ? x : x + distance * i / 10, list.stacked ? y + distance * i / 10 : y, 20)
            for (i = 1; i <= 3; ++i) {   // slowing down: no flick
                wait(50)
                mouseMove(list, list.stacked ? x : x + distance - i % 2, list.stacked ? y + distance - i % 2 : y)
            }
            mouseRelease(list, list.stacked ? x : x + distance, list.stacked ? y + distance : y)
            wait(300)
            tryCompare(list, "moving", false)   // back from past the end
        }

        // Whether the list takes a pull itself: the keyboard has the others.
        function takesPull(list) {
            mousePress(list, 100, 70)
            for (var i = 1; i <= 10; ++i)
                mouseMove(list, list.stacked ? 100 : 100 + 20 * i, list.stacked ? 70 + 20 * i : 70, 20)
            var dragging = list.dragging
            mouseRelease(list, list.stacked ? 100 : 300, list.stacked ? 270 : 70)
            wait(600)
            return dragging
        }

        function hold(item) {
            mousePress(item)
            wait(1000)
            mouseRelease(item)
            wait(200)
        }

        function init() {
            keyboard._pasteDisabled = false
            ClipboardHistory.clear()
            Clipboard.text = ""
            deleteDrag.offer = ""
            deleteDrag.restored = 0
            handler.pasted = []
            suggest([])
            keyboard.expandedPaste = false
            wait(20)
        }

        function test_restsAtThePasteButton() {
            compare(button(bar).visible, false, "nothing copied")
            copy("one")
            compare(buttonAt(bar), 0)
            verify(label(bar, "one"))
            copy("two")
            copy("three")
            compare(buttonAt(bar), 0, "older entries out of sight, no suggestions")
            suggest(["alpha", "beta"])
            compare(buttonAt(bar), 0, "a few suggestions")
            suggest(["alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta", "iota", "kappa"])
            compare(buttonAt(bar), 0, "more than fit")
            keyboard.expandedPaste = false
            wait(20)
            compare(buttonAt(bar), 0, "only the icon")
            verify(!label(bar, "three"))
            suggest([])
            compare(buttonAt(bar), 0, "none again")
        }

        // After a drag from Backspace: the deleted text in the suggestions'
        // place, from the paste button to the bar's end.
        function offerItem(list) {
            return find(list.contentItem, function(i) { return i.offering !== undefined })
        }
        function offerEdges(list) {
            var item = offerItem(list), p = item.mapToItem(list, 0, 0)
            return list.stacked ? [Math.round(p.y), Math.round(p.y + item.height)]
                                : [Math.round(p.x), Math.round(p.x + item.width)]
        }
        function offer(steps) {
            deleteDrag.offerSteps = steps
            deleteDrag.offer = steps.join("")
            wait(20)
        }
        function test_deletedTextBesideTheClipboard() {
            var many = ["alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta", "iota", "kappa"]
            suggest(many)
            offer(["one ", "two"])
            compare(offerEdges(bar), [0, bar.width], "nothing copied: all of the bar")
            compare(offerEdges(column), [0, column.height])
            offer([])
            copy("older"); copy("newer")
            keyboard.expandedPaste = false
            suggest(many); suggest(many)   // the column's button is out of sight
            offer(["a long text that was deleted ", "and does not fit in the bar ", "beside the paste button ", "at all"])
            verify(button(bar).visible && button(column).visible)
            compare(buttonAt(bar), 0)
            compare(buttonAt(column), 0, "the button is back")
            compare(offerEdges(bar), [Math.round(button(bar).width), bar.width])
            compare(offerEdges(column), [Math.round(button(column).height), column.height])
            var text = find(offerItem(bar), function(i) { return i.text === deleteDrag.offer })
            var end = text.mapToItem(bar, text.width, 0).x
            compare(Math.round(end), Math.round(bar.width - 2 * Theme.paddingSmall), "up to the emoji button")
            verify(!find(bar, function(i) { return i.text === "alpha" && i.visible }), "no suggestions")
            wait(150)   // the arrow fades
            verify(!find(root, function(i) { return i.rotation === -90 && i.visible }), "nothing more to the right")
            pull(bar, 500, 400)
            verify(buttonAt(bar) > 100, "pulled by the offer: the older entries")
            compare(deleteDrag.restored, 0)
            keyboard.expandedPaste = false
            wait(20)
            mouseClick(button(bar))
            compare(handler.pasted, ["newer"])
            mouseClick(offerItem(bar))
            compare(deleteDrag.restored, 1)
            wait(20)
            verify(find(bar, function(i) { return i.text === "alpha" && i.visible }), "the suggestions again")
            compare(buttonAt(bar), 0)
        }

        // A slow field shows a drag's end only later: the bar stays under the finger.
        function test_offerDuringAPull() {
            copy("one"); copy("two"); copy("three")
            keyboard.expandedPaste = false
            suggest(["alpha", "beta", "gamma"])
            mousePress(bar, 300, 70)
            for (var i = 1; i <= 10; ++i)
                mouseMove(bar, 300 + 40 * i, 70, 20)
            verify(bar.dragging)
            var at = bar.contentX
            offer(["deleted"])
            fuzzyCompare(bar.contentX, at, 1)
            mouseRelease(bar, 700, 70)
            tryCompare(bar, "moving", false)
        }

        function test_pull() {
            copy("one"); copy("two"); copy("three")
            keyboard.expandedPaste = false
            suggest(["alpha", "beta", "gamma"])
            pull(bar, 300, 20)
            compare(keyboard.expandedPaste, false, "a short pull goes back")
            compare(buttonAt(bar), 0)
            pull(bar, 300, 400)
            compare(keyboard.expandedPaste, true)
            verify(buttonAt(bar) > 100, buttonAt(bar))
            verify(label(bar, "two") && label(bar, "one"))
            verify(label(bar, "one").mapToItem(bar, 0, 0).x < label(bar, "two").mapToItem(bar, 0, 0).x, "newest nearest")
            keyboard.expandedPaste = false   // a key
            wait(20)
            compare(buttonAt(bar), 0, "typed: back to rest")
        }

        function test_arrow_data() {
            return [{ tag: "bar", list: bar }, { tag: "column", list: column }]
        }
        function test_arrow(data) {
            var list = data.list
            copy("one")
            wait(200)
            compare(arrow(list).visible, false, "nothing older")
            compare(bar.x, 0)
            copy("two"); copy("three")
            wait(200)
            compare(arrow(list).visible, true)
            compare(bar.x, 0, "no room taken")
            var at = arrow(list).mapToItem(root, 0, 0)
            list.stacked ? list.contentY -= 30 : list.contentX -= 30
            wait(200)
            compare(arrow(list).visible, true, "still more")
            compare(arrow(list).mapToItem(root, 0, 0), at, "in its place")
            list.toRest()
            for (var i = 0; i < 3; ++i)
                pull(list, 60, 300)
            compare(arrow(list).visible, false, "the oldest in sight")
            verify(takesPull(list), "a pull at the oldest")
            compare(arrow(list).visible, false)
            list.toRest()
            wait(200)
            compare(arrow(list).visible, true)
        }

        // The texts end at the arrow, at rest the button goes up to the edge.
        function test_cutAtTheArrow() {
            copy("one"); copy("two"); copy("three")
            suggest(["alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta", "iota", "kappa"])
            var cutter = cutterOf(bar), end = arrow(bar).width
            compare(cutter.mapToItem(bar, 0, 0).x, 0, "at rest")
            bar._resting = false   // as a drag
            var positions = [bar.contentX - 40, bar.contentX + 60, 100]
            for (var i = 0; i < positions.length; ++i) {
                bar.contentX = positions[i]
                wait(150)
                compare(arrow(bar).visible, true)
                compare(cutter.clip, true)
                compare(Math.round(cutter.mapToItem(bar, 0, 0).x), end)
            }
            bar.contentX = -clipboard(bar).length
            compare(cutter.mapToItem(bar, 0, 0).x, 0, "the oldest in sight")
            compare(Math.round(clipboard(bar).mapToItem(bar, 0, 0).x), 0)
        }

        function test_endArrow() {
            var width = bar.width
            suggest(["alpha"])
            wait(200)
            var a = find(root, function(i) { return i.rotation === -90 && i.x > column.width })   // not the column's
            compare(a.visible, false, "all in sight")
            var many = []
            for (var i = 0; i < 20; ++i)
                many.push("word" + i)
            suggest(many)
            wait(200)
            compare(a.visible, true)
            compare(bar.width, width, "no room taken")
            compare(a.x + a.width, bar.x + bar.width, "at its end")
            var cutter = cutterOf(bar)
            compare(cutter.clip, true)
            compare(cutter.mapToItem(root, cutter.width, 0).x, a.x, "the texts end there")
            for (i = 0; i < 20 && a.visible; ++i)
                pull(bar, 700, -600)
            compare(a.visible, false, "the last in sight")
            bar.toRest()
            wait(200)
            compare(a.visible, true)
            bar.endArrow = false
            wait(200)
            compare(a.visible, false, "none wanted")
            bar.endArrow = true
        }

        // The clipboard's text comes and stays, the older ones don't.
        function test_mediumPull() {
            copy("one"); copy("a longer text to paste")
            keyboard.expandedPaste = false
            wait(20)
            pull(bar, 300, 400)
            compare(keyboard.expandedPaste, true)
            tryVerify(function() { return buttonAt(bar) === 0 })
            verify(label(bar, "a longer text to paste"))
        }

        // As Jolla's list: a little past the button is enough, however long
        // the text.
        function test_pullALongText() {
            copy("a text so long that it takes up half of the bar when it is shown whole")
            keyboard.expandedPaste = false
            wait(20)
            pull(bar, 300, 150)
            compare(keyboard.expandedPaste, true)
            tryVerify(function() { return buttonAt(bar) === 0 })
        }

        // The panel ends where the bar does, with its corners.
        function test_panelInSight() {
            copy("one"); copy("two"); copy("three")
            suggest(["alpha", "beta"])
            var panel = find(bar.contentItem, function(i) { return i.radius > 0 && i.color.a < 0.1 })
            var at = function() { return Math.round(panel.mapToItem(bar, 0, 0).x) }
            compare(at(), 0, "older entries out of sight")
            compare(Math.round(panel.width), Math.round(button(bar).width))
            bar.contentX -= 100
            compare(at(), 0)
            verify(panel.width > button(bar).width + 50)
            bar.contentX = 0
            compare(panel.width, 0, "all of it out of sight")
        }

        function test_pullWithNothingCopied() {
            suggest(["alpha", "beta"])
            pull(bar, 100, 300)
            compare(keyboard.expandedPaste, false)
            compare(Math.round(bar.contentX), 0)
        }

        // Held at the bar's edge, it grows into sight.
        function test_heldAtTheEdge() {
            copy("one"); copy("something rather long, half outside"); copy("three")
            suggest(["alpha", "beta", "gamma", "delta", "epsilon", "zeta", "eta", "theta"])
            pull(bar, 100, 700)
            var entry = label(bar, "something rather long, half outside").parent
            bar.contentX = entry.x - clipboard(bar).width - bar.width + 150
            mousePress(entry, 50, 70); wait(1000); mouseRelease(entry, 50, 70)
            wait(200)
            compare(clipboard(bar).held, entry)
            var end = entry.mapToItem(bar, entry.width, 0).x
            verify(end <= bar.width + 1, end)
            verify(entry.mapToItem(bar, 0, 0).x >= -1)
        }

        // A flick ends the rest, then on in steps (a flick has a top speed).
        function scrollTo(end) {
            bar.flick(-3000, 0)
            tryVerify(function() { return bar.contentX > 100 })
            bar.cancelFlick()
            for (var i = 0; i < 200 && bar.contentX < end(); ++i) {
                bar.contentX = Math.min(bar.contentX + 400, end())
                wait(1)
            }
        }
        function many() {
            var list = []
            for (var i = 0; i < 60; ++i)
                list.push("suggestion " + i)
            return list
        }
        // Where a suggestion is in the bar; -1: not there.
        function suggestionAt(text) {
            var l = find(bar.contentItem, function(i) { return i.text === text && i.list !== null })
            return l ? Math.round(l.mapToItem(bar, 0, 0).x) : -1
        }
        function test_newSuggestionsDuringAFlick() {
            copy("one")
            suggest(many())
            bar.flick(-6000, 0)
            wait(100)
            verify(bar.moving)
            suggest(["alpha", "beta"].concat(many()))
            compare(buttonAt(bar), 0)
            wait(300)
            compare(buttonAt(bar), 0, "the flick is over")
        }

        // Only what is near is made, however many there are.
        function test_manySuggestions() {
            suggest(many())
            var list = find(bar.contentItem, function(i) { return i.positionViewAtIndex !== undefined })
            var made = list.contentItem.children.length
            verify(made < 30, made)
            scrollTo(function() { return bar.contentWidth - bar.width })
            tryVerify(function() {
                var at = suggestionAt("suggestion 59")
                return at > 0 && at < bar.width
            }, 2000, "the last one is reached")
            suggest(many())
            compare(Math.round(bar.contentX), 0)
        }

        function test_backFromFarAway() {
            copy("one")
            suggest(many())
            var at = suggestionAt("suggestion 0")
            verify(at > 0, at)
            scrollTo(function() { return 4200 })
            verify(suggestionAt("suggestion 0") < 0)
            copy("two")
            compare(buttonAt(bar), 0)
            keyboard.expandedPaste = false
            wait(30)
            verify(suggestionAt("suggestion 0") > 0)
            verify(suggestionAt("suggestion 1") > suggestionAt("suggestion 0"))
        }

        // The clipboard's text gone, older ones left (here only the button's
        // request): they come, a key ends it.
        function test_olderRequested() {
            copy("one"); copy("two")
            keyboard.expandedPaste = false
            wait(20)
            clipboard(bar).olderRequested()
            tryVerify(function() { return buttonAt(bar) > 0 })
            wait(250)
            keyboard.expandedPaste = false   // a key
            wait(20)
            compare(buttonAt(bar), 0)
        }

        function test_pasteOlder() {
            copy("one"); copy("two"); copy("three")
            pull(bar, 300, 500)
            mouseClick(label(bar, "one"))
            compare(handler.pasted, ["one"])
            follow("one")
            compare(keyboard.expandedPaste, false, "pasted: only the icon")
            compare(buttonAt(bar), 0)
            compare(ClipboardHistory.preview, "one")
            compare(ClipboardHistory.older.map(function(e) { return e.label }), ["three", "two"])
            mouseClick(button(bar))
            compare(handler.pasted, ["one", "one"], "the button pastes the clipboard's")
        }

        function test_remove() {
            copy("one"); copy("two"); copy("three")
            pull(bar, 300, 500)
            var entry = label(bar, "two")
            hold(entry)
            compare(handler.pasted, [], "a long press doesn't paste")
            compare(clipboard(bar).held, entry.parent)
            verify(entry.mapToItem(bar, 0, 0).x >= 0, "in sight")
            verify(entry.parent.mapToItem(bar, entry.parent.width, 0).x <= bar.width, "the remove button too")
            mouseClick(label(bar, "two"))
            compare(clipboard(bar).held, null, "a tap closes it")
            wait(200)
            compare(handler.pasted, [])
            entry = label(bar, "two")
            hold(entry)
            mouseClick(entry.parent, entry.parent.width - 10, 70)
            compare(ClipboardHistory.older.map(function(e) { return e.label }), ["one"])
            compare(ClipboardHistory.preview, "three")
        }

        function test_clearAll() {
            copy("one"); copy("two")
            var b = button(bar)
            mousePress(b, 10, 70); wait(1000)
            mouseRelease(b, 10, 70)
            compare(ClipboardHistory.older.length, 1, "lifted on the button: nothing")
            mousePress(b, 10, 70); wait(1000)
            mouseMove(b, 30, -40)
            mouseRelease(b, 30, -40)
            compare(ClipboardHistory.older.length, 0)
            compare(ClipboardHistory.preview, "")
        }

        function test_historyOff() {
            copy("one"); copy("two")
            pull(bar, 300, 500)
            verify(label(bar, "one") !== null)
            ClipboardHistory.keepsOlder = false
            wait(30)
            verify(label(bar, "one") === null, "gone at once")
            compare(clipboard(bar).olderLength, 0)
            copy("three")
            compare(clipboard(bar).olderLength, 0)
            mouseClick(button(bar))
            compare(handler.pasted, ["three"], "the button pastes as before")
            ClipboardHistory.keepsOlder = true
        }

        function times(list) {
            var found = []
            function search(item) {
                if (item.until !== undefined && item.label === undefined && item.visible)
                    found.push(item)
                for (var i = 0; i < item.children.length; ++i)
                    search(item.children[i])
            }
            search(clipboard(list))
            return found
        }
        function test_secretTime() {
            copy("one")
            compare(times(bar).length, 0, "a plain text: no time")
            ClipboardHistory.secretField = true
            copy("hunter2")
            ClipboardHistory.secretField = false
            compare(times(bar).length, 1)
            compare(times(column).length, 1)
            var left = times(bar)[0], full = left.width
            verify(full > button(bar).width * 0.95 && full <= button(bar).width, "nearly full: " + full)
            tryVerify(function() { return left.width < full - 1 }, 3000, "it runs out")
            keyboard.expandedPaste = false
            tryVerify(function() { return left.visible && left.width > 0 && left.width < 100 }, 1000, "the icon alone")
            copy("three")
            pull(bar, 300, 500)
            compare(times(bar).length, 1, "the older one keeps it")
            var entry = label(bar, "\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022").parent
            compare(times(bar)[0].parent, entry)
            verify(times(bar)[0].width > entry.width * 0.8 && times(bar)[0].width < entry.width)
        }

        function test_pasteDisabled() {
            copy("one"); copy("two")
            keyboard._pasteDisabled = true
            wait(20)
            compare(button(bar).visible, false)
            compare(clipboard(bar).olderLength, 0)
        }

        function test_column() {
            copy("one"); copy("two"); copy("three")
            compare(buttonAt(column), 0)
            suggest(["alpha", "beta"])
            compare(buttonAt(column), 0, "just copied: the button stays")
            wait(1100)
            suggest(["alpha", "beta"])
            compare(buttonAt(column), 0, "all fits")
            suggest(["alpha", "beta", "gamma", "delta", "epsilon", "zeta"])
            compare(buttonAt(column), -100, "the suggestions' start")
            pull(column, 60, 330)
            verify(buttonAt(column) >= 100, buttonAt(column))
            hold(label(column, "two"))
            mouseClick(label(column, "two").parent, 290, 50)
            compare(ClipboardHistory.older.map(function(e) { return e.label }), ["one"], "removed")
            pull(column, 60, 330)
            mouseClick(label(column, "one"))
            compare(handler.pasted, ["one"])
        }
    }
}
