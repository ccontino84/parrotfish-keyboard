// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

import QtQuick 2.15
import QtTest 1.2
import com.meego.maliitquick 1.0
import com.jolla.keyboard 1.0
import Nemo.Configuration 1.0
import "handlers"
import Parrotfish.Keyboard 1.0

// Our handler (handler/ParrotfishHandler.qml) with the real engine plugin
// and dictionaries, in a stand-in keyboard: keys are tapped by calling
// handleKeyClick() as Jolla's InputHandler does.
Item {
    id: root
    width: 1080; height: 1000

    component Key: Item {
        property int keyType: KeyType.CharacterKey
        property string caption
        property string text: caption
        property int key: 0
        width: 108; height: 150
    }

    // QWERTY as on the phone (1080 px), with or without the number row.
    component Letters: Item {
        id: letters
        property bool numberRow
        property string languageCode: "PARROTFISH"
        property string arrangementName: "QWERTY"
        property int keyHeightPercent: 100
        property bool numberRowOn: numberRow
        property bool automaticCapitals: true
        property bool emojiView: false
        width: 1080; height: 800
        Repeater {
            model: letters.numberRow ? "1234567890".split("") : []
            Key { caption: modelData; x: index * 108; y: 0; height: 112 }
        }
        Repeater {
            model: "qwertyuiop".split("")
            Key { caption: modelData; x: index * 108; y: 112 }
        }
        Repeater {
            model: "asdfghjkl'".split("")
            Key { caption: modelData; x: index * 108; y: 262 }
        }
        Repeater {
            model: "zxcvbnm".split("")
            Key { caption: modelData; x: 162 + index * 108; y: 412 }
        }
        Key { id: space; key: Qt.Key_Space; caption: " "; keyType: KeyType.FunctionKey; x: 270; y: 562; width: 540 }
        Key { key: Qt.Key_Backspace; caption: ""; keyType: KeyType.FunctionKey; x: 918; y: 412; width: 162 }
        Key { key: Qt.Key_Shift; caption: ""; keyType: KeyType.ShiftKey; x: 0; y: 412; width: 162 }
    }

    Letters { id: withNumbers; numberRow: true }
    Letters { id: withoutNumbers; numberRow: false }

    Item {
        id: keyboard
        property Item layout: withNumbers
        property int shiftState: ShiftState.NoShift
        property Item lastPressedKey
        property Item lastInitialKey
        property real dragThreshold: 50
        property bool layoutChangeAllowed: true
        property string mode: "common"
        property string language: "PARROTFISH"
        property bool portraitMode: true
        property bool expandedPaste: false
        property bool autocaps: false
        readonly property bool isShifted: shiftState === ShiftState.LatchedShift || shiftState === ShiftState.LockedShift

        ParrotfishHandler { id: handler }
        ParrotfishPlainHandler { id: plainHandler }
    }

    Repeater {
        id: suggestions
        model: handler.engine
        Item { property string word: model.text }
    }
    function bar() {
        handler.engine.flush()   // the event loop's job on the phone
        var out = []
        for (var i = 0; i < suggestions.count; ++i)
            out.push(suggestions.itemAt(i).word)
        return out.join(" ")
    }

    // slips.log lines starting with `how` (the debug file is on).
    function slips(how) {
        var x = new XMLHttpRequest()
        x.open("GET", "file://HOMEPATH/.local/share/parrotfish-keyboard/slips.log", false)
        x.send()
        return x.responseText.split("\n").filter(function(l) { return l.indexOf(how + " ") === 0 })
    }

    // A Backspace tap; false: left to Jolla's InputHandler, which sends a
    // plain Backspace key event.
    function backspace() {
        var rows = keyboard.layout.children
        for (var i = 0; i < rows.length; ++i)
            if (rows[i].key === Qt.Key_Backspace)
                return tap(rows[i])
        return null
    }

    function keyFor(c) {
        var rows = keyboard.layout.children
        for (var i = 0; i < rows.length; ++i)
            if (rows[i].caption === c && rows[i].visible !== false)
                return rows[i]
        return null
    }

    function tap(k) {
        handler.pressedKey = k
        keyboard.lastPressedKey = k
        keyboard.lastInitialKey = k
        return handler.handleKeyClick()
    }

    // A tap that touched `from` and lifted on `to` (Jolla: lastInitialKey).
    function slide(from, to) {
        handler.pressedKey = keyFor(to)
        keyboard.lastPressedKey = keyFor(to)
        keyboard.lastInitialKey = keyFor(from)
        handler.handleKeyClick()
    }

    // Types `s` key by key, then returns what reached the field.
    function type(s) {
        MInputMethodQuick.committedText = ""
        for (var i = 0; i < s.length; ++i) {
            var k = keyFor(s[i])
            if (k === null) {
                // a digit from the symbol page
                k = Qt.createQmlObject('import QtQuick 2.15; import com.jolla.keyboard 1.0; Item { property int keyType: KeyType.CharacterKey; property string text: "' + s[i] + '"; property int key: 0 }', root)
            }
            tap(k)
        }
        handler.engine.flush()
        return MInputMethodQuick.committedText
    }

    TestCase {
        name: "Handler"
        when: windowShown

        function initTestCase() {
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
        }

        function init() {
            MInputMethodQuick.insertsCommits = false
            MInputMethodQuick.showsPreedit = false
            MInputMethodQuick.backspaceCodePoints = 0
            MInputMethodQuick._baseCursor = -1
            MInputMethodQuick.surroundingText = ""
            MInputMethodQuick.cursorPosition = 0
            MInputMethodQuick.anchorPosition = -1
            MInputMethodQuick.surroundingTextValid = false
            MInputMethodQuick.autoCapitalizationEnabled = true
            keyboard.layout = withNumbers
            handler.active = false
            handler.active = true
            handler.reset()
        }

        function context(text) {
            MInputMethodQuick.surroundingTextValid = true
            MInputMethodQuick.surroundingText = text
            MInputMethodQuick.cursorPosition = text.length
            handler.active = false
            handler.active = true
        }

        // A swipe through the keys' centres, with points between them.
        function swipePath(word) {
            var path = []
            for (var i = 0; i < word.length; ++i) {
                var k = keyFor(word[i]), x = k.x + k.width / 2, y = k.y + k.height / 2
                var n = path.length
                for (var j = 1; n > 0 && j < 8; ++j)
                    path.push(path[n - 2] + (x - path[n - 2]) * j / 8, path[n - 1] + (y - path[n - 1]) * j / 8)
                path.push(x, y)
            }
            return path
        }

        function swipe(word) {
            handler.swipeWord(swipePath(word))
        }

        function test_swipe() {
            context("")
            MInputMethodQuick.committedText = ""
            swipe("hello")
            compare(handler.preedit, "hello", "the word is being typed")
            verify(bar().length > 0, "other words in the bar")
            verify(bar().split(" ").indexOf("hello") < 0, "not the word itself: " + bar())
            compare(handler.engine.autocorrection, "", "never autocorrected")
            swipe("world")
            compare(MInputMethodQuick.committedText, "hello ", "the next swipe commits it with a space")
            compare(handler.preedit, "world")
            type("i")
            compare(MInputMethodQuick.committedText, "world ", "a letter too")
            compare(handler.preedit, "i")
            type("s")
            compare(handler.preedit, "is", "and the letters go on as usual")
            swipe("good")
            compare(MInputMethodQuick.committedText, "is ", "typed letters end the same way")
            tap(keyFor(" "))
            compare(MInputMethodQuick.committedText, "is good ", "Space: one space")
            swipe("morning")
            type(".")
            compare(MInputMethodQuick.committedText, "morning.", "a sign follows without a space")
        }

        function test_offensiveWords() {
            context("I said ")
            type("fuckin")
            verify(bar().split(" ").indexOf("fucking") < 0, "off by default: " + bar())
            handler.reset()
            context("I said ")
            verify(type("bitcj ") !== "bitch ", "never written while off")
            handler.reset()
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal",
                             "/apps/parrotfish-keyboard/offensive-words": true }
            handler.reset()
            context("I said ")
            type("fuckin")
            verify(bar().split(" ").indexOf("fucking") >= 0, bar())
            handler.reset()
            context("I said ")
            compare(type("bitcj "), "bitch ", "corrected to as any other word")
            handler.reset()
            swipe("shit")
            compare(handler.preedit, "shit", "the layout's keys are passed again")
            handler.reset()
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
        }

        function test_swipeSpaces() {
            context("I said")
            handler.preedit = ""
            MInputMethodQuick.committedText = ""
            swipe("hello")
            compare(MInputMethodQuick.committedText, " ", "a space after a word")
            handler.reset()
            context("I said (")
            MInputMethodQuick.committedText = ""
            swipe("hello")
            compare(MInputMethodQuick.committedText, "", "none after a bracket")
            handler.reset()
            context("I know.")
            MInputMethodQuick.committedText = ""
            swipe("hello")
            compare(MInputMethodQuick.committedText, " ")
            compare(handler.preedit, "Hello", "a new sentence: a capital")
            handler.reset()
        }

        // For the plain handler (search fields): the word, then its others.
        function test_swipeWords() {
            var words = handler.swipeWords(swipePath("hello"), 0, "I said ", "")
            compare(words[0], "hello")
            verify(words.length > 1, "others too")
            for (var i = 0; i < words.length; ++i)
                compare(typeof words[i], "string", "one word each")
        }

        function test_swipeShift() {
            context("I said ")
            keyboard.shiftState = ShiftState.LatchedShift
            swipe("hello")
            compare(handler.preedit, "Hello")
            compare(keyboard.shiftState, ShiftState.NoShift, "Shift for one word")
            keyboard.shiftState = ShiftState.LockedShift
            swipe("world")
            compare(handler.preedit, "WORLD")
            compare(keyboard.shiftState, ShiftState.LockedShift)
            keyboard.shiftState = ShiftState.NoShift
        }

        function test_swipeBackspaceAndPick() {
            context("I said ")
            swipe("hello")
            backspace()
            compare(handler.preedit, "hell", "Backspace takes one letter")
            type("o")
            compare(handler.preedit, "hello", "and the word goes on letter by letter")
            handler.reset()
            context("I said ")
            swipe("hello")
            MInputMethodQuick.committedText = ""
            var other = bar().split(" ")[0]
            var picked = slips("picked").length
            handler.applyPrediction(other, 0)
            compare(MInputMethodQuick.committedText, other + " ")
            compare(slips("picked").length, picked, "not logged as a typing slip")
            swipe("world")
            compare(MInputMethodQuick.committedText, other + " ", "the pick's space is enough")
        }

        function test_numberRowSlips() {
            compare(handler._digitKeys, true, "digit keys found")
            context("I think this is the ")
            type("tes5")
            compare(handler.preedit, "tes5", "the digit stays in the word")
            verify(["test", "rest"].indexOf(bar().split(" ")[0]) >= 0, "test or rest first: " + bar())
            compare(handler.engine.autocorrection, "", "test or rest: not sure enough (as tesy)")
            compare(type(" "), "tes5 ")
            context("This is an ")
            compare(type("exampl3 "), "example ")
            context("I don't know ")
            compare(type("ab9ut "), "about ")
        }

        function test_tokensStay() {
            compare(type("mp3 "), "MP3 ", "the dictionary has MP3: a capital fix")
            compare(type("ps4 "), "ps4 ")
            compare(type("h2o "), "h2o ")
            compare(type("win7 "), "win7 ")
            compare(type("mp34 "), "mp34 ", "two digits: typed as they are")
            compare(type("h33llo "), "h33llo ")
            compare(type("a4 "), "a4 ", "a letter and a digit: a code")
        }

        function test_afterDigit() {
            compare(type("2nd "), "2nd ", "the digit was just committed")
            compare(type("5om "), "5om ")
            MInputMethodQuick.surroundingTextValid = true
            MInputMethodQuick.surroundingText = "4"
            MInputMethodQuick.cursorPosition = 1
            handler.reset()
            compare(type("yu "), "yu ", "a digit already in the text")
            MInputMethodQuick.surroundingText = "4 "
            MInputMethodQuick.cursorPosition = 2
            compare(type("tge "), "the ", "after a space: autocorrected")
        }

        // A locked Shift stays through words, signs and Backspace.
        function test_shiftLockStays() {
            context("I think ")
            keyboard.shiftState = ShiftState.LockedShift
            type("ab. ")
            backspace()
            compare(keyboard.shiftState, ShiftState.LockedShift)
            keyboard.shiftState = ShiftState.NoShift
        }

        // Dictated text is the context until the app reports it.
        function test_voiceDoneContext() {
            context("I said")
            handler._voiceBefore = "I said"
            handler._voicePrefix = " "
            MInputMethodQuick.committedText = ""
            handler._voiceDone("hello there")
            compare(MInputMethodQuick.committedText, " hello there")
            compare(handler._currentTextBefore(), "I said hello there")
            compare(handler._loggedContext, "I said hello there")
        }

        // Picks a suggestion, then types `sign`: what reached the field after
        // the pick, and whether the pick's space was replaced (one replacing
        // commit where the field reports its text, else a Backspace event).
        function pickThen(word, sign) {
            handler.applyPrediction(word, 0)
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.commits = []
            var text = type(sign)
            var last = MInputMethodQuick.commits[MInputMethodQuick.commits.length - 1]
            verify(last !== undefined, "a commit")
            if (MInputMethodQuick.surroundingTextValid)
                compare(MInputMethodQuick.sentKeys, [], "no Backspace event")
            return [text, MInputMethodQuick.sentKeys.indexOf(Qt.Key_Backspace) >= 0
                          || (last[0] === -1 && last[1] === 1)]
        }

        // A pick ends a word as Space does: the same text, Shift back to
        // automatic, the word counted (slips.log's words line), also for a
        // next word picked with nothing typed.
        function test_pickAsSpace() {
            context("I think it is ")
            keyboard.shiftState = ShiftState.NoShift
            MInputMethodQuick.committedText = ""
            type("goo")
            handler.select("good", 0)
            compare(MInputMethodQuick.committedText, "good ")
            compare(keyboard.shiftState, ShiftState.AutoShift, "typed word picked")
            keyboard.shiftState = ShiftState.NoShift
            var before = slips("words").length
            for (var i = 0; i < 60; ++i) {
                handler.select(bar().split(" ")[0], 0)
                compare(keyboard.shiftState, ShiftState.AutoShift, "next word picked")
                keyboard.shiftState = ShiftState.NoShift
            }
            verify(slips("words").length > before, "next words picked are counted")
        }

        function test_spaceBeforePunctuation() {
            var key = "/apps/parrotfish-keyboard/space-before-punctuation"
            context("I think it is ")
            compare(pickThen("good", "?"), ["? ", true], "default: the space goes")
            compare(pickThen("good", ":"), [": ", true])
            MInputMethodQuick.surroundingTextValid = false   // a field that doesn't report its text
            compare(pickThen("good", "?"), ["? ", true], "a Backspace event")
            var values = { "/apps/parrotfish-keyboard/languages": "fr en",
                           "/apps/parrotfish-keyboard/autocorrect": "normal" }
            values[key] = true
            Dconf.values = values
            context("Je pense que c'est ")
            compare(pickThen("bien", "?"), ["? ", false], "on: kept in French text")
            compare(pickThen("bien", "!"), ["! ", false])
            compare(pickThen("bien", ":"), [": ", false])
            compare(pickThen("bien", ";"), ["; ", false])
            compare(pickThen("bien", ","), [", ", true], "never before a comma")
            compare(pickThen("bien", "."), [". ", true])
            context("I think it is really ")
            compare(pickThen("good", "?"), ["? ", true], "on: not in English text")
            values[key] = "true"   // as dconf may hand it back
            Dconf.values = values
            context("Je pense que c'est ")
            compare(pickThen("bien", "?"), ["? ", false])
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
        }

        // Telex on an ordinary keyboard; words committed without their tones
        // teach the engine (PredictionEngine::committed) that they are left out.
        function test_telex() {
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "vi",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
            compare(type("tieengs "), "tiếng ")
            compare(type("ddi "), "đi ")
            compare(type("ban "), "ban ", "a word as it stands")
            compare(type("nguoi "), "người ")
            compare(type("duoc "), "được ")
            compare(type("ban "), "bạn ", "tones left out: the likelier word")
            compare(type("nguowif dduwowcj ban "), "người được ban ", "typed again")
            compare(type("hoaf thuyr "), "hòa thủy ")
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "vi",
                             "/apps/parrotfish-keyboard/tone-placement": "new",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
            compare(type("hoaf thuyr quys "), "hoà thuỷ quý ")
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
        }

        // The letters stay as typed until Space or a pick; the language keys'
        // letters among them.
        function test_telexField() {
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "vi",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
            context("tôi ")
            MInputMethodQuick.insertsCommits = true
            type("vaanx")
            compare(handler.preedit, "vaanx")
            compare(bar().split(" ")[0], "vẫn")
            type(" ")
            compare(MInputMethodQuick.surroundingText, "tôi vẫn ")
            backspace()
            compare(MInputMethodQuick.surroundingText, "tôi vaanx ", "Backspace: the letters again")
            backspace()
            compare(handler.preedit, "vaanx", "and into the word")
            type("s")
            compare(bar().split(" ")[0], "vấn", "the last tone counts")
            handler.reset()
            MInputMethodQuick.insertsCommits = false
            context("tôi ")
            compare(type("đươngf vânx "), "đường vẫn ", "language keys, the tones in Telex")
            context("tôi ")
            swipe("nguoi")
            compare(handler.preedit, "người", "a swipe: the likeliest word of these letters")
            handler.reset()
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "vi",
                             "/apps/parrotfish-keyboard/autocorrect": "off" }
            context("tôi ")
            compare(type("vaanx "), "vaanx ", "autocorrect off: only the bar writes it")
            type("vaanx")
            compare(bar().split(" ")[0], "vẫn")
            handler.reset()
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
        }

        // The bar's delegate (both handlers): a tap picks; a long press picks a
        // Chinese candidate (on release), not a word (Jolla's: it would show
        // the remove button where removing is allowed).
        function test_predictionDelegate() {
            var view = Qt.createQmlObject('import QtQuick 2.15; import Parrotfish.Keyboard 1.0; ListView {'
                + ' width: 300; height: 40; orientation: ListView.Horizontal;'
                + ' property var picked: []; property bool canRemove: false; property bool showRemoveButton: false;'
                + ' property real buttonMargin: 10; property real maximumLabelWidth: 280;'
                + ' property QtObject handler: QtObject {'
                + '   function select(text, index) { view.picked = view.picked.concat([text]) }'
                + '   function formatText(text) { return text } }'
                + ' id: view; model: ListModel { ListElement { text: "你" } ListElement { text: "好" } }'
                + ' property bool candidates: false;'
                + ' delegate: PredictionDelegate { candidates: view.candidates } }', root)
            function item(i) { return view.itemAtIndex(i) }
            tryVerify(function() { return item(1) !== null })
            mouseClick(item(1))
            compare(view.picked, ["好"], "a tap picks")
            mousePress(item(0)); wait(1000); mouseRelease(item(0))
            compare(view.picked, ["好"], "a long press on a word: nothing")
            view.candidates = true
            mousePress(item(0)); wait(1000); mouseRelease(item(0))
            compare(view.picked, ["好", "你"], "a long press on a candidate picks it")
            mousePress(item(1)); wait(1000); mouseMove(item(1), 400, 20); mouseRelease(item(1), 400, 20)
            compare(view.picked, ["好", "你"], "not if the finger left it")
            view.destroy()
        }

        // After a pick, signs typed in a row stay together: the space moves
        // after the last one (word... and word?!), also with the space
        // before ! ? kept (mot ?!).
        function test_signsAfterPick() {
            context("I think it is ")
            MInputMethodQuick.report()
            handler.applyPrediction("good", 0)
            MInputMethodQuick.committedText = ""
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.commits = []
            type("...")
            compare(MInputMethodQuick.sentKeys, [])
            compare(MInputMethodQuick.commits.map(function(c) { return c[0] + "," + c[1] }),
                    ["-1,1", "-1,1", "-1,1"], "each sign replaces the space before it")
            compare(handler._currentTextBefore(), "I think it is good... ")
            context("Really ")
            MInputMethodQuick.report()
            handler.applyPrediction("good", 0)
            type("?!")
            compare(handler._currentTextBefore(), "Really good?! ")
            var values = { "/apps/parrotfish-keyboard/languages": "fr en",
                           "/apps/parrotfish-keyboard/autocorrect": "normal",
                           "/apps/parrotfish-keyboard/space-before-punctuation": true }
            Dconf.values = values
            context("Je le trouve vraiment ")
            MInputMethodQuick.report()
            handler.applyPrediction("bien", 0)
            type("?!")
            compare(handler._currentTextBefore(), "Je le trouve vraiment bien ?! ")
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
        }

        function learningMode(mode) {
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal",
                             "/apps/parrotfish-keyboard/learning": mode }
        }

        // The words a model shows (a PredictionEngine of its own).
        function words(engine) {
            var out = []
            for (var i = 0; i < engine.rowCount(); ++i)
                out.push(engine.data(engine.index(i, 0), 257))   // TextRole
            return out
        }

        // Learning: a new word kept in three
        // texts is learned, suggested, and still there after a restart;
        // Privacy doesn't use it; Off ignores the undo memory too.
        function test_learning() {
            learningMode("on")
            for (var k = 0; k < 3; ++k) {
                context("Yesterday I met ")   // a new text each time (the keyboard reopens)
                compare(type("zorbel "), "zorbel ")
            }
            context("Today I met ")
            type("zorb")
            verify(bar().split(" ").indexOf("zorbel") >= 0, "learned, suggested: " + bar())
            backspace(); backspace(); backspace(); backspace()
            handler.active = false   // saved

            // A new engine, as after a restart.
            var fresh = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; PredictionEngine { languages: "en" }', root)
            var keys = [], items = []
            handler._scan(keyboard.layout, keyboard.layout, keys, items)
            fresh.setKeys(keys)
            fresh.setContext("Today I met ")
            fresh.preedit = "zorb"
            fresh.flush()
            verify(words(fresh).indexOf("zorbel") >= 0, "kept between sessions: " + words(fresh))
            fresh.learning = "privacy"
            fresh.flush()
            verify(words(fresh).indexOf("zorbel") < 0, "privacy: not used: " + words(fresh))
            fresh.destroy()

            learningMode("privacy")
            context("Today I met ")
            type("zorb")
            verify(bar().split(" ").indexOf("zorbel") < 0, "privacy: " + bar())
            backspace(); backspace(); backspace(); backspace()

            // Off: the undo memory isn't used either.
            learningMode("on")
            context("I think ")
            handler.engine.rejectCorrection("tgat")
            handler.engine.rejectCorrection("tgat")
            type("tgat")
            compare(handler.engine.autocorrection, "", "on: two undos stop it")
            learningMode("off")
            handler.engine.flush()
            compare(handler.engine.autocorrection, "that", "off: corrected again")
            backspace(); backspace(); backspace(); backspace()
            learningMode("on")
        }

        // A field that asks not to be learned from (the settings' preview,
        // __inputMethodExtensions): nothing typed there is learned, what was
        // learned is still suggested.
        function test_learnPaused() {
            learningMode("on")
            MInputMethodQuick.extensions = { "parrotfishNoLearning": true }
            verify(handler.engine.learnPaused, "paused")
            for (var k = 0; k < 3; ++k) {
                context("Yesterday I saw ")
                compare(type("quabble "), "quabble ")
            }
            handler.active = false
            handler.active = true
            MInputMethodQuick.extensions = {}
            verify(!handler.engine.learnPaused, "resumed")
            context("Today I saw ")
            type("quab")
            verify(bar().split(" ").indexOf("quabble") < 0, "not learned: " + bar())
            backspace(); backspace(); backspace(); backspace()
        }

        // The settings page (another process: here another object) lists the
        // learned words and forgets one; the keyboard reloads when told.
        function test_learningSettings() {
            learningMode("on")
            for (var k = 0; k < 3; ++k) {
                context("Yesterday I met ")
                compare(type("quorbix "), "quorbix ")
            }
            handler.active = false   // saved (by the keyboard's writer thread)
            var listed = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; LearnedWords {}', root)
            tryVerify(function() { listed.reload(); return words(listed).indexOf("quorbix") >= 0 }, 3000,
                      "listed: " + words(listed))
            // listed under its language; another language's clearing leaves it
            var row = words(listed).indexOf("quorbix")
            compare(listed.data(listed.index(row, 0), 258), "en")          // language
            compare(listed.data(listed.index(row, 0), 259), "English")     // languageName
            compare(listed.languages().map(function(l) { return l.code }).join(" "), "en")
            listed.clearLanguage("it")
            verify(words(listed).indexOf("quorbix") >= 0, "kept: " + words(listed))
            listed.forget("quorbix", "it")
            verify(words(listed).indexOf("quorbix") >= 0, "kept in en: " + words(listed))
            listed.forget("quorbix", "en")
            verify(words(listed).indexOf("quorbix") < 0)
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal",
                             "/apps/parrotfish-keyboard/learning": "on",
                             "/apps/parrotfish-keyboard/learning-changed": Date.now() }
            context("Today I met ")
            type("quorb")
            verify(bar().split(" ").indexOf("quorbix") < 0, "forgotten: " + bar())
            backspace(); backspace(); backspace(); backspace(); backspace()
            verify(listed.languages().length > 0, "en still has counts")
            listed.clearLanguage("en")
            compare(listed.languages().length, 0)
            listed.clearAll()
            compare(listed.count, 0)
            listed.reload()
            compare(listed.count, 0)
            listed.destroy()
        }

        // Words kept since the last save (a text's end, the keyboard's close,
        // 50 words): a change from the settings page stores them first, then
        // wins over them.
        function test_learningSettingsUnsaved() {
            learningMode("on")
            for (var k = 0; k < 3; ++k) {
                context("Yesterday I met ")   // a new text: the last one's saved
                compare(type("zentrolf "), "zentrolf ")
                compare(type("blorvith "), "blorvith ")
                type("and ")
            }
            var listed = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; LearnedWords {}', root)
            listed.forget("blorvith", "en")
            listed.destroy()
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal",
                             "/apps/parrotfish-keyboard/learning": "on",
                             // SHA-256 of "1 blorvith" (LearningStore::forgetChange)
                             "/apps/parrotfish-keyboard/learning-changed": JSON.stringify({"forget":
                                 "2ea5e4c16d2ca03f8f291121327a96d68cb11239b4df935f85f1d3bb279fc08c", "language": "en", "at": 1}) }
            context("Today I met ")
            type("zentr")
            verify(bar().split(" ").indexOf("zentrolf") >= 0, "kept: " + bar())
            backspace(); backspace(); backspace(); backspace(); backspace()
            context("Today I met ")
            type("blorv")
            verify(bar().split(" ").indexOf("blorvith") < 0, "forgotten: " + bar())
            backspace(); backspace(); backspace(); backspace(); backspace()
        }

        // slips.log counts the suggestions used, and of them the learned ones,
        // on its words line; the header names the learning mode.
        function test_learningSlips() {
            learningMode("on")
            context("I think ")
            compare(type("tgis "), "this ")   // fixed
            type("wor")
            handler.select(bar().split(" ")[0], 0)   // picked
            learningMode("privacy")   // new settings: the words line is written
            context("I think ")
            compare(type("tgat "), "that ")
            var lines = slips("words")
            verify(lines.length > 0, "a words line")
            var last = lines[lines.length - 1]
            verify(/^words \d+ picks \d+\/\d+ next \d+\/\d+ fixes \d+\/\d+$/.test(last), last)
            verify(/picks [1-9]/.test(last) && /fixes [1-9]/.test(last), last)
            var headers = slips("#")
            verify(/ learning=privacy$/.test(headers[headers.length - 1]), headers[headers.length - 1])
            learningMode("on")
        }

        // An autocorrection undone right after Space: the word kept is the
        // one typed (learned as typed, not as the correction).
        function test_learningUndo() {
            learningMode("on")
            for (var k = 0; k < 3; ++k) {
                context("See you ")
                if (k === 2) {   // two undos: the undo memory leaves it
                    compare(type("tomorow "), "tomorow ")
                    continue
                }
                compare(type("tomorow "), "tomorrow ")
                field("See you tomorrow ")
                backspace()   // undo: tomorow again
                compare(MInputMethodQuick.committedText.slice(-8), "tomorow ")
            }
            context("See you ")
            type("tomor")
            verify(bar().split(" ").indexOf("tomorow") >= 0, "learned as typed: " + bar())
            backspace(); backspace(); backspace(); backspace(); backspace()
        }

        // The field's text before the cursor, as the app reports it.
        function field(text) {
            MInputMethodQuick.surroundingTextValid = true
            MInputMethodQuick.surroundingText = text
            MInputMethodQuick.cursorPosition = text.length
        }

        // Firefox (Android) shows the word being typed in the text it reports,
        // and doesn't report again while Backspace shortens that word: once
        // the word is gone, its letters are still in the reported text. A
        // Backspace then deletes, and takes no word back from that text.
        function test_backspaceAfterStaleReport() {
            context("I said that ")
            backspace()
            compare(handler.preedit, "that", "back into the word: the field had reported")
            field("I said that")   // as Firefox reports it: the word shown
            for (var i = 0; i < 4; ++i)
                backspace()   // no report in between
            compare(handler.preedit, "")
            var preedits = MInputMethodQuick.preedits.length
            compare(backspace(), false, "left to the keyboard's own Backspace")
            compare(handler.preedit, "", "no word taken back from the stale text")
            compare(MInputMethodQuick.preedits.length, preedits, "no preedit sent")
            field("I said")   // the report: words before the cursor go back in again
            backspace()
            compare(handler.preedit, "sai")
        }

        // Shift (or ?123) changes nothing in the field: no report follows, and
        // Backspace still goes back into the word.
        function test_backspaceAfterShift() {
            context("I said that ")
            var rows = keyboard.layout.children
            var shift = null
            for (var i = 0; i < rows.length; ++i)
                if (rows[i].keyType === KeyType.ShiftKey)
                    shift = rows[i]
            verify(shift !== null)
            tap(shift)
            backspace()
            compare(handler.preedit, "that")
        }

        // The plain handler's Backspace (issue #3). Termux on the Jolla Phone
        // (2026-12-20): no anchor, the text before the cursor always empty;
        // Jolla's Backspace key deleted nothing there, a deleting commit did.
        function test_plainBackspace_data() {
            return [
                { tag: "terminal", anchor: -1, text: "", hidden: false, commit: true },
                { tag: "native, empty", anchor: 0, text: "", hidden: false, commit: false },
                { tag: "Android, text", anchor: -1, text: "ab", hidden: false, commit: false },
                { tag: "Android, hidden", anchor: -1, text: "", hidden: true, commit: false }
            ]
        }
        function test_plainBackspace(data) {
            context(data.text)
            MInputMethodQuick.anchorPosition = data.anchor
            MInputMethodQuick.hiddenText = data.hidden
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.commits = []
            plainHandler.pressedKey = keyboard.layout.children[keyboard.layout.children.length - 2]
            compare(plainHandler.pressedKey.key, Qt.Key_Backspace)
            compare(plainHandler.handleKeyClick(), data.commit, "false: Jolla's key")
            compare(MInputMethodQuick.commits, data.commit ? [[-1, 1, undefined]] : [])
            compare(MInputMethodQuick.sentKeys, [])
            MInputMethodQuick.hiddenText = false
        }

        // A terminal in an Android app (issue #3), as Termux on the Jolla
        // Phone (2026-12-20): no anchor, no capitals asked for, no text ever
        // reported; a preedit isn't shown.
        function terminal() {
            context("")
            MInputMethodQuick.autoCapitalizationEnabled = false
            MInputMethodQuick.focusTargetChanged(true)
            MInputMethodQuick.committedText = ""
            MInputMethodQuick.preedits = []
            MInputMethodQuick.commits = []
            MInputMethodQuick.sentKeys = []
        }
        readonly property var deletion: [-1, 1, undefined]

        function test_terminal() {
            terminal()
            compare(type("tgat"), "tgat", "each letter at once")
            MInputMethodQuick.report()
            wait(20)
            compare(handler.preedit, "tgat", "still the word being typed")
            MInputMethodQuick.commits = []
            compare(backspace(), true)
            compare(MInputMethodQuick.commits, [deletion])
            compare(handler.preedit, "tga")
            compare(type("t "), "t ", "not autocorrected")
            compare(type(" "), " ", "no period on double space")
            MInputMethodQuick.commits = []
            compare(backspace(), true, "no word being typed: not left to Jolla's key")
            compare(MInputMethodQuick.commits, [deletion])
            compare(type("ls"), "ls", "the next word too")
            MInputMethodQuick.report()
            wait(20)
            compare(handler.preedit, "ls", "not dropped for the words before it")
            compare(MInputMethodQuick.preedits, [])
            compare(MInputMethodQuick.sentKeys, [])
        }

        // Empty fields that aren't a terminal: as ever.
        function test_notTerminal_data() {
            return [
                { tag: "asks for capitals", capitals: true, anchor: -1, hidden: false },
                { tag: "native", capitals: false, anchor: 0, hidden: false },
                { tag: "hidden", capitals: false, anchor: -1, hidden: true }
            ]
        }
        function test_notTerminal(data) {
            terminal()
            MInputMethodQuick.autoCapitalizationEnabled = data.capitals
            MInputMethodQuick.anchorPosition = data.anchor
            MInputMethodQuick.hiddenText = data.hidden
            compare(backspace(), false, "Jolla's key")
            type("x")
            compare(MInputMethodQuick.preedits, [["x", undefined, undefined, undefined]])
            compare(MInputMethodQuick.commits, [])
            MInputMethodQuick.hiddenText = false
        }

        // A field that reported text is no terminal, also once emptied (a
        // message sent), until the focus changes; a drag or the keyboard
        // closing doesn't make it one.
        function test_terminalUntilReported() {
            terminal()
            field("Hi there ")
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            handler.deleteDrag.end()
            field("")
            handler.active = false
            handler.active = true
            MInputMethodQuick.preedits = []
            compare(type("x"), "")
            compare(MInputMethodQuick.preedits, [["x", undefined, undefined, undefined]])
            handler.reset()
            MInputMethodQuick.focusTargetChanged(true)
            compare(type("x"), "x", "another field")
        }

        // The same start in an app that does report (an address bar): the
        // first word is plain text, corrected like any other.
        function test_terminalFirstWordReported() {
            terminal()
            handler.engine.acceptCorrection("tgat")
            MInputMethodQuick.insertsCommits = true
            type("tgat")
            compare(MInputMethodQuick.preedits, [])
            compare(handler.preedit, "tgat")
            type(" ")
            compare(MInputMethodQuick.surroundingText.toLowerCase(), "that ")
            type("i")
            compare(MInputMethodQuick.preedits, [["i", undefined, undefined, undefined]], "the next word: underlined")
        }

        // The drag can't know the text, nor the signs their place.
        function test_terminalDrag() {
            terminal()
            type("ls foo")
            MInputMethodQuick.commits = []
            verify(!handler.dragBegin())
            compare(MInputMethodQuick.commits, [])
            compare(handler.preedit, "foo")
        }

        function test_terminalSignsAfterPick() {
            terminal()
            type("c")
            handler.applyPrediction("cd", 0)
            compare(type(".."), "..")
            compare(handler._currentTextBefore(), "cd ..")
        }

        // The text before the cursor, for a swipe's space.
        function test_terminalSwipe() {
            terminal()
            swipe("hello")
            compare(MInputMethodQuick.committedText, "hello", "at once")
            swipe("world")
            compare(MInputMethodQuick.committedText, "hello world")
            type(" ")
            backspace()
            MInputMethodQuick.committedText = ""
            swipe("good")
            compare(MInputMethodQuick.committedText, " good", "the space deleted, one again")
            handler.pressedKey = Qt.createQmlObject('import QtQuick 2.15; import com.jolla.keyboard 1.0; Item { property int keyType: KeyType.FunctionKey; property string text: ""; property int key: Qt.Key_Return }', root)
            compare(handler.handleKeyClick(), false, "Jolla's key")
            MInputMethodQuick.committedText = ""
            swipe("hello")
            compare(MInputMethodQuick.committedText, "hello", "a new line: no space")
            type(" .")
            MInputMethodQuick.committedText = ""
            swipe("world")
            compare(MInputMethodQuick.committedText, " world", "no capital after a full stop")
            compare(MInputMethodQuick.preedits, [])
        }

        // The text typed in a terminal isn't the next field's.
        function test_terminalLeft() {
            terminal()
            type("cd ..")
            MInputMethodQuick.focusTargetChanged(true)
            compare(handler._currentTextBefore(), "")
        }

        // Nothing is learned (it may be a password); the same word is in
        // other fields.
        function test_terminalLearnsNothing() {
            learningMode("on")
            function offered() {
                context("Today I met ")
                type("flonk")
                var found = bar().split(" ").indexOf("flonker") >= 0
                handler.reset()
                return found
            }
            for (var i = 0; i < 3; ++i) {
                terminal()
                compare(type("yesterday flonker "), "yesterday flonker ")
            }
            MInputMethodQuick.autoCapitalizationEnabled = true
            verify(!offered(), "not from a terminal")
            for (i = 0; i < 3; ++i) {
                context("Yesterday I met ")
                type("flonker ")
            }
            verify(offered(), "from another field")
        }

        // Nor does a pick there forget the undos of an autocorrection.
        function test_terminalKeepsUndos() {
            learningMode("on")
            context("I think ")
            handler.engine.rejectCorrection("tgat")
            handler.engine.rejectCorrection("tgat")
            terminal()
            type("tgat")
            handler.applyPrediction("that", 0)
            MInputMethodQuick.autoCapitalizationEnabled = true
            context("I think ")
            type("tgat")
            compare(handler.engine.autocorrection, "")
            handler.reset()
            handler.engine.acceptCorrection("tgat")
        }

        function test_terminalEmoticon() {
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal",
                             "/apps/parrotfish-keyboard/replace-emoticons": true }
            terminal()
            compare(type(":) "), ":) ", "typed as it is")
            learningMode("on")
        }

        // A web page in Firefox (Android) resets the input method in the
        // middle of words; Firefox keeps the letters as text. The word is
        // taken back as plain text, nothing redrawn; it changes in
        // one message at a time.
        function test_androidWordStaysPlain() {
            var e = handler.engine
            e.setContext("I think ")   // tgat: no undos (as in test_redo)
            e.preedit = "tgat"
            e.rejectCorrection("tgat")
            e.acceptCorrection("tgat")
            e.preedit = ""
            context("I think ")
            type("tga")
            handler.reset()
            field("I think tga")
            MInputMethodQuick.preedits = []
            MInputMethodQuick.commits = []
            MInputMethodQuick.committedText = ""
            type("t")
            compare(MInputMethodQuick.commits[0], [-3, 3, undefined], "taken back in its place")
            compare(MInputMethodQuick.committedText, "tgat", "then the new letter")
            compare(MInputMethodQuick.preedits, [], "nothing underlined")
            compare(handler.preedit, "tgat", "still the word being typed")

            // From here the stub's field changes as the app's does.
            field("I think tgat")
            MInputMethodQuick.insertsCommits = true
            MInputMethodQuick.backspaceCodePoints = 1
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.commits = []
            type(" ")
            compare(MInputMethodQuick.surroundingText, "I think that ", "autocorrected in the field")
            compare(MInputMethodQuick.sentKeys, [], "no Backspace events one by one (slow)")
            compare(MInputMethodQuick.commits, [[-4, 4, undefined]], "one replacing commit")
            type("is")
            compare(MInputMethodQuick.preedits, [["i", undefined, undefined, undefined],
                                                  ["is", undefined, undefined, undefined]], "a new word: underlined")
            type(" ")

            // Backspace into a word: silently too, a key event at a time.
            MInputMethodQuick.preedits = []
            MInputMethodQuick.sentKeys = []
            backspace()
            compare(handler.preedit, "is")
            backspace()
            compare(handler.preedit, "i")
            compare(MInputMethodQuick.surroundingText, "I think that i")
            compare(MInputMethodQuick.sentKeys, [Qt.Key_Backspace, Qt.Key_Backspace])
            compare(MInputMethodQuick.preedits, [])

            // The field changes under the word (the message sent): dropped,
            // nothing deleted.
            field("")
            wait(0)
            compare(handler.preedit, "", "dropped")
            MInputMethodQuick.sentKeys = []
            type("x")
            compare(MInputMethodQuick.preedits.slice(-1), [["x", undefined, undefined, undefined]], "a new word")
            compare(MInputMethodQuick.sentKeys, [])
            MInputMethodQuick.insertsCommits = false
            MInputMethodQuick.backspaceCodePoints = 0
            handler.reset()

            // A late report after a reset: the letter goes on with the word,
            // taken back the same way.
            context("I think ")
            type("hel")
            handler.reset()
            field("I think he")
            wait(10)
            field("I think hel")
            MInputMethodQuick.preedits = []
            MInputMethodQuick.commits = []
            MInputMethodQuick.committedText = ""
            type("l")
            compare(handler.preedit, "hell")
            compare(MInputMethodQuick.preedits, [], "nothing underlined")
            compare(MInputMethodQuick.commits[0], [-3, 3, undefined])
            compare(MInputMethodQuick.committedText, "hell")
            handler.reset()
        }

        // An Android app's plain word: deleted to the end, the next word is
        // underlined again; a late report of a deleted letter keeps it.
        function test_androidWordEdges() {
            context("I think is ")
            MInputMethodQuick.backspaceCodePoints = 1
            MInputMethodQuick.insertsCommits = true
            backspace()
            compare(handler.preedit, "is")
            backspace()
            backspace()
            compare(handler.preedit, "")
            MInputMethodQuick.preedits = []
            type("x")
            compare(MInputMethodQuick.preedits, [["x", undefined, undefined, undefined]], "a new word")
            handler.reset()
            MInputMethodQuick.backspaceCodePoints = 0
            MInputMethodQuick.insertsCommits = false

            context("I think is ")
            backspace()
            field("I think is")
            backspace()
            compare(handler.preedit, "i")
            field("I think is")   // late: the deleted s still there
            wait(10)
            compare(handler.preedit, "i", "kept")
            handler.reset()
        }

        function test_manualCorrection() {
            context("I think ")
            compare(type("tesy "), "tesy ", "not sure enough: typed as it is")
            field("I think tesy ")
            MInputMethodQuick.preedits = []
            MInputMethodQuick.backspaceCodePoints = 1
            backspace()
            compare(handler.preedit, "tesy", "Backspace goes back into the word")
            compare(MInputMethodQuick.preedits, [], "silently: an Android app")
            backspace()
            wait(50)
            compare(type("t "), "t ", "the word is plain text: only the new letter")
            MInputMethodQuick.backspaceCodePoints = 0
            compare(slips("manual"), ["manual key y t"])
            // Unchanged, or a quite different word: nothing logged.
            field("I think hello ")
            backspace()
            type(" ")
            field("I think hello ")
            backspace()
            for (var i = 0; i < 5; ++i)
                backspace()
            type("table ")
            compare(slips("manual").length, 1)
        }

        function test_lateUndo() {
            context("I think ")
            compare(type("tge "), "the ")
            compare(type("cat "), "cat ")
            field("I think the cat ")
            for (var i = 0; i < 4; ++i)
                backspace()   // "cat " gone, and the space after "the"
            field("I think the ")
            backspace()
            compare(handler.preedit, "the")
            for (i = 0; i < 3; ++i)
                backspace()
            compare(type("tge "), "tge ", "typed as before: kept")
            compare(slips("undone late"), ["undone late key g h"])
        }

        function test_undosKept() {
            var engine = handler.engine
            context("I think ")
            type("tgat")
            engine.flush()
            compare(engine.autocorrection, "that")
            type(" ")
            engine.rejectCorrection("tgat")
            engine.rejectCorrection("tgat")
            // A new engine, as after a restart: the undos are still there.
            var fresh = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; PredictionEngine { languages: "en" }', root)
            var keys = [], items = []
            handler._scan(keyboard.layout, keyboard.layout, keys, items)
            fresh.setKeys(keys)
            fresh.setContext("I think ")
            fresh.preedit = "tgat"
            fresh.flush()
            compare(fresh.autocorrection, "", "not corrected after two undos")
            fresh.preedit = "tgis"
            fresh.flush()
            compare(fresh.autocorrection, "this")
            fresh.destroy()
        }

        function test_undosPerLanguage() {
            var keys = [], items = []
            handler._scan(keyboard.layout, keyboard.layout, keys, items)
            var e = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; PredictionEngine { languages: "en it" }', root)
            e.setKeys(keys)
            var italian = "Non so se domani posso venire, ", english = "I don't know if I can come tomorrow, "
            e.setContext(italian)
            e.preedit = "cpme"
            e.flush()
            compare(e.autocorrection, "come", "corrected in Italian text")
            e.preedit = ""
            e.rejectCorrection("cpme")
            e.rejectCorrection("cpme")
            e.preedit = "cpme"
            e.flush()
            compare(e.autocorrection, "", "not in Italian after two undos")
            e.preedit = ""
            e.setContext(english)
            // Picked from the bar in English (not autocorrected there): the
            // Italian undos stay.
            e.strength = "off"
            e.preedit = "cpme"
            e.flush()
            compare(e.autocorrection, "")
            e.acceptCorrection("cpme")
            e.preedit = ""
            e.strength = "normal"
            e.preedit = "cpme"
            e.flush()
            compare(e.autocorrection, "come", "still corrected in English text")
            e.preedit = ""
            e.setContext(italian)
            e.preedit = "cpme"
            e.flush()
            compare(e.autocorrection, "", "still not in Italian")
            e.destroy()
        }

        // Backspace right after a correction puts the typed word back in one
        // message: Backspace events one per letter are slow in Android apps.
        function test_undoInOneStep() {
            var e = handler.engine
            e.setContext("I think ")   // tgat: no undos (as in test_redo)
            e.preedit = "tgat"
            e.rejectCorrection("tgat")
            e.acceptCorrection("tgat")
            e.preedit = ""
            context("I think ")
            MInputMethodQuick.insertsCommits = true
            type("tgat ")
            compare(MInputMethodQuick.surroundingText, "I think that ")
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.commits = []
            backspace()
            compare(MInputMethodQuick.surroundingText, "I think tgat ", "undone")
            compare(MInputMethodQuick.sentKeys, [], "no Backspace events")
            compare(MInputMethodQuick.commits, [[-5, 5, undefined]], "one replacing commit")
            e.acceptCorrection("tgat")
        }

        // An Android app: after an undo the next Backspace goes back into the
        // typed word, whenever the app reports (`reports`, after the undo and
        // after that Backspace; texts after "I think ").
        function test_androidUndoThenBack_data() {
            return [
                { tag: "in time", undo: ["tgat "], back: ["tgat"] },
                { tag: "late", undo: [], back: ["tgat ", "tgat"] },
                { tag: "in two steps", undo: ["", "tgat "], back: ["tgat"] },
                { tag: "in two steps, late", undo: [""], back: ["tgat ", "tgat"] },
                { tag: "twice", undo: ["tgat "], back: ["tgat ", "tgat"] },
                { tag: "very late", undo: [], back: ["that ", "tgat ", "tgat"] }
            ]
        }
        function test_androidUndoThenBack(data) {
            var e = handler.engine
            e.setContext("I think ")   // tgat: no undos (as in test_redo)
            e.preedit = "tgat"
            e.rejectCorrection("tgat")
            e.acceptCorrection("tgat")
            e.preedit = ""
            function reports(texts) {
                for (var i = 0; i < texts.length; ++i) {
                    field("I think " + texts[i])
                    MInputMethodQuick.report()
                    wait(1)
                }
            }
            context("I think ")
            compare(type("tgat "), "that ")
            reports(["that "])
            backspace()
            reports(data.undo)
            MInputMethodQuick.sentKeys = []
            backspace()
            compare(handler.preedit, "tgat", "typed again")
            compare(MInputMethodQuick.sentKeys, [Qt.Key_Backspace], "the space goes")
            reports(data.back)
            compare(handler.preedit, "tgat", "still")
            verify(bar().split(" ").indexOf("that") >= 0, bar())
            e.acceptCorrection("tgat")
            handler.reset()
        }
        // After an undo the cursor moved or the field changed: Backspace goes
        // by the field, not by the undone word.
        function test_undoThenElsewhere_data() {
            return [   // a typo of its own where the text ends: learned
                { tag: "native, before the word", native: true, typo: "tgat", before: "I think ", now: "I think ", want: "think" },
                { tag: "Android, before the word", native: false, typo: "tgat", before: "I think ", now: "I think ", want: "think" },
                { tag: "native, sent", native: true, typo: "abiut", before: "", now: "", want: "" },
                { tag: "Android, sent", native: false, typo: "wuth", before: "", now: "", want: "" },
                { tag: "another text", native: false, typo: "tgat", before: "I think ", now: "I ", want: "I" }
            ]
        }
        function test_undoThenElsewhere(data) {
            function report(text) {
                field(text)
                MInputMethodQuick.anchorPosition = data.native ? text.length : -1
                wait(1)
            }
            var e = handler.engine
            e.setContext(data.before)   // no undos of it (as in test_redo)
            e.preedit = data.typo
            e.rejectCorrection(data.typo)
            e.acceptCorrection(data.typo)
            e.preedit = ""
            context(data.before)
            report(data.before + type(data.typo + " "))
            verify(handler._correction !== null, "corrected")
            backspace()
            report(data.before + data.typo + " ")
            report(data.now)
            MInputMethodQuick.preedits = []
            backspace()
            compare(handler.preedit, data.want)
            e.acceptCorrection(data.typo)
            handler.reset()
        }

        // A pick after an undo, not reported yet: Backspace isn't the undo's.
        function test_undoThenPick() {
            context("I think ")
            type("tgid ")
            field("I think this ")
            backspace()
            field("I think tgid ")
            handler.select("is", 0)
            backspace()
            compare(handler.preedit, "")
            handler.reset()
        }

        // Android: the word is dropped when the cursor goes on past a space
        // left after it.
        function test_androidBackThenOn() {
            context("I think hello  ")
            backspace()
            field("I think hello ")
            MInputMethodQuick.report()
            backspace()
            compare(handler.preedit, "hello")
            field("I think hello")
            wait(1)
            compare(handler.preedit, "hello")
            field("I think hello ")
            wait(1)
            compare(handler.preedit, "")
            handler.reset()
        }

        // Backspace into a word whose autocorrection was undone, ended as
        // the correction again: a redo, however it is ended.
        function test_redo() {
            var e = handler.engine
            var ways = ["space", "pick", "retype"]
            for (var w = 0; w < ways.length; ++w) {
                // tgat: no undos (another test leaves two)
                e.setContext("I think ")
                e.preedit = "tgat"
                e.rejectCorrection("tgat")
                e.acceptCorrection("tgat")
                e.preedit = ""
                var count = function(how) { return slips(how).length }
                var before = [count("undone"), count("redone"), count("kept"), count("picked"), count("manual")]
                context("I think ")
                compare(type("tgat "), "that ", ways[w])
                field("I think that ")
                backspace()   // undo
                field("I think tgat ")
                backspace()   // back into tgat
                compare(handler.preedit, "tgat")
                if (ways[w] === "space") {
                    compare(type(" "), "that ")
                } else if (ways[w] === "pick") {
                    handler.applyPrediction("that", 0)
                } else {
                    for (var i = 0; i < 3; ++i)
                        backspace()
                    type("hat ")
                }
                type("x")
                compare([count("undone") - before[0], count("redone") - before[1], count("kept") - before[2],
                         count("picked") - before[3], count("manual") - before[4]], [1, 1, 0, 0, 0],
                        ways[w] + ": undone, redone, kept, picked, manual")
                compare(slips("redone").slice(-1), ["redone key g h"])
                // The undo is forgotten: one more doesn't stop the fix.
                e.preedit = ""
                e.setContext("I think ")
                e.preedit = "tgat"
                e.rejectCorrection("tgat")
                e.preedit = ""
                e.preedit = "tgat"
                e.flush()
                compare(e.autocorrection, "that", ways[w] + ": undos forgotten")
                e.preedit = ""
            }
        }

        function test_singleLetter() {
            context("Yesterday after work ")
            compare(type("i "), "I ", "English i at Space")
            context("Yesterday after work ")
            compare(type("i."), "i.", "i. as in i.e.")
            context("Yesterday after work ")
            compare(type("i)"), "i)")
        }

        // A layout types the languages of its script only; the defaults
        // follow the system language within each script.
        function test_scripts() {
            compare(Languages.script("ru"), "Cyrl")
            compare(Languages.script("el"), "Grek")
            compare(Languages.script("en"), "Latn")
            compare(Languages.selected("en ru el", "Cyrl").join(" "), "ru")
            compare(Languages.selected("en ru el").join(" "), "en")
            // Other scripts, none chosen: the system language's, else the
            // script's only one, else none (the others by hand).
            Languages.setSystemLocale("uk_UA")
            compare(Languages.selected("", "Cyrl").join(" "), "uk", "the system language")
            compare(Languages.selected("", "Latn").join(" "), "en", "else the fallback")
            compare(Languages.selected("", "Grek").join(" "), "el", "the only Greek one")
            compare(Languages.selected("bg ru", "Cyrl").join(" "), "bg ru", "a choice stays")
            Languages.setSystemLocale("en_GB")
            compare(Languages.selected("", "Cyrl").join(" "), "", "none")

            var e = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; PredictionEngine { languages: "en ru el" }', root)
            e.setContext("Я думаю, что ")
            compare(e.leadingLanguage, "en", "Latin layout: only en loaded")
            e.script = "Cyrl"
            e.setContext("Я думаю, что ")
            compare(e.leadingLanguage, "ru")
            e.script = "Grek"
            e.setContext("Νομίζω ότι ")
            compare(e.leadingLanguage, "el")
            e.preedit = "καλα"
            e.flush()
            compare(e.autocorrection, "καλά")
            e.preedit = ""
            e.destroy()

            // The switch key's language is the only one loaded: no automatic switching.
            var c = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; PredictionEngine { languages: "ru uk"; script: "Cyrl"; language: "uk" }', root)
            c.setContext("Я думаю, что ")
            compare(c.leadingLanguage, "uk", "Russian text, Ukrainian keys")
            c.language = "ru"
            compare(c.leadingLanguage, "ru", "switched")
            c.destroy()

            // None chosen: a hint; turned off: a plain keyboard, no hint.
            Languages.setSystemLocale("en_GB")
            var none = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; PredictionEngine { languages: ""; script: "Cyrl" }', root)
            compare(none.dictionaryProblem, "off")
            none.destroy()
            var off = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; PredictionEngine { languages: "-Latn" }', root)
            compare(off.dictionaryProblem, "")
            compare(off.leadingLanguage, "")
            off.setContext("Hello ")
            off.preedit = "teh"
            off.flush()
            compare(off.autocorrection, "", "no corrections")
            off.preedit = ""
            off.destroy()
        }

        // Types `before`, closes the keyboard (the word is committed as it
        // is) and opens it again, with the field showing `text`.
        function interrupt(before, text) {
            context(text.substr(0, text.length - before.length))
            type(before)
            handler.active = false
            field(text)
            handler.active = true
        }

        function test_typeOnAfterReturning() {
            // The keyboard closed in the middle of "hel": typing goes on with
            // the same word, underlined in a native app (it reports the anchor).
            MInputMethodQuick.anchorPosition = 0
            interrupt("hel", "I think hel")
            MInputMethodQuick.preedits = []
            compare(type("lo "), "hello ")
            compare(MInputMethodQuick.preedits[0], ["hell", -3, 3, undefined], "hel taken back")
            MInputMethodQuick.anchorPosition = -1
            // In an Android app as plain text.
            interrupt("hel", "I think hel")
            MInputMethodQuick.preedits = []
            MInputMethodQuick.commits = []
            compare(type("lo "), "hello ")
            compare(MInputMethodQuick.commits[0], [-3, 3, undefined], "hel taken back")
            compare(MInputMethodQuick.preedits, [])
            // One word for autocorrect too: tg + e is tge, fixed to the.
            interrupt("tg", "I think tg")
            type("e ")
            compare(handler._committedContext.slice(-4), "the ")
            // Only once: then a word at the end of the text is left alone
            // (an Android app reports no text after the cursor: it may be
            // inside a word).
            field("I think hel")
            MInputMethodQuick.preedits = []
            type("p")
            compare(handler.preedit, "p", "not known to be the end of a word")
            handler.reset()
            // Not if the text no longer ends with the interrupted word.
            interrupt("hel", "I think help")
            type("s")
            compare(handler.preedit, "s")
            handler.reset()
            // Where the app reports the text after the cursor (native apps),
            // the end of any word is known.
            field("I think hel world")
            MInputMethodQuick.cursorPosition = 11
            type("p")
            compare(handler.preedit, "help", "end of a word, text after the cursor")
            handler.reset()
            MInputMethodQuick.cursorPosition = 10   // inside "hel"
            type("p")
            compare(handler.preedit, "p", "inside a word: typing inserts")
            handler.reset()
            // After a space: a new word.
            field("I think ")
            MInputMethodQuick.preedits = []
            compare(type("so "), "so ")
            compare(MInputMethodQuick.preedits[0], ["s", undefined, undefined, undefined])
        }

        function test_typeOnAfterReset() {
            // An app switch resets the keyboard in the middle of "hel".
            // A Qt app commits it and leaves the field: typing on takes it back.
            context("I think ")
            type("hel")
            Clock.advance(1000)   // the reset comes later, not in reply to a preedit
            handler.reset()
            MInputMethodQuick.surroundingTextValid = false
            MInputMethodQuick.surroundingText = ""
            wait(10)
            field("I think hel")
            MInputMethodQuick.anchorPosition = 11   // a native app
            MInputMethodQuick.preedits = []
            compare(type("lo "), "hello ")
            compare(MInputMethodQuick.preedits[0], ["hell", -3, 3, undefined], "hel taken back")
            MInputMethodQuick.anchorPosition = -1
            // An Android app never lets go: it may still compose the word, or
            // have committed it. Taken back before the key either way.
            context("I think ")
            type("hel")
            handler.reset()
            field("I think hel")
            MInputMethodQuick.preedits = []
            MInputMethodQuick.commits = []
            compare(type("lo "), "hello ")
            compare(MInputMethodQuick.commits[0], [-3, 3, undefined],
                    "taken back as plain text: a replacing commit of the word")
            compare(MInputMethodQuick.preedits, [], "nothing underlined")
            // A native app (it reports the anchor) that keeps the field: underlined.
            context("I think ")
            type("hel")
            Clock.advance(1000)   // an app switch, not a reply to the preedit
            handler.reset()
            field("I think hel")
            MInputMethodQuick.anchorPosition = 11
            MInputMethodQuick.preedits = []
            compare(type("lo "), "hello ")
            compare(MInputMethodQuick.preedits[0], ["hel", -3, 3, undefined], "taken back")
            compare(MInputMethodQuick.preedits[1], ["hell", undefined, undefined, undefined])
            MInputMethodQuick.anchorPosition = -1
            // Space too: it commits the word, not over it.
            context("I think ")
            type("help")
            handler.reset()
            field("I think help")
            compare(type(" "), "help ")
            // Another field: a new word.
            context("Dear ")
            type("hel")
            handler.reset()
            field("")
            type("s")
            compare(handler.preedit, "s")
            handler.reset()
        }

        // The user puts the cursor at `pos` of `text` (no key of ours).
        function putCursor(text, pos) {
            field(text)
            handler.reset()
            MInputMethodQuick.preedits = []
            MInputMethodQuick.committedText = ""
            Clock.advance(1000)   // long after our last change
            MInputMethodQuick.cursorPosition = pos
            wait(450)
        }

        function test_scriptChangesLeadingLanguage() {
            // Another script's layout loads other dictionaries: the spacebar's language follows.
            var engine = Qt.createQmlObject('import Parrotfish.Keyboard 1.0; PredictionEngine { languages: "en el" }', root)
            engine.setContext("I think ", false)
            compare(engine.leadingLanguage, "en")
            var signals = 0
            var count = function() { ++signals }
            engine.leadingLanguageChanged.connect(count)
            engine.script = "Grek"
            compare(engine.leadingLanguage, "el")
            verify(signals > 0, "leadingLanguageChanged on the reload")
            engine.destroy()
        }

        function test_refusedDownload() {
            // run.sh's downloaded en is refused: the package's is typed with, no problem shown.
            compare(handler.engine.dictionaryProblem, "")
            handler.engine.reloadDictionaries()
            compare(handler.engine.dictionaryProblem, "")
            context("I think ")
            compare(bar().split(" ").length > 1, true)
        }

        // Catalan's punt volat: a · between two l is part of the word
        // (col·legi); elsewhere it is a sign (Greek ano teleia).
        function test_middleDotInWord() {
            context("I said ")
            type("col·l")
            compare(handler.preedit, "col·l", "· after l goes on the word")
            handler.reset()
            context("I said ")
            compare(type("x·"), "x·", "· after another letter ends it")
            compare(handler.preedit, "")
            context("the col·legi ")
            backspace()
            compare(handler.preedit, "col·legi", "back into the whole word")
            context("Καλά· ")
            backspace()
            compare(handler.preedit, "", "· after a Greek word: a sign")
            putCursor("a col·legi b", 10)
            compare(handler.preedit, "col·legi", "taken back whole")
        }

        // The engine sees the sticky key as ', unless it types a letter (the
        // language letter picked from its long press).
        function test_stickyKeyScan() {
            var row = Qt.createQmlObject('import QtQuick 2.15; import com.jolla.keyboard 1.0; Item { width: 100; height: 10; Item { property int keyType: KeyType.CharacterKey; property string caption: "@"; property bool sticky: true; width: 10; height: 10 } }', root)
            var keys = [], items = []
            handler._scan(row, row, keys, items)
            compare(keys.length, 1)
            compare(keys[0].ch, "'")
            row.children[0].caption = "ñ"
            keys = []
            items = []
            handler._scan(row, row, keys, items)
            compare(keys[0].ch, "ñ")
            row.destroy()
        }

        // L's long-press cell types the whole l·l; after an l, only ·l.
        function test_middleDotCell() {
            var cell = Qt.createQmlObject('import QtQuick 2.15; import com.jolla.keyboard 1.0; Item { property int keyType: KeyType.PopupKey; property string text: "l·l"; property int key: 0 }', root)
            context("I said ")
            type("co")
            tap(cell)
            type("egi")
            compare(handler.preedit, "col·legi", "co + l·l")
            handler.reset()
            context("I said ")
            type("col")
            tap(cell)
            compare(handler.preedit, "col·l", "col + l·l: no third l")
            cell.destroy()
        }

        function test_takeBackAtCursor() {
            context("I think ")
            // Right after a word in the text: taken back with its corrections.
            putCursor("I think teh cat", 11)
            compare(handler.preedit, "teh")
            compare(MInputMethodQuick.preedits[0], ["teh", -3, 3, undefined])
            compare(bar().split(" ")[0], "the")
            compare(handler.formatText("the").indexOf("<b>"), -1, "not what Space types")
            MInputMethodQuick.commits = []
            compare(type(" "), "teh ", "unchanged: Space leaves it")
            compare(MInputMethodQuick.commits[0], [0, 1, undefined], "its space replaces the one after it")
            // A pick: the same.
            putCursor("I think teh cat", 11)
            MInputMethodQuick.commits = []
            handler.applyPrediction("the", 0)
            compare(MInputMethodQuick.committedText, "the ")
            compare(MInputMethodQuick.commits[0], [0, 1, undefined])
            // Before a sign: the pick adds no space.
            putCursor("I think teh, cat", 11)
            MInputMethodQuick.commits = []
            handler.applyPrediction("the", 0)
            compare(MInputMethodQuick.committedText, "the")
            compare(MInputMethodQuick.commits[0], [undefined, undefined, undefined])
            // Changed, with its end known: autocorrected as usual.
            putCursor("I think tg cat", 10)
            compare(handler.preedit, "tg")
            compare(type("e "), "the ")
            putCursor("Room 5tg cat", 8)
            compare(handler.preedit, "tg")
            compare(type("e "), "tge ", "after a digit: not autocorrected")
            var forty = new Array(41).join("a")
            putCursor(forty + " cat", 40)
            compare(handler.preedit, forty, "40 letters: a word")
            handler.reset()
            putCursor("b" + forty + " cat", 41)
            compare(handler.preedit, "", "41: too long to be a word")
            // At the end of the reported text (an Android app: maybe inside
            // a word): taken back silently, as plain text (such a field
            // applies a replacing preedit late, maybe after a tap moved the
            // cursor); never autocorrected; a pick adds the space.
            putCursor("I think tg", 10)
            compare(handler.preedit, "tg")
            compare(MInputMethodQuick.preedits, [], "nothing sent")
            compare(type("e "), "e ", "only the new letters")
            putCursor("I think teh", 11)
            MInputMethodQuick.commits = []
            handler.applyPrediction("the", 0)
            compare(MInputMethodQuick.committedText, "the ")
            compare(MInputMethodQuick.commits, [[-3, 3, undefined]], "one change; nothing known after it")
            // A native app at the end of its text reports its anchor: underlined.
            MInputMethodQuick.anchorPosition = 11
            putCursor("I think tge", 11)
            compare(MInputMethodQuick.preedits, [["tge", -3, 3, undefined]])
            handler.reset()
            MInputMethodQuick.anchorPosition = -1
            // A tap elsewhere drops it, with nothing sent.
            putCursor("I think teh", 11)
            MInputMethodQuick.commits = []
            field("I")
            wait(20)
            compare(handler.preedit, "", "dropped")
            compare(MInputMethodQuick.commits, [])
            compare(MInputMethodQuick.preedits, [])
            handler.reset()
            // Letters of other scripts are no word to take back.
            putCursor("I think 你好", 10)
            compare(handler.preedit, "")
            field("I think 你好世界")
            backspace()
            compare(handler.preedit, "")
            handler.reset()
            // Only the letters before the cursor.
            putCursor("I think hello", 11)
            compare(handler.preedit, "hel")
            // Not after a space, nor right after our own change.
            putCursor("I think ", 8)
            compare(handler.preedit, "")
            handler.reset()
            field("I think hel")
            MInputMethodQuick.cursorPosition = 10
            handler._ownChangeTime = Clock.now()   // our own change, just now
            MInputMethodQuick.cursorPosition = 11
            wait(450)
            compare(handler.preedit, "", "the app reporting our own commit")
            handler.reset()
        }

        // The slide on the spacebar (SpaceCursor): the word being typed goes
        // in as it is; no take-back while the cursor moves, one after lift-off.
        function test_cursorSlide() {
            context("I think ")
            verify(handler.canSlideCursor())
            type("teh")
            compare(handler.engine.autocorrection, "the", "Space would correct it")
            MInputMethodQuick.committedText = ""
            handler.cursorSlideBegin()
            compare(MInputMethodQuick.committedText, "teh", "committed as typed")
            compare(handler.preedit, "")
            // The arrow keys move the cursor to the end of "think".
            field("I think teh cat")
            Clock.advance(1000)
            MInputMethodQuick.cursorPosition = 7
            wait(450)
            compare(handler.preedit, "", "no take-back while the finger is down")
            handler.cursorSlideEnd()
            wait(450)
            compare(handler.preedit, "think", "taken back after lift-off")
            handler.reset()
            handler.active = false
            verify(!handler.canSlideCursor(), "not while inactive")
        }

        function test_uncertainTap() {
            context("I think that ")
            MInputMethodQuick.committedText = ""
            type("le")
            slide("f", "d")
            compare(handler.preedit, "led", "led... fits better so far")
            compare(handler.engine.preeditKeys, ["", "", "f1"], "the other key kept")
            type("t")
            compare(handler.engine.preeditKeys, ["", "", "f1", ""])
            compare(handler.engine.autocorrection, "left", "the whole word decides")
            backspace()
            compare(handler.engine.preeditKeys, ["", "", "f1"], "in step after Backspace")
            MInputMethodQuick.committedText = ""
            type("t ")
            compare(MInputMethodQuick.committedText, "left ")
            compare(handler.engine.preeditKeys, [])
        }

        function test_missingSpace() {
            context("I think ")
            compare(type("thisis "), "this is ", "two words typed as one")
            field("I think this is ")
            MInputMethodQuick.committedText = ""
            backspace()
            compare(MInputMethodQuick.committedText, "thisis ", "Backspace brings back what was typed")
            context("I think ")
            type("thisis ")
            type("a")
            handler.reset()
            compare(slips("kept").slice(-1), ["kept space missing"])
        }

        function test_withoutNumberRow() {
            keyboard.layout = withoutNumbers
            handler._updateLayout()
            compare(handler._digitKeys, false)
            compare(type("tes5 "), "tes5 ", "digits from the symbol page end the word")
            compare(type("tge "), "the ")
        }

        // The same text is read once, but the bar still shows the
        // next words whenever no word is being typed.
        function test_nextWordsKept() {
            context("I think this is the ")
            var next = bar()
            verify(next !== "", "next words after the")
            type("xq")
            verify(bar() !== next, "suggestions while typing")
            backspace()
            backspace()
            compare(handler.preedit, "")
            compare(bar(), next, "the next words again after deleting the word")
            context("I think this is the ")
            compare(bar(), next, "the same text again")
            context("I think this is a ")
            verify(bar() !== next, "another text, other next words")
        }

        // Automatic capitals off (the layout's switch): next words at a
        // sentence start keep the dictionary's case.
        function test_nextWordsCapitals() {
            context("It was late. ")
            var capital = bar()
            verify(capital !== "" && capital[0] === capital[0].toUpperCase(), "capitalised: " + capital)
            withNumbers.automaticCapitals = false
            context("It was late. ")
            var lower = bar()
            withNumbers.automaticCapitals = true
            verify(lower !== "" && lower[0] === lower[0].toLowerCase(), "dictionary case: " + lower)
            compare(lower.toLowerCase(), capital.toLowerCase())
        }

        // After an autocorrection the next words follow the corrected word
        // (until the app reports its text, the handler assumes it).
        function test_nextWordsAfterCorrection() {
            context("I think this is the ")
            var next = bar()
            context("I think this is ")
            compare(type("tge "), "the ")
            compare(bar(), next, "the next words after the, not after tge")
        }

        // After a commit the text before the cursor is the text the app will
        // report, however the field behaves: maliit's
        // copy updated at once (native apps) or not, the word being typed
        // shown in the field (the Android app tested) or not. A period
        // right after a word comes before any report.
        function test_contextAfterCommit_data() {
            return [
                { tag: "native", inserts: true, preedit: false },
                { tag: "android", inserts: false, preedit: true },
                { tag: "both", inserts: true, preedit: true },
                { tag: "neither", inserts: false, preedit: false }
            ]
        }

        function test_contextAfterCommit(data) {
            MInputMethodQuick.insertsCommits = data.inserts
            MInputMethodQuick.showsPreedit = data.preedit
            context("I think this is ")
            // The app reports its text (as after a commit; the stub only
            // changes the field when it inserts commits).
            function report(text) {
                MInputMethodQuick.surroundingText = text
                MInputMethodQuick.cursorPosition = text.length
            }
            compare(type("tge "), "the ")
            compare(handler._loggedContext, "I think this is the ")
            report("I think this is the ")
            compare(handler._loggedContext, "I think this is the ", "the report is what was assumed")
            compare(type("hpuse. "), "house. ")   // house, then . and space before any report
            compare(handler._loggedContext, "I think this is the house. ")
            report("I think this is the house. ")
            compare(handler._loggedContext, "I think this is the house. ")
            compare(type("Ut "), "It ")
            compare(handler._loggedContext, "I think this is the house. It ")
            MInputMethodQuick.showsPreedit = false
            MInputMethodQuick.insertsCommits = false
        }

        // A page rewrites the word being typed (Gecko then ends the
        // composition and ignores the next preedits): typing goes on from
        // the field's word. A late report of an earlier state changes nothing.
        function test_fieldRewritesWord() {
            MInputMethodQuick.showsPreedit = true
            context("code ")
            MInputMethodQuick.anchorPosition = 5   // a native field
            type("ab")
            compare(handler.preedit, "ab")
            MInputMethodQuick._baseCursor = -1
            MInputMethodQuick.surroundingText = "code a"   // late: an earlier state
            compare(handler.preedit, "ab", "an earlier state of the word is no rewrite")
            MInputMethodQuick.showsPreedit = false   // the composition ended
            MInputMethodQuick.surroundingText = "node AB"
            compare(handler.preedit, "ab", "other text before it: not this word")
            MInputMethodQuick.surroundingText = "code AB"
            compare(handler.preedit, "", "the word is the field's")
            var sent = MInputMethodQuick.preedits.length
            compare(type("c"), "c", "goes on as plain text: the letter alone")
            compare(MInputMethodQuick.preedits.length, sent, "no replacing preedit")
            compare(handler.preedit, "ABc")
            MInputMethodQuick.anchorPosition = -1
        }

        // Sailfish Browser on 5.2 commits each preedit and resets the input
        // method: the word goes on as plain text, a commit per letter.
        function test_resetAfterEveryPreedit() {
            context("I said ")
            MInputMethodQuick.anchorPosition = 7   // a native field
            function field(text) {
                MInputMethodQuick.surroundingText = text
                MInputMethodQuick.cursorPosition = text.length
                MInputMethodQuick.anchorPosition = text.length
            }
            type("h")
            compare(handler.preedit, "h")
            field("I said h")
            handler.reset()
            var sent = MInputMethodQuick.preedits.length
            compare(type("e"), "e", "the letter alone, committed")
            compare(MInputMethodQuick.preedits.length, sent, "no replacing preedit")
            compare(handler.preedit, "he", "the word goes on")
            field("I said he")
            compare(type("llo"), "llo")
            field("I said hello")
            compare(type(" "), " ")
            MInputMethodQuick.anchorPosition = -1
        }

        function test_backspaceEmoji_data() {
            return [
                { "tag": "ZWJ sequence", "text": "Hi \u{1F9D1}\u200D\u{1F4BB}", "left": "Hi ", "keys": 3 },
                { "tag": "family", "text": "a \u{1F468}\u200D\u{1F469}\u200D\u{1F467}", "left": "a ", "keys": 5 },
                { "tag": "skin tone", "text": "ok \u{1F44D}\u{1F3FD}", "left": "ok ", "keys": 2 },
                { "tag": "tone and ZWJ", "text": "\u{1F469}\u{1F3FF}\u200D\u{1F4BB}", "left": "", "keys": 4 },
                { "tag": "flags", "text": "\u{1F1EE}\u{1F1F9}\u{1F1EB}\u{1F1F7}", "left": "\u{1F1EE}\u{1F1F9}", "keys": 2 },
                { "tag": "keycap", "text": "x 1\uFE0F\u20E3", "left": "x ", "keys": 3 },
                { "tag": "heart", "text": "I \u2764\uFE0F", "left": "I ", "keys": 2 },
                { "tag": "subdivision flag", "text": "\u{1F3F4}\u{E0067}\u{E0062}\u{E0065}\u{E006E}\u{E0067}\u{E007F}", "left": "", "keys": 7 },
                // One code point: the app's own Backspace (Jolla's key event).
                { "tag": "single", "text": "a \u{1F642}", "left": "a \u{1F642}", "keys": 0 },
                { "tag": "accent", "text": "cafe\u0301 ", "left": "cafe\u0301 ", "keys": 0 },
            ]
        }

        // One Backspace deletes a whole emoji: one key event per code point,
        // each once the app shows the last one done.
        function test_backspaceEmoji(data) {
            MInputMethodQuick.backspaceCodePoints = 1
            context(data.text)
            MInputMethodQuick.sentKeys = []
            backspace()
            tryCompare(MInputMethodQuick, "surroundingText", data.left)
            wait(50)   // no further key events
            compare(MInputMethodQuick.sentKeys.length, data.keys)
            MInputMethodQuick.backspaceCodePoints = 0
        }

        // An app that deletes more than a code point per key event: no more
        // key events, so nothing before the emoji is lost.
        function test_backspaceEmojiWholeApp() {
            MInputMethodQuick.backspaceCodePoints = 2
            context("\u{1F44D}\u{1F44D}\u{1F3FD}")
            MInputMethodQuick.sentKeys = []
            backspace()
            wait(50)
            compare(MInputMethodQuick.sentKeys.length, 1)
            compare(MInputMethodQuick.surroundingText, "\u{1F44D}")
            MInputMethodQuick.backspaceCodePoints = 0
        }
        // Drag from Backspace: the steps it marks, back from the cursor.
        function test_dragSteps_data() {
            return [
                { "tag": "words and signs", "text": "We said hello, world", "marks": ["world", "hello, world", "said hello, world"] },
                { "tag": "spaces after", "text": "Hello world. ", "marks": ["world. ", "Hello world. ", "Hello world. "] },
                { "tag": "apostrophe and hyphen", "text": "don't re-use", "marks": ["re-use", "don't re-use"] },
                { "tag": "middle dot between l", "text": "el col·legi", "marks": ["col·legi", "el col·legi"] },
                { "tag": "middle dot as a sign", "text": "Καλά·ναι", "marks": ["ναι", "Καλά·ναι"] },
                { "tag": "signs only", "text": "...  ", "marks": ["...  ", "...  "] },
                { "tag": "lines", "text": "one\ntwo", "marks": ["two", "one\ntwo"] },
                { "tag": "Han", "text": "你好世界", "marks": ["界", "世界", "好世界"] },
                { "tag": "Han and Latin", "text": "我说hello", "marks": ["hello", "说hello"] },
                { "tag": "Han punctuation", "text": "好。对", "marks": ["对", "好。对"] },
                { "tag": "Han extension B", "text": "\u{20000}好", "marks": ["好", "\u{20000}好"] },
                { "tag": "emoji in a word", "text": "ok \u{1F44D}\u{1F3FD}", "marks": ["\u{1F44D}\u{1F3FD}", "ok \u{1F44D}\u{1F3FD}"] },
                { "tag": "emoticon", "text": "nice :) ", "marks": [":) ", "nice :) "] },
                { "tag": "emoticon with letters", "text": "ok :-D", "marks": [":-D", "ok :-D"] },
                { "tag": "signs after a space", "text": "see (this) - and", "marks": ["and", "- and", "(this) - and"] },
            ]
        }

        function test_dragSteps(data) {
            context(data.text)
            verify(handler.dragBegin())
            for (var i = 0; i < data.marks.length; ++i) {
                handler.deleteDrag.mark(i + 1)
                compare(handler.deleteDrag.marked, data.marks[i], "step " + (i + 1))
            }
            handler.deleteDrag.end()
            compare(handler.deleteDrag.marked, "")
        }

        // The split keyboard's middle column: one step per line, the marked
        // ones after two steps of the text before.
        function test_dragTokens() {
            context("We said hello, world")
            verify(handler.dragBegin())
            compare(handler.deleteDrag.tokens, [])
            handler.deleteDrag.mark(1)
            compare(handler.deleteDrag.tokens, [{ "text": "said ", "marked": false },
                                                { "text": "hello, ", "marked": false },
                                                { "text": "world", "marked": true }])
            handler.deleteDrag.mark(3)
            compare(handler.deleteDrag.tokens, [{ "text": "We ", "marked": false },
                                                { "text": "said ", "marked": true },
                                                { "text": "hello, ", "marked": true },
                                                { "text": "world", "marked": true }], "the text's start")
            handler.deleteDrag.mark(0)
            compare(handler.deleteDrag.tokens, [])
            handler.deleteDrag.mark(2)
            handler.deleteDrag.end()
            compare(handler.deleteDrag.tokens, [])
        }

        // Each step changes the field with one commit that keeps the
        // character before; back right writes the text again. The bar shows
        // what went, with the text before it.
        function test_dragDeletesAsItGoes() {
            MInputMethodQuick.insertsCommits = true
            context("We said hello, world")
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.commits = []
            verify(handler.dragBegin())
            compare(handler.deleteDrag.mark(1), 1)
            compare(MInputMethodQuick.surroundingText, "We said hello, ")
            compare(MInputMethodQuick.commits[0], [-6, 6, undefined], "the space and \"world\"")
            compare(handler.deleteDrag.mark(2), 2)
            compare(MInputMethodQuick.surroundingText, "We said ")
            compare(handler.deleteDrag.context, "We said ")
            compare(handler.deleteDrag.marked, "hello, world")
            handler.deleteDrag.mark(1)
            compare(MInputMethodQuick.surroundingText, "We said hello, ")
            handler.deleteDrag.mark(0)
            compare(MInputMethodQuick.surroundingText, "We said hello, world")
            handler.deleteDrag.mark(2)
            compare(MInputMethodQuick.commits.length, 5, "one commit per step")
            handler.deleteDrag.end()
            compare(MInputMethodQuick.surroundingText, "We said ")
            compare(MInputMethodQuick.sentKeys.length, 0, "no Backspace events")
            compare(handler.deleteDrag.count, 0)
        }

        // Firefox's address bar: while it completes an address it ignores a
        // deletion, removing only the completion. Nothing more is sent until
        // the field has reported and gone quiet; then the drag goes on from
        // what it shows.
        function test_dragFieldIgnoresChange() {
            context("go to example.com")
            MInputMethodQuick.cursorPosition = 13   // ".com" completed after the cursor
            MInputMethodQuick.committedText = ""
            MInputMethodQuick.commits = []
            verify(handler.dragBegin())
            compare(handler.deleteDrag.mark(1), 1)
            compare(MInputMethodQuick.commits.length, 1, "the deletion sent")
            MInputMethodQuick.surroundingText = "go to example"   // only the completion went
            compare(handler.deleteDrag.mark(2), 2, "the drag goes on")
            compare(MInputMethodQuick.commits.length, 1, "nothing more while the field disagrees")
            wait(450)
            compare(MInputMethodQuick.commits, [[-8, 8, undefined], [-11, 11, undefined]],
                    "then from what the field shows to the finger's step")
            handler.deleteDrag.end()
        }

        // Apps that report only once the finger has lifted: the bar alone
        // follows; the field gets the rest once it has reported.
        function test_dragAppliedAfterLift() {
            context("one two three")
            MInputMethodQuick.commits = []
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            handler.deleteDrag.mark(2)
            compare(MInputMethodQuick.commits.length, 1, "waits for the field")
            compare(handler.deleteDrag.marked, "two three")
            handler.deleteDrag.end()
            field("one two ")   // text and cursor: two signals, one report
            wait(1100)
            compare(MInputMethodQuick.commits, [[-6, 6, undefined], [-5, 5, undefined]], "\"two \" after the lift, once")
        }

        // Dragged back before the field reported: written back only once it
        // shows the deletion, never on a guess.
        function test_dragNoWriteBackOnAGuess() {
            context("one two three")
            MInputMethodQuick.commits = []
            MInputMethodQuick.committedText = ""
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            handler.deleteDrag.mark(0)
            handler.deleteDrag.end()
            compare(MInputMethodQuick.commits.length, 1, "only the deletion")
            field("one two three")   // the app ignored it
            wait(450)
            compare(MInputMethodQuick.commits.length, 1, "nothing to write back")
            context("one two three")
            MInputMethodQuick.commits = []
            MInputMethodQuick.committedText = ""
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            handler.deleteDrag.mark(0)
            handler.deleteDrag.end()
            field("one two ")   // it took the deletion
            wait(450)
            compare(MInputMethodQuick.committedText, " three", "written back once")
        }

        // A field that reports late: the next step waits for the report,
        // then goes straight to where the finger is.
        function test_dragWaitsForTheField() {
            context("one two three")
            MInputMethodQuick.commits = []
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            handler.deleteDrag.mark(2)
            compare(MInputMethodQuick.commits.length, 1, "waits")
            compare(handler.deleteDrag.marked, "two three", "the bar follows the finger")
            field("one two ")
            wait(0)
            compare(MInputMethodQuick.commits, [[-6, 6, undefined], [-5, 5, undefined]], "then one commit to step 2")
            field("one ")
            handler.deleteDrag.mark(0)
            compare(MInputMethodQuick.committedText.slice(-9), "two three", "written back once")
            handler.deleteDrag.end()
        }

        // A drag after Backspace repeated: the field may still be applying
        // the last deletions (Android apps). The drag waits until it stops
        // reporting, then goes on from its text.
        function test_dragAfterRepeat() {
            context("one two three")
            MInputMethodQuick.commits = []
            verify(handler.dragBegin(true))
            compare(handler.deleteDrag.mark(1), 1)
            compare(handler.deleteDrag.marked, "three")
            compare(MInputMethodQuick.commits.length, 0, "waits for the field")
            field("one two th")   // late deletions arrive
            compare(handler.deleteDrag.marked, "th", "from the field's text")
            compare(MInputMethodQuick.commits.length, 0)
            wait(400)
            compare(MInputMethodQuick.commits, [[-3, 3, undefined]], "then \"th\" goes")
            handler.deleteDrag.end()
        }

        // To the field's start: all but the first character, then a Backspace.
        function test_dragToFieldStart() {
            MInputMethodQuick.insertsCommits = true
            MInputMethodQuick.backspaceCodePoints = 1
            context("one two")
            MInputMethodQuick.sentKeys = []
            verify(handler.dragBegin())
            compare(handler.deleteDrag.mark(5), 2)
            compare(MInputMethodQuick.surroundingText, "")
            compare(MInputMethodQuick.sentKeys, [Qt.Key_Backspace])
            handler.deleteDrag.mark(0)
            compare(MInputMethodQuick.surroundingText, "one two")
            handler.deleteDrag.end()
            MInputMethodQuick.backspaceCodePoints = 0
        }

        // The character kept is a whole code point.
        function test_dragKeepsSurrogatePair() {
            MInputMethodQuick.insertsCommits = true
            context("\u{20000}好")
            MInputMethodQuick.committedText = ""
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            compare(MInputMethodQuick.committedText, "\u{20000}")
            compare(MInputMethodQuick.surroundingText, "\u{20000}")
            handler.deleteDrag.end()
        }

        // Back to the start: the field as it was.
        function test_dragBackToStart() {
            MInputMethodQuick.insertsCommits = true
            context("zero one two")
            MInputMethodQuick.sentKeys = []
            verify(handler.dragBegin())
            handler.deleteDrag.mark(2)
            compare(MInputMethodQuick.surroundingText, "zero ")
            handler.deleteDrag.mark(0)
            handler.deleteDrag.end()
            compare(MInputMethodQuick.sentKeys.length, 0)
            compare(MInputMethodQuick.surroundingText, "zero one two")
        }

        // The word being typed is the first step: its preedit is hidden, and
        // shown again on the way back; gone once the drag ends past it.
        function test_dragWithWordTyped() {
            MInputMethodQuick.insertsCommits = true
            context("Hi there ")
            type("wor")
            compare(handler.preedit, "wor")
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.preedits = []
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            compare(handler.deleteDrag.marked, "wor")
            var p = MInputMethodQuick.preedits
            compare(p[p.length - 1][0], "", "the preedit hidden")
            handler.deleteDrag.mark(0)
            p = MInputMethodQuick.preedits
            compare(p[p.length - 1][0], "wor", "shown again")
            handler.deleteDrag.mark(2)
            compare(handler.deleteDrag.marked, "there wor")
            compare(MInputMethodQuick.surroundingText, "Hi ")
            handler.deleteDrag.end()
            compare(handler.preedit, "")
            compare(MInputMethodQuick.sentKeys.length, 0)
        }

        // An Android app's plain word is text in the field: the drag deletes
        // it as such (nothing to hide), and it is no longer being typed.
        function test_dragPlainWord() {
            context("I think ")
            type("tga")
            handler.reset()
            field("I think tga")
            type("t")
            compare(handler.preedit, "tgat")
            field("I think tgat")
            MInputMethodQuick.insertsCommits = true
            MInputMethodQuick.preedits = []
            MInputMethodQuick.commits = []
            verify(handler.dragBegin())
            compare(handler.preedit, "", "no longer typed")
            handler.deleteDrag.mark(1)
            compare(MInputMethodQuick.surroundingText, "I think ")
            compare(MInputMethodQuick.commits, [[-5, 5, undefined]], "one commit, the space kept")
            compare(MInputMethodQuick.preedits, [], "nothing underlined or hidden")
            handler.deleteDrag.mark(0)
            compare(MInputMethodQuick.surroundingText, "I think tgat")
            handler.deleteDrag.end()
            compare(handler.preedit, "")
        }

        // The field's reports during the drag take no word back.
        function test_dragNoTakeBack() {
            MInputMethodQuick.insertsCommits = true
            context("one two")
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            wait(600)   // the finger rests
            MInputMethodQuick.surroundingText = "one"   // a word right before the cursor
            MInputMethodQuick.cursorPosition = 3
            wait(600)
            compare(handler.preedit, "")
            handler.deleteDrag.end()
        }

        // After a drag the bar offers the deleted text back: one commit, the
        // steps one per line for the split column.
        function test_dragRestore() {
            MInputMethodQuick.insertsCommits = true
            context("We said hello, world")
            keyboard.expandedPaste = true
            verify(handler.dragBegin())
            compare(keyboard.expandedPaste, false, "as after a key")
            handler.deleteDrag.mark(2)
            handler.deleteDrag.end()
            compare(MInputMethodQuick.surroundingText, "We said ")
            verify(handler.deleteDrag.offering)
            compare(handler.deleteDrag.offer, "hello, world")
            compare(handler.deleteDrag.offerSteps, ["hello, ", "world"])
            MInputMethodQuick.commits = []
            handler.deleteDrag.restore()
            compare(MInputMethodQuick.surroundingText, "We said hello, world")
            compare(MInputMethodQuick.commits.length, 1, "one commit")
            verify(!handler.deleteDrag.offering)
            compare(type("!"), "!", "typing goes on after it")
        }

        // The offer goes with the next key, or when the field shows other text.
        function test_dragRestoreDismissed() {
            MInputMethodQuick.insertsCommits = true
            context("one two")
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            handler.deleteDrag.end()
            verify(handler.deleteDrag.offering)
            type("x")
            verify(!handler.deleteDrag.offering, "a key")
            context("one two")
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            handler.deleteDrag.end()
            verify(handler.deleteDrag.offering)
            MInputMethodQuick.cursorPosition = 1
            verify(!handler.deleteDrag.offering, "the cursor moved")
            MInputMethodQuick.commits = []
            handler.deleteDrag.restore()
            compare(MInputMethodQuick.commits.length, 0, "nothing sent")
        }

        // The offer belongs to the handler and the field: it goes when the
        // handler is made inactive, and another field ends a drag as it is.
        function test_dragOfferLeavesWithField() {
            MInputMethodQuick.insertsCommits = true
            context("one two")
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            handler.deleteDrag.end()
            verify(handler.deleteDrag.offering)
            handler.active = false
            verify(!handler.deleteDrag.offering, "handler inactive")
            handler.active = true
            context("one two")
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            MInputMethodQuick.focusTargetChanged(true)
            verify(!handler.deleteDrag.dragging, "another field")
            verify(!handler.deleteDrag.offering)
            compare(handler.deleteDrag.mark(0), -1)
        }

        // The word being typed comes back as the word being typed.
        function test_dragRestoreWordTyped() {
            MInputMethodQuick.insertsCommits = true
            context("Hi there ")
            type("wor")
            verify(handler.dragBegin())
            handler.deleteDrag.mark(2)
            handler.deleteDrag.end()
            compare(handler.preedit, "")
            compare(handler.deleteDrag.offer, "there wor")
            handler.deleteDrag.restore()
            compare(MInputMethodQuick.surroundingText, "Hi there ")
            compare(handler.preedit, "wor")
            compare(MInputMethodQuick.preedits.slice(-1)[0][0], "wor")
            compare(type("ld "), "world ")
        }

        // Another key while dragging (a second finger) ends the drag as it is.
        function test_dragEndsOnAnotherKey() {
            MInputMethodQuick.insertsCommits = true
            context("one two")
            verify(handler.dragBegin())
            handler.deleteDrag.mark(1)
            type("x")
            verify(!handler.deleteDrag.dragging)
            compare(handler.deleteDrag.mark(0), -1)
            compare(MInputMethodQuick.surroundingText, "one ")
        }

        // No drag where the text is hidden (a password): it would show in the bar.
        function test_dragNotInHiddenText() {
            context("secret")
            MInputMethodQuick.hiddenText = true
            verify(!handler.dragBegin())
            MInputMethodQuick.hiddenText = false
            context("")
            verify(!handler.dragBegin(), "nothing to mark")
        }

        // Recent emoji: the most used first, older uses fading; a new one
        // always gets in, at the end when full.
        function test_emojiRecent() {
            var stored = ""
            var use = function(e) { stored = EmojiUtil.recentUse(stored, e) }
            use("a"); use("b"); use("b")
            compare(EmojiUtil.recentList(stored), ["b", "a"])
            use("c")
            compare(EmojiUtil.recentList(stored), ["b", "c", "a"], "the latest before an equal or older one")
            for (var i = 0; i < 40; ++i)
                use("x" + i)
            var list = EmojiUtil.recentList(stored)
            compare(list.length, EmojiUtil.recentMax)
            compare(list[0], "x39", "the latest single use first")
            verify(list.indexOf("b") > 0, "used twice: still there")
            verify(list.indexOf("a") < 0, "used once long ago: gone")
            // Full of emoji used more often: a new one still gets in.
            stored = ""
            for (var round = 0; round < 3; ++round)
                for (i = 0; i < EmojiUtil.recentMax; ++i)
                    use("y" + i)
            use("new")
            list = EmojiUtil.recentList(stored)
            compare(list.length, EmojiUtil.recentMax)
            verify(list.indexOf("new") >= 0)
            compare(EmojiUtil.recentList(""), [])
            // Removed by hand.
            stored = ""
            use("z0"); use("z0"); use("z1"); use("z2")
            compare(EmojiUtil.recentList(EmojiUtil.recentForget(stored, "z1")), ["z0", "z2"])
        }
        // A key typed while the emoji panel is open goes to the layout's
        // recent emoji (the layout leaves out the settings' preview field).
        function test_emojiFromThePanel() {
            var layout = Qt.createQmlObject('import QtQuick 2.15; Item { property bool emojiView: true; property var used: []; '
                                            + 'function emojiUsed(e) { used = used.concat([e]) } }', root)
            var key = Qt.createQmlObject('import QtQuick 2.15; import com.jolla.keyboard 1.0; Item { property int keyType: KeyType.PopupKey; '
                                         + 'property string text: "\u{1F600}"; property int key: 0 }', root)
            var saved = keyboard.layout
            keyboard.layout = layout
            tap(key)
            compare(layout.used, ["\u{1F600}"])
            layout.emojiView = false
            tap(key)
            compare(layout.used, ["\u{1F600}"], "panel closed")
            keyboard.layout = saved
            key.destroy()
            layout.destroy()
        }

        // The variants picked from emoji's menus: the latest per emoji; the
        // emoji itself takes its entry out.
        function test_emojiPicked() {
            var stored = EmojiUtil.pick("", "\u{1F44D}", "\u{1F44D}\u{1F3FD}")
            stored = EmojiUtil.pick(stored, "\u{1F9D1}", "\u{1F469}")
            stored = EmojiUtil.pick(stored, "\u{1F44D}", "\u{1F44D}\u{1F3FF}")
            var map = EmojiUtil.pickedMap(stored)
            compare(map["\u{1F44D}"], "\u{1F44D}\u{1F3FF}")
            compare(map["\u{1F9D1}"], "\u{1F469}")
            map = EmojiUtil.pickedMap(EmojiUtil.pick(stored, "\u{1F44D}", "\u{1F44D}"))
            compare(map["\u{1F44D}"], undefined)
            compare(map["\u{1F9D1}"], "\u{1F469}")
            compare(Object.keys(EmojiUtil.pickedMap("")).length, 0)
        }
        // A script error in the key's handling: the key goes through
        // (false) instead of leaving Jolla's keyboard with a stuck touch point.
        function test_keyErrorGoesThrough() {
            handler.pressedKey = null
            compare(handler.handleKeyClick(), false)
        }

        // The plain handler (fields without prediction: passwords, e-mail,
        // URL, autocomplete="off"): keys straight to the field, an autofill
        // pick replaces the field.
        function test_plainHandler() {
            var plain = plainHandler
            compare(plain.handleKeyClick(), false, "Jolla's InputHandler commits the key")
            MInputMethodQuick.surroundingText = "ecos"
            MInputMethodQuick.cursorPosition = 4
            MInputMethodQuick.commits = []
            MInputMethodQuick.committedText = ""
            plain.select("ecosia.org", 0)
            compare(MInputMethodQuick.commits, [[-4, 4, undefined]])
            compare(MInputMethodQuick.committedText, "ecosia.org")
        }

        // The text of the signal, an older entry's too.
        function test_pasteOlder() {
            MInputMethodQuick.committedText = ""
            plainHandler.paste("older")
            compare(MInputMethodQuick.committedText, "older")
            MInputMethodQuick.committedText = ""
            handler.paste("older")
            compare(MInputMethodQuick.committedText, "older")
        }

        // The emoji button follows the layout: none where it allows no emoji
        // (passwords), and only with a layout that has the panel.
        function test_emojiButtonAllowed() {
            var b = Qt.createQmlObject('import QtQuick 2.15; import Parrotfish.Keyboard 1.0; EmojiBarButton {'
                + ' layout: QtObject { property bool emojiView: false; property bool emojiAllowed: false } }', root)
            compare(b.available, false, "not allowed")
            b.layout.emojiAllowed = true
            compare(b.available, true)
            b.layout = Qt.createQmlObject('import QtQuick 2.15; QtObject { property bool emojiView: false }', root)
            compare(b.available, true, "a layout without the rule")
            b.layout = null
            compare(b.available, false, "no layout")
            b.destroy()
        }

        // An emoticon before the cursor: the emoji button offers its emoji,
        // replaceEmoticon() (a tap on it) puts it in the emoticon's place.
        function test_emoticon() {
            context("Hi ")
            type(":)")
            compare(handler.emoticonBefore.emoji, "\u{1F642}")
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.commits = []
            MInputMethodQuick.committedText = ""
            handler._reported = true
            handler.replaceEmoticon()
            compare(handler._reported, false, "our own change: a report follows")
            compare(MInputMethodQuick.commits, [[-2, 2, undefined]], "one change")
            compare(MInputMethodQuick.sentKeys, [])
            compare(MInputMethodQuick.committedText, "\u{1F642}")
            compare(handler.emoticonBefore, null)

            // Partly the word being typed: :P has its P there.
            context("ok ")
            type(":P")
            compare(handler.preedit, "P")
            compare(handler.emoticonBefore.emoji, "\u{1F61B}")
            MInputMethodQuick.commits = []
            MInputMethodQuick.preedits = []
            MInputMethodQuick.committedText = ""
            handler.replaceEmoticon()
            compare(MInputMethodQuick.preedits, [["", undefined, undefined, undefined]],
                    "the P goes first: some Android apps ignore a replacement while a preedit is shown")
            compare(MInputMethodQuick.commits, [[-1, 1, undefined]], "then the committed colon")
            compare(handler.preedit, "")
            compare(MInputMethodQuick.committedText, "\u{1F61B}")

            context("")
            type("XD")
            compare(handler.emoticonBefore.emoji, "\u{1F606}")
            // (Switching fields commits XD: the app reports nothing here.)
            context("see http:/")
            MInputMethodQuick.report()
            compare(handler.emoticonBefore, null, "not after a letter")
            context("I <3")
            compare(handler.emoticonBefore.emoji, "\u2764\uFE0F")
            context("so >:(")
            compare(handler.emoticonBefore.text, ">:(", "the longest")
            context("yes \\m/")
            compare(handler.emoticonBefore.emoji, "\u{1F918}")
            context("\\o/")
            compare(handler.emoticonBefore.text, "\\o/", "not o/")
            context("hi o/")
            compare(handler.emoticonBefore.emoji, "\u{1F44B}")
        }
        // The same with an app that reports commits at once.
        function test_emoticonReported() {
            MInputMethodQuick.insertsCommits = true
            context("Hi ")
            type(":)")
            verify(handler.emoticonBefore !== null, ":) reported")
            context("")
            type("XD")
            verify(handler.emoticonBefore !== null, "XD")
            MInputMethodQuick.insertsCommits = false
        }

        // An app that shows the word being typed in its text: :D is not :DD.
        function test_emoticonShownPreedit() {
            MInputMethodQuick.showsPreedit = true
            MInputMethodQuick.insertsCommits = true
            context("Hi ")
            type(":D")
            compare(MInputMethodQuick.surroundingText, "Hi :D", "the app shows the D")
            compare(handler.emoticonBefore.emoji, "\u{1F600}")
            MInputMethodQuick.commits = []
            handler.replaceEmoticon()
            compare(MInputMethodQuick.commits, [[-1, 1, undefined]], "only the colon")
            compare(MInputMethodQuick.surroundingText, "Hi \u{1F600}")
            context("")
            type("XD")
            compare(handler.emoticonBefore.emoji, "\u{1F606}")
            MInputMethodQuick.showsPreedit = false
            MInputMethodQuick.insertsCommits = false
        }
        // Period on double space (on by default): a second Space within a
        // second after a word puts a period before the first; Backspace
        // straight after goes back to the one space.
        function test_doubleSpacePeriod() {
            // A new field each time: nothing reported from the last one.
            var fresh = function(text) {
                context(text)
                MInputMethodQuick.report()
            }
            fresh("I think it is ")
            MInputMethodQuick.commits = []
            compare(type("good  "), "good . ", "the period and the space in the space's place")
            compare(MInputMethodQuick.commits.slice(-1), [[-1, 1, undefined]])
            compare(handler._currentTextBefore(), "I think it is good. ")
            compare(keyboard.shiftState, ShiftState.AutoShift)
            compare(type(" "), " ", "a third Space: just a space")
            fresh("I think it is ")
            type("good  ")
            MInputMethodQuick.commits = []
            MInputMethodQuick.committedText = ""
            keyboard.shiftState = ShiftState.NoShift
            backspace()
            compare(MInputMethodQuick.commits, [[-2, 2, undefined]], "the period and the space")
            compare(keyboard.shiftState, ShiftState.AutoShift, "a sentence's start again")
            compare(MInputMethodQuick.committedText, " ")
            compare(handler._currentTextBefore(), "I think it is good ")
            fresh("I was born in ")
            compare(type("1984  "), "1984 . ", "after a digit too")
            fresh("I think it is ")
            compare(type("good,  "), "good,  ", "not after punctuation")
            fresh("I think it is ")
            type("good ")
            Clock.advance(1500)
            compare(type(" "), " ", "not after a pause")
            fresh("I think it is ")
            type("goo")
            handler.select("good", 0)
            compare(type(" "), ". ", "after a picked suggestion's space")
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal",
                             "/apps/parrotfish-keyboard/double-space-period": false }
            fresh("I think it is ")
            compare(type("good  "), "good  ", "off")
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
        }

        // Replace emoticons (off by default): Space turns the emoticon into
        // its emoji; Backspace straight after brings the emoticon back.
        function test_emoticonOnSpace() {
            context("Hi ")
            MInputMethodQuick.committedText = ""
            type(":D ")
            compare(MInputMethodQuick.committedText, ":D ", "off: only offered")
            var values = { "/apps/parrotfish-keyboard/languages": "en",
                           "/apps/parrotfish-keyboard/autocorrect": "normal",
                           "/apps/parrotfish-keyboard/replace-emoticons": true }
            Dconf.values = values
            context("Hi ")
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.commits = []
            compare(type(":D "), ":\u{1F600} ", "the emoji and the space in the colon's place")
            compare(MInputMethodQuick.commits.slice(-1), [[-1, 1, undefined]], "one change")
            MInputMethodQuick.commits = []
            MInputMethodQuick.committedText = ""
            backspace()
            compare(MInputMethodQuick.commits, [[-3, 3, undefined]], "the emoji and the space")
            compare(MInputMethodQuick.committedText, ":D ")
            context("I ")
            compare(type("<3 "), "<3\u2764\uFE0F ")
            MInputMethodQuick.commits = []
            backspace()
            compare(MInputMethodQuick.commits, [[-3, 3, undefined]], "two code units and the space")
            compare(MInputMethodQuick.sentKeys, [], "no key events")
            // A word that is plain text (an Android app's word taken back): the D goes too.
            context("Hi ")
            handler._fieldWriter.reopen("", true)   // as an Android app's word taken back
            type(":D")
            MInputMethodQuick.commits = []
            type(" ")
            compare(MInputMethodQuick.commits, [[-2, 2, undefined]])
            handler._fieldWriter.leave()
            // A field that reports no text: the undo's Backspace events, one per code point.
            context("Hi ")
            MInputMethodQuick.surroundingTextValid = false
            type(":D ")
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.committedText = ""
            backspace()
            compare(MInputMethodQuick.sentKeys, [Qt.Key_Backspace, Qt.Key_Backspace], "the emoji and the space")
            compare(MInputMethodQuick.committedText, ":D ")
            Dconf.values = { "/apps/parrotfish-keyboard/languages": "en",
                             "/apps/parrotfish-keyboard/autocorrect": "normal" }
        }
    }
}
