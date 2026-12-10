// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

import QtQuick 2.15
import QtTest 1.2
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0
import com.meego.maliitquick 1.0
import com.jolla.keyboard 1.0
import "handlers"

// The Chinese handler (handler/ParrotfishCjkHandler.qml) with the real
// plugin, helper and pinyin data (run-cjk.sh): keys tapped by calling
// handleKeyClick(); the helper answers a few milliseconds later.
Item {
    id: root

    component Key: Item {
        property int keyType: KeyType.CharacterKey
        property string text
        property int key: 0
    }
    Component { id: keyComponent; Key {} }
    // Jolla's KeyboardGeometry, as far as the handler uses it.
    QtObject { id: geometry; property real keyHeightLandscape: 60; property real middleBarWidth: 120 }

    Item {
        id: keyboard
        width: 480
        height: 400
        property Item layout: Item {
            property string type: "parrotfish_pinyin"
            property bool emojiView: false
            property bool useTopItem: true
            property string used: ""
            function emojiUsed(emoji) { used = emoji }
        }
        property bool chineseOverrideForEnter: false
        readonly property real currentLayoutHeight: 360
        property bool portraitMode: true
        ParrotfishCjkHandler { id: handler; active: true }
    }

    Key { id: space; key: Qt.Key_Space; text: " "; keyType: KeyType.FunctionKey }
    Key { id: backspaceKey; key: Qt.Key_Backspace; keyType: KeyType.FunctionKey }
    Key { id: enter; key: Qt.Key_Return; keyType: KeyType.FunctionKey }

    TestCase {
        name: "cjkhandler"
        when: windowShown

        property var engine: handler.children.length ? findEngine() : null

        function findEngine() {
            for (var i = 0; i < handler.data.length; ++i)
                if (handler.data[i] && handler.data[i].candidateCount !== undefined)
                    return handler.data[i]
            return null
        }

        // Taps a key; true if the handler took it.
        function tap(k) {
            if (typeof k === "string")
                k = keyComponent.createObject(root, { text: k })
            handler.pressedKey = k
            return handler.handleKeyClick()
        }
        function typeLetters(s) {
            for (var i = 0; i < s.length; ++i)
                verify(tap(s[i]), "letter " + s[i] + " taken")
        }
        function lastPreedit() {
            var p = MInputMethodQuick.preedits
            return p.length ? p[p.length - 1][0] : "(none)"
        }
        function waitIdle() {
            // The helper answers each request in a few ms.
            wait(150)
        }

        function init() {
            MInputMethodQuick.insertsCommits = false
            MInputMethodQuick.contentType = 0
            MInputMethodQuick.hiddenText = false
            MInputMethodQuick.extensions = ({})
            MInputMethodQuick.focusTargetChanged(true)
            MInputMethodQuick.surroundingText = ""
            MInputMethodQuick.cursorPosition = 0
            handler.reset()
            waitIdle()
            MInputMethodQuick.preedits = []
            MInputMethodQuick.committedText = ""
        }

        function initTestCase() {
            verify(findEngine() !== null, "the engine")
            // The first start of the helper loads the data.
            tryVerify(function() { tap("a"); return findEngine().composing }, 5000)
            handler.reset()
        }

        // The helper quits when idle (3 s here): the next key waits for it
        // within its press, letters pending or not.
        function test_keysAfterAnIdleExit() {
            typeLetters("nihao")
            tryCompare(root, "_preedit", "nihao", 3000)
            wait(4500)
            verify(tap(space))
            compare(MInputMethodQuick.committedText, "你好")
            wait(4500)
            verify(tap("n"))
            verify(findEngine().rowCount() > 0, "candidates within the key press")
        }

        // Pinyin letters at the cursor are taken back, shown as they were.
        function setField(text, cursor) {
            MInputMethodQuick.surroundingText = text
            MInputMethodQuick.cursorPosition = cursor
        }

        function test_takeBackSpaceConvertsEnterKeeps() {
            setField("ok nihao", 8)
            tryVerify(function() { return findEngine().composing }, 3000)
            var p = MInputMethodQuick.preedits
            compare(p[p.length - 1].slice(0, 3), ["nihao", -5, 5], "replaces them, as they were")
            verify(findEngine().rowCount() > 0, "their candidates")
            verify(tap(space))
            tryCompare(MInputMethodQuick, "committedText", "你好", 3000)
            MInputMethodQuick.committedText = ""
            setField("", 0)
            wait(600)   // past our own commit
            setField("ok nihao", 8)
            tryVerify(function() { return findEngine().composing }, 3000)
            verify(tap(enter))
            tryCompare(MInputMethodQuick, "committedText", "nihao", 3000)
        }

        // A tap elsewhere: the app commits the preedit as shown. Unspaced, it
        // comes back whole.
        function test_interruptedPinyinComesBackWhole() {
            typeLetters("nihao")
            tryCompare(root, "_preedit", "nihao", 3000)
            handler.reset()
            wait(600)   // past our own preedit
            setField("nihao", 5)
            tryVerify(function() { return findEngine().composing }, 3000)
            var p = MInputMethodQuick.preedits
            compare(p[p.length - 1].slice(0, 3), ["nihao", -5, 5], "all five letters")
        }

        // Shown again, the handler staying active: the field reports nothing new.
        function test_takeBackWhenTheKeyboardIsShownAgain() {
            MInputMethodQuick.active = false
            setField("nihao", 5)
            wait(700)
            MInputMethodQuick.active = true
            tryVerify(function() { return findEngine().composing }, 3000)
        }

        // Reopened: the field reports nothing new.
        function test_takeBackWhenTheKeyboardOpens() {
            handler.active = false
            setField("nihao", 5)
            wait(700)
            verify(!findEngine().composing)
            handler.active = true
            tryVerify(function() { return findEngine().composing }, 3000)
        }

        function test_takeBackConvertsOnAPick() {
            setField("nihao", 5)
            tryVerify(function() { return findEngine().composing }, 3000)
            tryVerify(function() { return findEngine().rowCount() > 0 }, 3000)
            handler.select("", 0)
            tryCompare(MInputMethodQuick, "committedText", "你好", 3000)
        }

        function test_noTakeBack() {
            setField("Hello", 5)
            wait(700)
            verify(!findEngine().composing, "after a capital")
            setField("nihaoma", 5)
            wait(700)
            verify(!findEngine().composing, "inside a word")
            setField("", 0)
            typeLetters("nihao")
            verify(tap(enter))
            compare(MInputMethodQuick.committedText, "nihao")
            setField("nihao", 5)   // the app reports the raw commit
            wait(700)
            verify(!findEngine().composing, "not our own commit")
        }

        // A new download (its version file, then the settings' stamp): the
        // helper starts again, the pending letters replayed.
        function test_dataChangedMidWord() {
            typeLetters("ni")
            tryCompare(root, "_preedit", "ni", 3000)
            var version = new XMLHttpRequest()
            version.open("PUT", Qt.resolvedUrl("data/version"), false)
            version.send("test")
            Dconf.values = { "/apps/parrotfish-keyboard/dictionaries-changed": "1" }
            typeLetters("hao")
            tryCompare(root, "_preedit", "nihao", 3000)
            verify(tap(space))
            tryCompare(MInputMethodQuick, "committedText", "你好", 3000)
            Dconf.values = {}
        }

        // Backspace outside a composition: the deleted text no longer ranks
        // the next candidates, and its next words go.
        function test_backspaceForgetsTheContext() {
            var e = findEngine()
            function texts() {
                var out = []
                for (var i = 0; i < e.rowCount(); ++i)
                    out.push(e.data(e.index(i, 0), 257))
                return out
            }
            function pickShi() {
                typeLetters("shi")
                tryVerify(function() { return texts().indexOf("十") >= 0 }, 3000)
                handler.select("", texts().indexOf("十"))
                tryVerify(function() { return !e.composing }, 3000)
            }
            pickShi()
            handler.reset()
            typeLetters("shi")
            tryVerify(function() { return e.rowCount() > 0 }, 3000)
            var fresh = texts()[0]
            handler.reset()
            pickShi()
            tryVerify(function() { return e.rowCount() > 0 }, 3000)   // its next words
            tap(backspaceKey)   // goes to the app: nothing composing
            compare(e.rowCount(), 0, "no next words for the deleted text")
            typeLetters("shi")
            tryVerify(function() { return e.rowCount() > 0 }, 3000)
            compare(texts()[0], fresh, "ranked without the deleted 十")
        }

        // Cleared in the settings (the files deleted, then the stamp): the
        // running helper forgets it too, instead of saving it back.
        function test_clearedLearningIsForgotten() {
            var e = findEngine()
            var stamp = 0
            function texts() {
                var out = []
                for (var i = 0; i < e.rowCount(); ++i)
                    out.push(e.data(e.index(i, 0), 257))
                return out
            }
            function clear() {
                var learned = Qt.createQmlObject("import Parrotfish.Keyboard 1.0; LearnedWords {}", root)
                learned.clearLanguage("zh-Hans")
                learned.destroy()
                Dconf.values = { "/apps/parrotfish-keyboard/learning-changed": String(++stamp) }
            }
            function first() {
                handler.reset()
                typeLetters("shi")
                tryVerify(function() { return e.rowCount() > 0 }, 3000)
                var f = texts()[0]
                handler.reset()
                return f
            }
            clear()
            var fresh = first()
            verify(fresh !== "十", "十 is not first unlearned")
            typeLetters("shi")
            tryVerify(function() { return texts().indexOf("十") >= 0 }, 3000)
            handler.select("", texts().indexOf("十"))
            tryVerify(function() { return !e.composing }, 3000)
            compare(first(), "十", "learned")
            clear()
            compare(first(), fresh, "forgotten")
            Dconf.values = {}
        }

        function test_learningFollowsTheSharedSetting() {
            var e = findEngine()
            var expected = { "on": true, "privacy": false, "off": false }
            for (var v in expected) {
                Dconf.values = { "/apps/parrotfish-keyboard/learning": v }
                compare(e.learning, expected[v], v)
            }
            Dconf.values = {}
            compare(e.learning, true, "on by default")
        }

        function test_spaceTakesTheFirst() {
            typeLetters("nihao")
            tryCompare(root, "_preedit", "nihao", 3000)
            var e = findEngine()
            tryVerify(function() { return e.rowCount() > 0 }, 3000)
            verify(keyboard.chineseOverrideForEnter, "Enter shows 输入")
            verify(tap(space))
            tryCompare(MInputMethodQuick, "committedText", "你好", 3000)
            tryVerify(function() { return !keyboard.chineseOverrideForEnter }, 3000)
            verify(!tap(space), "Space with nothing pending goes to the app")
        }

        // Android apps reset the input method on a preedit that comes after
        // the key press: everything reaches the app within it.
        function test_withinTheKeyPress() {
            verify(tap("n"))
            compare(_preedit, "n")
            verify(tap("i"))
            compare(_preedit, "ni")
            verify(tap(space))
            compare(MInputMethodQuick.committedText, "你")
        }

        // One preedit per change, none on a reset: some Android apps reset
        // the input method on a preedit sent again.
        function test_preeditOncePerChange() {
            verify(tap("n"))
            compare(MInputMethodQuick.preedits.length, 1)
            verify(tap("i"))
            compare(MInputMethodQuick.preedits.length, 2)
            handler.reset()
            compare(MInputMethodQuick.preedits.length, 2, "nothing sent on a reset")
        }

        function test_enterTypesTheLetters() {
            typeLetters("nihao")
            verify(tap(enter))
            tryCompare(MInputMethodQuick, "committedText", "nihao", 3000)
        }

        function test_signAfterTheFirst() {
            typeLetters("nihao")
            waitIdle()
            verify(tap("，"))
            tryCompare(MInputMethodQuick, "committedText", "你好，", 3000)
            verify(!tap("。"), "a sign with nothing pending goes to the app")
        }

        function test_backspace() {
            typeLetters("ni")
            waitIdle()
            verify(tap(backspaceKey))
            tryCompare(root, "_preedit", "n", 3000)
            verify(tap(backspaceKey))
            tryCompare(root, "_preedit", "", 3000)
            verify(!findEngine().composing)
            verify(!tap(backspaceKey), "Backspace with nothing pending goes to the app")
        }

        function test_partialSelection() {
            typeLetters("womenyiqi")
            var e = findEngine()
            tryVerify(function() { return e.rowCount() > 1 }, 3000)
            waitIdle()
            var index = -1
            for (var i = 0; i < e.rowCount(); ++i)
                if (e.data(e.index(i, 0), Qt.UserRole + 1) === "我们")
                    index = i
            verify(index >= 0, "我们 offered")
            handler.select("我们", index)
            tryCompare(root, "_preedit", "我们yiqi", 3000)
            verify(tap(space))
            tryCompare(MInputMethodQuick, "committedText", "我们一起", 3000)
        }

        function test_nextWords() {
            typeLetters("nihao")
            waitIdle()
            tap(space)
            var e = findEngine()
            tryVerify(function() { return e.predicting && e.rowCount() > 0 }, 3000)
            var first = e.data(e.index(0, 0), Qt.UserRole + 1)
            MInputMethodQuick.committedText = ""
            handler.select(first, 0)
            compare(MInputMethodQuick.committedText, first)
        }

        function test_latinFields_data() {
            return [
                { tag: "hidden", hidden: true, type: 0, hints: -1 },
                { tag: "email", hidden: false, type: 3, hints: -1 },
                { tag: "url", hidden: false, type: 4, hints: -1 },
                { tag: "sensitive", hidden: false, type: 0, hints: 0x2 },
                { tag: "user name", hidden: false, type: 0, hints: 0x44 },
            ]
        }
        function test_latinFields(data) {
            MInputMethodQuick.hiddenText = data.hidden
            MInputMethodQuick.contentType = data.type
            if (data.hints >= 0)
                MInputMethodQuick.extensions = ({ "maliit-inputmethod-hints": data.hints })
            verify(!tap("a"), "typed as it is")
            waitIdle()
            compare(MInputMethodQuick.preedits.length, 0)
        }

        function test_shownPasswordStaysLatin() {
            MInputMethodQuick.hiddenText = true
            verify(!tap("a"))
            MInputMethodQuick.hiddenText = false
            verify(!tap("b"), "still Latin after show password")
            MInputMethodQuick.focusTargetChanged(true)
            verify(tap("c"), "a new field converts")
        }

        function test_noPredictionsStillConverts() {
            MInputMethodQuick.extensions = ({ "maliit-inputmethod-hints": 0x40 })
            verify(tap("a"))
        }

        function test_paste() {
            MInputMethodQuick.committedText = ""
            handler.paste("abc")
            compare(MInputMethodQuick.committedText, "abc")
            typeLetters("nihao")
            waitIdle()
            MInputMethodQuick.committedText = ""
            handler.paste("xyz")
            tryCompare(MInputMethodQuick, "committedText", "nihaoxyz", 3000)
        }

        function test_capitalGoesThrough() {
            verify(!tap("A"), "a capital with nothing pending is typed as it is")
        }

        function findGrid() {
            for (var i = 0; i < keyboard.children.length; ++i)
                if (keyboard.children[i].cellWidth !== undefined)
                    return keyboard.children[i]
            return null
        }

        function test_gridPicks() {
            typeLetters("nihao")
            tryVerify(function() { return findEngine().rowCount() > 1 }, 3000)
            compare(findGrid(), null)
            handler.gridOpen = true
            verify(findGrid() !== null, "the grid over the layout")
            compare(findGrid().closeRowHeight, 0, "closed from the bar outside the split")
            compare(findGrid().y, keyboard.height - keyboard.currentLayoutHeight + Theme.itemSizeSmall, "under the bar")
            compare(findGrid().y + findGrid().height, keyboard.height, "down to the bottom")
            compare(findGrid().columns, 5, "portrait")
            findGrid().picked(0)
            tryCompare(MInputMethodQuick, "committedText", "你好", 3000)
            verify(!handler.gridOpen)
            compare(findGrid(), null)
        }

        function findLabel(item, text) {
            if (item.text === text && item.font !== undefined)
                return item
            for (var i = 0; i < item.children.length; ++i) {
                var found = findLabel(item.children[i], text)
                if (found)
                    return found
            }
            return null
        }

        // Bold: takes all the pinyin typed.
        function test_wholeCandidatesBold() {
            typeLetters("nihao")
            tryVerify(function() { return findEngine().rowCount() > 1 }, 3000)
            handler.gridOpen = true
            var grid = findGrid()
            tryVerify(function() { return findLabel(grid, "你") !== null }, 3000)
            verify(findLabel(grid, "你好").font.bold, "你好")
            verify(!findLabel(grid, "你").font.bold, "你")
            handler.gridOpen = false
        }

        function test_gridStaysOpenWithPinyinLeft() {
            typeLetters("womenyiqi")
            tryVerify(function() { return findEngine().rowCount() > 1 }, 3000)
            handler.gridOpen = true
            var grid = findGrid()
            tryVerify(function() { return findLabel(grid, "我们") !== null }, 3000)
            grid.picked(findLabel(grid, "我们").parent.index)
            verify(handler.gridOpen, "yiqi left")
            verify(findGrid() !== null)
            tryVerify(function() { return findLabel(findGrid(), "一起") !== null }, 3000)
            findGrid().picked(findLabel(findGrid(), "一起").parent.index)
            tryCompare(MInputMethodQuick, "committedText", "我们一起", 3000)
            verify(!handler.gridOpen, "nothing left")
        }

        function test_gridClosesWithNothingPending() {
            typeLetters("ni")
            tryVerify(function() { return findEngine().rowCount() > 1 }, 3000)
            handler.gridOpen = true
            verify(findGrid() !== null)
            verify(tap(enter))
            tryCompare(MInputMethodQuick, "committedText", "ni", 3000)
            verify(!handler.gridOpen)
            compare(findGrid(), null)
        }

        function test_emojiFromThePanel() {
            keyboard.layout.emojiView = true
            keyboard.layout.used = ""
            verify(!tap("😀"), "typed by the keyboard")
            compare(keyboard.layout.used, "😀")
            keyboard.layout.emojiView = false
        }

        // Drag from Backspace: the composition is the first step, then one
        // character at a time. The composition is hidden, shown again on the
        // way back, gone once the drag ends past it.
        function test_dragComposition() {
            setField("你好", 2)
            typeLetters("shijie")
            tryVerify(function() { return engine.composing && lastPreedit() === "shijie" }, 3000)
            MInputMethodQuick.sentKeys = []
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            compare(handler.deleteDrag.marked, "shijie")
            compare(lastPreedit(), "", "hidden")
            verify(engine.composing, "kept while dragging")
            handler.deleteDrag.mark(0)
            compare(lastPreedit(), "shijie", "shown again")
            handler.deleteDrag.mark(2)
            compare(handler.deleteDrag.marked, "好shijie")
            compare(handler.deleteDrag.context, "你")
            compare(handler.deleteDrag.tokens, [{ "text": "你", "marked": false }, { "text": "好", "marked": true },
                                                { "text": "shijie", "marked": true }], "one character per line")
            compare(MInputMethodQuick.committedText, "你", "好 replaced, 你 kept")
            handler.deleteDrag.end()
            verify(!engine.composing, "the composition is gone")
            compare(lastPreedit(), "")
            compare(MInputMethodQuick.sentKeys.length, 0)
        }

        function test_dragCharacters() {
            MInputMethodQuick.insertsCommits = true
            setField("我说你好", 4)
            MInputMethodQuick.sentKeys = []
            verify(handler.dragBegin())
            handler.deleteDrag.mark(3)
            compare(handler.deleteDrag.marked, "说你好")
            compare(MInputMethodQuick.surroundingText, "我")
            handler.deleteDrag.mark(1)
            compare(handler.deleteDrag.marked, "好", "back: written again")
            compare(MInputMethodQuick.surroundingText, "我说你")
            handler.deleteDrag.end()
            compare(MInputMethodQuick.surroundingText, "我说你")
            compare(MInputMethodQuick.sentKeys.length, 0)
        }

        // The bar's offer after a drag: characters come back as they were, a
        // deleted composition composes again.
        function test_dragRestoreCharacters() {
            MInputMethodQuick.insertsCommits = true
            setField("我说你好", 4)
            verify(handler.dragBegin())
            handler.deleteDrag.mark(2)
            handler.deleteDrag.end()
            compare(MInputMethodQuick.surroundingText, "我说")
            compare(handler.deleteDrag.offer, "你好")
            handler.deleteDrag.restore()
            compare(MInputMethodQuick.surroundingText, "我说你好")
            verify(!engine.composing)
        }

        function test_dragRestoreComposition() {
            MInputMethodQuick.insertsCommits = true
            setField("你好", 2)
            typeLetters("shijie")
            tryVerify(function() { return engine.composing && lastPreedit() === "shijie" }, 3000)
            verify(handler.dragBegin())
            handler.deleteDrag.mark(2)
            handler.deleteDrag.end()
            verify(!engine.composing)
            compare(handler.deleteDrag.offer, "好shijie")
            handler.deleteDrag.restore()
            compare(MInputMethodQuick.surroundingText, "你好")
            tryVerify(function() { return engine.composing && lastPreedit() === "shijie" }, 3000)
        }

        function test_dragNotInPasswords() {
            setField("secret", 6)
            MInputMethodQuick.hiddenText = true
            verify(!handler.dragBegin())
        }

        function test_deactivateCommitsTheLetters() {
            typeLetters("nihao")
            waitIdle()
            handler.active = false
            tryCompare(MInputMethodQuick, "committedText", "nihao", 3000)
            handler.active = true
        }
    }

    // The last preedit sent, for tryCompare.
    property string _preedit: {
        var p = MInputMethodQuick.preedits
        return p.length ? p[p.length - 1][0] : ""
    }
}
