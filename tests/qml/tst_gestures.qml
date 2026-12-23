// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

import QtQuick 2.15
import QtTest 1.2
import QtFeedback 5.0
import com.jolla.keyboard 1.0
import com.meego.maliitquick 1.0
import Nemo.Configuration 1.0
import "parrotfish"

// The three gestures that start on a key (ctest: qml-gestures): the drag
// from Backspace, the slide on the spacebar, swipe typing. All three listen
// at once, as in a layout, to a stand-in for Jolla's keyboard, which hears
// of every touch first and treats it as KeyboardBase.qml does.
Item {
    id: root
    width: 1000; height: 500

    QtObject {
        id: buttonPressEffect
        property int effect: ThemeEffect.PressWeak
        property var played: []
        function play() { played = played.concat([effect]) }
    }

    Item {
        id: keyboard
        anchors.fill: parent

        property Item layout: layoutItem
        property bool interactive: true
        property bool moving: false
        property bool languageSelectionPopupVisible: false
        property var inputHandler: handler
        property var down: ({})       // the key under each touch it follows
        property var clicked: []
        property var canceled: []     // touches the gestures canceled

        function keyAt(x, y) {
            var item = layoutItem.childAt(x - layoutItem.x, y - layoutItem.y)
            return item && item.keyType !== undefined ? item : null
        }

        function cancelTouchPoint(id) {
            canceled = canceled.concat([id])
            forget(id)
        }

        function forget(id) {
            if (down[id])
                down[id].pressed = false
            delete down[id]
        }

        function press(points) {
            if (languageSelectionPopupVisible) {
                area.pressed(points)
                return
            }
            for (var i = 0; i < points.length; ++i) {
                var key = keyAt(points[i].x, points[i].y)
                down[points[i].pointId] = key
                if (key)
                    key.pressed = true
                buttonPressEffect.play()
            }
            if (Object.keys(down).length > 1)
                interactive = false
            area.pressed(points)
        }

        function lift(point) {
            if (languageSelectionPopupVisible) {   // the popup's choice; still fading out
                for (var id in down)
                    forget(id)
                area.released([point])
                return
            }
            if (down[point.pointId])
                clicked = clicked.concat([down[point.pointId].text])
            forget(point.pointId)
            if (Object.keys(down).length === 0)
                interactive = true
            area.released([point])
        }

        Item {
            id: area
            anchors.fill: parent
            property int maximumTouchPoints: 10
            property bool mouseEnabled: true
            signal pressed(var touchPoints)
            signal updated(var touchPoints)
            signal released(var touchPoints)
            signal canceled(var touchPoints)
        }

        // Keys of 100 x 100 in two rows, then the spacebar and Backspace.
        Item {
            id: layoutItem
            y: 100
            width: 1000; height: 300

            property QtObject attributes: QtObject {
                property bool inSymView: false
                property bool inSymView2: false
            }
            property int longPressDelay: 400
            property int keyGap: 5
            property bool spaceMenuOpen: false

            Repeater {
                model: "qwertyuiopasdfghjkl1".split("")
                TestKey {
                    x: (index % 10) * 100
                    y: Math.floor(index / 10) * 100
                    text: modelData
                }
            }
            TestKey {
                id: space
                x: 300; y: 200; width: 400
                text: " "
                SpaceCursor { layout: layoutItem }
            }
            TestKey {
                id: backspace
                x: 850; y: 200; width: 150
                keyType: KeyType.FunctionKey
                BackspaceDrag {}
            }
            Loader {
                id: swipeLoader
                sourceComponent: SwipeTyping { layout: layoutItem }
            }
        }

        Item {
            id: otherLayout
            width: 1000; height: 300
        }
    }

    component TestKey: Item {
        width: 100; height: 100
        property int keyType: KeyType.CharacterKey
        property string text
        property bool pressed: false
        property QtObject palette: QtObject {
            property color highlightColor: "blue"
            property color primaryColor: "white"
        }
    }

    QtObject {
        id: handler

        property bool allows: true       // a drag, a slide, a swipe
        property var begun: []           // dragBegin()'s argument, each time
        property int slidesBegun: 0
        property int slidesEnded: 0
        property var words: []           // [path, doubles] of each swipe

        property QtObject engine: QtObject {
            function isLetter(text) { return /[a-z]/.test(text) }
            function log(message) {}
        }
        property QtObject deleteDrag: QtObject {
            property bool hinting: false
            property var marks: []
            property int ends: 0
            property bool dead: false    // ended by the handler
            function mark(n) {
                if (dead)
                    return -1
                marks = marks.concat([n])
                return n
            }
            function end() { ++ends }
        }

        function dragBegin(repeated) {
            begun = begun.concat([repeated])
            return allows
        }
        function canSlideCursor() { return allows }
        function cursorSlideBegin() { ++slidesBegun }
        function cursorSlideEnd() { ++slidesEnded }
        function canSwipe() { return allows }
        function swipeWord(path, doubles) { words = words.concat([[path, doubles]]) }
    }

    // As Jolla's handlers: none of our functions.
    QtObject {
        id: jollaHandler
        property string preedit: ""
    }

    // What the three have in common; the key and a way to start from it.
    readonly property var starts: [
        {"tag": "Backspace", "x": 950, "y": 350, "dx": -60, "dy": 0, "key": backspace},
        {"tag": "spacebar", "x": 500, "y": 350, "dx": 60, "dy": 0, "key": space},
        {"tag": "swipe", "x": 250, "y": 150, "dx": 100, "dy": 0, "key": null}
    ]

    TestCase {
        name: "Gestures"
        when: windowShown

        readonly property var deleteDrag: handler.deleteDrag

        function initTestCase() {
            compare(area.width, 1000)
        }

        function init() {
            for (var id in keyboard.down)   // a failed test's
                cancel(0, 0, Number(id))
            keyboard.interactive = true
            keyboard.languageSelectionPopupVisible = false
            keyboard.layout = layoutItem
            layoutItem.spaceMenuOpen = false
            layoutItem.attributes.inSymView = false
            backspace.visible = true
            buttonPressEffect.effect = ThemeEffect.PressWeak
            swipeLoader.active = true
            Dconf.values = {"/apps/parrotfish-keyboard/space-cursor": true}
            MInputMethodQuick.surroundingText = "one two three four"
            MInputMethodQuick.cursorPosition = 8
            MInputMethodQuick.anchorPosition = 8
            MInputMethodQuick.sentKeys = []
            MInputMethodQuick.commits = []
            buttonPressEffect.played = []
            FeedbackLog.played = []
            keyboard.inputHandler = handler
            keyboard.clicked = []
            keyboard.canceled = []
            handler.allows = true
            handler.begun = []
            handler.slidesBegun = 0
            handler.slidesEnded = 0
            handler.words = []
            deleteDrag.marks = []
            deleteDrag.ends = 0
            deleteDrag.dead = false
        }

        // Nothing may stay behind: no touch, no lit key, no lock, no mute.
        function cleanup() {
            compare(Object.keys(keyboard.down).length, 0, "a touch is left")
            verify(!backspace.pressed && !space.pressed, "a key stays lit")
            verify(!deleteDrag.hinting, "the hint stays")
            compare(buttonPressEffect.effect, ThemeEffect.PressWeak, "Jolla's buzz stays muted")
            compare(keyboard.interactive, true, "layout swipes stay locked")
        }

        function at(x, y, id) {
            return {"pointId": id || 1, "x": x, "y": y}
        }
        function press(x, y, id) { keyboard.press([at(x, y, id)]) }
        function move(x, y, id) { area.updated([at(x, y, id)]) }
        function lift(x, y, id) { keyboard.lift(at(x, y, id)) }
        // The system takes the touch: Jolla's keyboard drops it, no more.
        function cancel(x, y, id) {
            keyboard.forget(id || 1)
            area.canceled([at(x, y, id)])
        }

        // How often the row's gesture has started.
        function started(row) {
            return row.tag === "Backspace" ? handler.begun.length
                    : row.tag === "spacebar" ? handler.slidesBegun : keyboard.canceled.length
        }
        function ended(row) {
            return row.tag === "Backspace" ? deleteDrag.ends
                    : row.tag === "spacebar" ? handler.slidesEnded : handler.words.length
        }

        // All three.

        function test_tap_data() { return starts }
        function test_tap(row) {
            press(row.x, row.y)
            compare(keyboard.interactive, false, "no layout swipe from here")
            move(row.x + row.dx / 10, row.y + 5)
            lift(row.x + row.dx / 10, row.y + 5)
            compare(started(row), 0)
            compare(ended(row), 0)
            compare(keyboard.canceled, [], "the key is Jolla's")
            compare(keyboard.clicked.length, 1)
            compare(keyboard.interactive, true)
        }

        function test_start_data() { return starts }
        function test_start(row) {
            press(row.x, row.y)
            move(row.x + row.dx, row.y)
            compare(started(row), 1)
            compare(keyboard.canceled, [1], "the key types nothing")
            if (row.key)
                verify(row.key.pressed, "but stays lit")
            compare(ended(row), 0)
            lift(row.x + row.dx, row.y)
            compare(ended(row), 1)
            compare(keyboard.clicked, [])
            press(row.x, row.y)
            move(row.x + row.dx, row.y)
            compare(started(row), 2, "and again")
            lift(row.x + row.dx, row.y)
        }

        function test_canceledBeforeTheStart_data() { return starts }
        function test_canceledBeforeTheStart(row) {
            press(row.x, row.y)
            cancel(row.x, row.y)
            compare(started(row), 0)
            compare(keyboard.interactive, true)
            press(row.x, row.y)
            move(row.x + row.dx, row.y)
            compare(started(row), 1, "the next touch counts")
            lift(row.x + row.dx, row.y)
        }

        function test_canceledAfterTheStart_data() { return starts }
        function test_canceledAfterTheStart(row) {
            press(row.x, row.y)
            move(row.x + row.dx, row.y)
            cancel(row.x + row.dx, row.y)
            compare(ended(row), row.tag === "swipe" ? 0 : 1, "a canceled swipe is no word")
            compare(keyboard.interactive, true)
        }

        // The touch was given up as a drag, but had locked the layout swipes.
        function test_canceledOnceGivenUp_data() { return starts }
        function test_canceledOnceGivenUp(row) {
            press(row.x, row.y)
            if (row.tag === "swipe")
                move(row.x + 170, row.y)   // two taps in one touch
            else
                move(row.x, row.y - 80)
            move(row.x + row.dx, row.y)
            compare(started(row), 0)
            compare(keyboard.interactive, false)
            cancel(row.x, row.y)
            compare(keyboard.interactive, true)
        }

        function test_otherTouchesAreNotTheirs_data() { return starts }
        function test_otherTouchesAreNotTheirs(row) {
            press(row.x, row.y)
            move(row.x + row.dx, row.y, 7)
            compare(started(row), 0)
            area.canceled([at(row.x, row.y, 7)])
            compare(keyboard.interactive, false)
            move(row.x + row.dx, row.y)
            compare(started(row), 1)
            area.released([at(row.x, row.y, 7)])
            compare(ended(row), 0)
            lift(row.x + row.dx, row.y)
            compare(ended(row), 1)
        }

        function test_menuOpens_data() { return starts.slice(0, 2) }
        function test_menuOpens(row) {
            press(row.x, row.y)
            keyboard.languageSelectionPopupVisible = true
            move(row.x + row.dx, row.y)
            keyboard.languageSelectionPopupVisible = false
            move(row.x + 2 * row.dx, row.y)
            compare(started(row), 0, "the touch is the menu's")
            lift(row.x, row.y)

            press(row.x, row.y)
            move(row.x + row.dx, row.y)
            keyboard.languageSelectionPopupVisible = true
            move(row.x + 2 * row.dx, row.y)
            compare(ended(row), 1)
            verify(!row.key.pressed)
            lift(row.x, row.y)
            compare(ended(row), 1)
            compare(keyboard.interactive, true, "Jolla's keyboard leaves it off here")
        }

        function test_refused_data() { return starts }
        function test_refused(row) {
            handler.allows = false
            press(row.x, row.y)
            compare(keyboard.interactive, row.tag !== "Backspace", "Backspace asks only at the start")
            move(row.x + row.dx, row.y)
            handler.allows = true
            move(row.x + 2 * row.dx, row.y)
            compare(keyboard.canceled, [])
            compare(ended(row), 0)
            lift(row.x, row.y)
        }

        function test_refusedAtTheStart_data() { return starts }
        function test_refusedAtTheStart(row) {
            press(row.x, row.y)
            handler.allows = false
            move(row.x + row.dx, row.y)
            compare(keyboard.canceled, [])
            handler.allows = true
            move(row.x + 1.2 * row.dx, row.y)
            compare(keyboard.canceled.length, row.tag === "swipe" ? 1 : 0, "only a swipe asks again")
            lift(row.x + 1.2 * row.dx, row.y)
        }

        // Another layout is showing; this one's keys are still there.
        function test_otherLayout_data() { return starts }
        function test_otherLayout(row) {
            keyboard.layout = otherLayout
            press(row.x, row.y)
            compare(keyboard.interactive, true)
            move(row.x + row.dx, row.y)
            compare(started(row), 0)
            lift(row.x, row.y)
        }

        // The drag from Backspace.

        function test_backspaceSteps() {
            press(950, 350)
            move(901, 350)
            compare(handler.begun, [], "half a key to go")
            move(900, 350)
            compare(handler.begun, [false])
            move(821, 350)
            move(820, 350)
            move(740, 350)
            move(890, 350)
            move(940, 350)
            compare(deleteDrag.marks, [1, 1, 2, 3, 1, 0])
            compare(FeedbackLog.played, [1, 2, 3, 1, 0].map(function() { return ThemeEffect.PressWeak }),
                    "a tick per change")
            lift(940, 350)
            FeedbackLog.played = []
            press(950, 350)
            move(890, 350)
            lift(890, 350)
            press(950, 350)
            move(890, 350)
            compare(FeedbackLog.played.length, 2, "each drag from nothing marked")
            lift(890, 350)
        }

        function test_backspaceHidden() {
            backspace.visible = false
            keyboard.interactive = true
            area.pressed([at(950, 350)])
            compare(keyboard.interactive, true)
            area.released([at(950, 350)])
        }

        // Before the finger is on the next key, which would click.
        function test_backspaceEdge() {
            press(870, 350)
            move(856, 350)
            compare(handler.begun, [])
            move(855, 350)
            compare(handler.begun, [false])
            lift(855, 350)
        }

        function test_backspaceUpAndDown() {
            press(950, 350)
            move(890, 420)
            move(700, 350)
            compare(handler.begun, [], "more down than left: given up")
            lift(700, 350)
            press(950, 350)
            move(890, 390)
            compare(handler.begun, [false], "more left than down")
            lift(890, 390)
        }

        function test_backspaceHeld() {
            press(950, 350)
            verify(!deleteDrag.hinting)
            tryCompare(deleteDrag, "hinting", true, 1000)
            move(880, 350)
            verify(!deleteDrag.hinting)
            compare(handler.begun, [true], "Backspace has repeated")
            lift(880, 350)

            handler.allows = false
            keyboard.canceled = []
            press(950, 350)
            tryCompare(deleteDrag, "hinting", true, 1000)
            move(880, 350)
            verify(!deleteDrag.hinting)
            compare(keyboard.canceled, [1], "nothing to delete: no letter from the finger moving on")
            verify(!backspace.pressed)
            lift(880, 350)

            press(950, 350)
            tryCompare(deleteDrag, "hinting", true, 1000)
            lift(950, 350)
            verify(!deleteDrag.hinting)
        }

        function test_backspaceSecondFinger() {
            press(950, 350)
            move(880, 350)
            press(150, 150, 2)
            move(800, 350)
            compare(deleteDrag.marks, [1, 2], "the drag goes on")
            lift(150, 150, 2)
            press(900, 350, 2)   // on Backspace too
            move(720, 350)
            compare(deleteDrag.marks, [1, 2, 3])
            lift(900, 350, 2)
            compare(deleteDrag.ends, 0)
            lift(720, 350)
            compare(deleteDrag.ends, 1)
        }

        function test_backspaceEndedByTheHandler() {
            press(950, 350)
            move(880, 350)
            deleteDrag.dead = true
            move(800, 350)
            verify(!backspace.pressed)
            compare(deleteDrag.ends, 1)
            deleteDrag.dead = false
            move(700, 350)
            compare(deleteDrag.marks, [1])
            lift(700, 350)
        }

        function test_backspaceOff_data() { return [{"tag": "bool", "value": false}, {"tag": "string", "value": "false"}] }
        function test_backspaceOff(row) {
            Dconf.values = {"/apps/parrotfish-keyboard/backspace-drag": row.value}
            press(950, 350)
            compare(keyboard.interactive, true)
            move(880, 350)
            compare(handler.begun, [])
            lift(880, 350)
        }

        function test_backspaceJollaHandler() {
            keyboard.inputHandler = jollaHandler
            jollaHandler.preedit = "abc"
            press(950, 350)
            move(880, 350)
            compare(keyboard.canceled, [], "a word is being typed")
            lift(880, 350)
            jollaHandler.preedit = ""
            press(950, 350)
            move(880, 350)
            compare(keyboard.canceled, [1])
            compare(MInputMethodQuick.commits, [[-5, 5, undefined]], "'two ' goes, the space before it is kept")
            lift(880, 350)
            verify(!backspace.pressed)
        }

        // The slide on the spacebar.

        function test_spaceSteps() {
            press(500, 350)
            move(549, 350)
            compare(handler.slidesBegun, 0, "half a key to go")
            move(550, 350)
            compare(handler.slidesBegun, 1)
            compare(MInputMethodQuick.sentKeys, [Qt.Key_Right], "the first character")
            wait(400)   // slow: a character per half key
            move(600, 350)
            compare(MInputMethodQuick.sentKeys.length, 2)
            wait(400)
            move(550, 350)
            compare(MInputMethodQuick.sentKeys, [Qt.Key_Right, Qt.Key_Right, Qt.Key_Left])
            compare(MInputMethodQuick.cursorPosition, 9)
            compare(FeedbackLog.played.length, 3)
            lift(550, 350)
        }

        function test_spaceUpAndDown() {
            press(500, 350)
            move(560, 420)
            move(700, 350)
            compare(handler.slidesBegun, 0, "more down than sideways: given up")
            lift(700, 350)
            press(500, 350)
            move(440, 390)
            compare(MInputMethodQuick.sentKeys, [Qt.Key_Left])
            lift(440, 390)
        }

        function test_spaceSecondFinger() {
            press(500, 350)
            press(150, 150, 2)
            move(600, 350)
            compare(handler.slidesBegun, 0, "none starts under it")
            lift(150, 150, 2)
            lift(600, 350)

            press(500, 350)
            move(560, 350)
            press(150, 150, 2)
            compare(handler.slidesEnded, 1, "none goes on")
            verify(!space.pressed)
            move(700, 350)
            compare(MInputMethodQuick.sentKeys, [Qt.Key_Right])
            lift(150, 150, 2)
            lift(700, 350)
            compare(handler.slidesEnded, 1)
        }

        function test_spaceMenus() {
            keyboard.languageSelectionPopupVisible = true
            press(500, 350)
            compare(keyboard.interactive, true, "not taken under a menu")
            lift(500, 350)
            keyboard.languageSelectionPopupVisible = false
            layoutItem.spaceMenuOpen = true
            press(500, 350)
            compare(keyboard.interactive, true)
            lift(500, 350)
            layoutItem.spaceMenuOpen = false

            press(500, 350)
            layoutItem.spaceMenuOpen = true   // the layout's own menu
            move(560, 350)
            layoutItem.spaceMenuOpen = false
            move(620, 350)
            compare(handler.slidesBegun, 0)
            lift(620, 350)
        }

        function test_spaceFocusMoves() {
            press(500, 350)
            move(560, 350)
            MInputMethodQuick.focusTargetChanged(true)
            compare(handler.slidesEnded, 1)
            move(700, 350)
            compare(MInputMethodQuick.sentKeys, [Qt.Key_Right])
            lift(700, 350)
        }

        function test_spaceNotHere() {
            MInputMethodQuick.anchorPosition = -1   // an Android app
            MInputMethodQuick.cursorPosition = MInputMethodQuick.surroundingText.length
            press(500, 350)
            compare(keyboard.interactive, true)
            move(560, 350)
            compare(handler.slidesBegun, 0)
            lift(560, 350)
            MInputMethodQuick.cursorPosition = 8
            Dconf.values = ({})
            press(500, 350)
            compare(keyboard.interactive, true, "off by default")
            move(560, 350)
            compare(handler.slidesBegun, 0)
            lift(560, 350)
        }

        function test_spacePastTheEnd() {
            Dconf.values = {"/apps/parrotfish-keyboard/space-cursor": true,
                            "/apps/parrotfish-keyboard/space-cursor-repeat": true}
            press(500, 350)
            move(560, 350)
            wait(400)
            move(710, 350)
            tryVerify(function() { return MInputMethodQuick.sentKeys.length >= 4 }, 3000, "goes on by itself")
            lift(710, 350)
            var sent = MInputMethodQuick.sentKeys.length
            wait(500)
            compare(MInputMethodQuick.sentKeys.length, sent)
        }

        // Swipe typing.

        function test_swipeWord() {
            press(250, 150)
            compare(buttonPressEffect.effect, ThemeEffect.Undefined, "no second buzz from Jolla's keyboard")
            move(339, 150)
            compare(keyboard.canceled, [], "0.9 keys to go")
            move(341, 150)
            compare(keyboard.canceled, [1])
            move(450, 180)
            lift(550, 180)
            compare(handler.words, [[[250, 50, 339, 50, 341, 50, 450, 80, 550, 80], ""]], "in the layout's coordinates")
            compare(buttonPressEffect.effect, ThemeEffect.PressWeak)
        }

        // A long way, but still on its first key.
        function test_swipeLeavesItsKey() {
            press(205, 105)
            move(290, 190)
            compare(keyboard.canceled, [])
            move(301, 190)
            compare(keyboard.canceled, [1])
            lift(301, 190)
        }

        function test_swipeLoop() {
            press(350, 150)
            for (var i = 0; i <= 14; ++i)
                move(450 + 35 * Math.cos(i * Math.PI / 6), 150 + 35 * Math.sin(i * Math.PI / 6))
            move(550, 150)
            lift(560, 150)
            compare(handler.words.length, 1)
            compare(handler.words[0][1], "t")
        }

        function test_swipeTwoTaps() {
            press(250, 150)
            move(415, 150)
            compare(buttonPressEffect.effect, ThemeEffect.PressWeak)
            move(450, 150)
            compare(keyboard.canceled, [])
            lift(450, 150)
            compare(handler.words, [])
        }

        function test_swipeAfterARest() {
            press(250, 150)
            wait(400)
            move(350, 150)
            move(450, 150)
            compare(keyboard.canceled, [], "the long press has the touch")
            lift(450, 150)
            compare(handler.words, [])
        }

        function test_swipeSecondFinger() {
            press(250, 150)
            move(350, 150)
            press(850, 150, 2)
            compare(handler.words, [[[250, 50, 350, 50], ""]], "the word is done")
            compare(buttonPressEffect.played,
                    [ThemeEffect.PressWeak, ThemeEffect.Undefined, ThemeEffect.PressWeak], "its buzz, late")
            move(450, 150)
            lift(850, 150, 2)
            lift(450, 150)
            compare(handler.words.length, 1)

            press(250, 150)
            press(850, 150, 2)
            move(350, 150)
            compare(keyboard.canceled, [1], "no swipe under it")
            lift(850, 150, 2)
            lift(350, 150)
            compare(handler.words.length, 1)
        }

        function test_swipeNotFromHere() {
            press(950, 250)   // a digit
            compare(keyboard.interactive, true)
            move(800, 250)
            lift(800, 250)
            layoutItem.attributes.inSymView = true
            press(250, 150)
            compare(keyboard.interactive, true)
            lift(250, 150)
            layoutItem.attributes.inSymView = false
            keyboard.languageSelectionPopupVisible = true
            press(250, 150)
            compare(keyboard.interactive, true)
            lift(250, 150)
            keyboard.languageSelectionPopupVisible = false
            keyboard.press([at(250, 150, 1), at(850, 150, 2)])
            compare(buttonPressEffect.effect, ThemeEffect.PressWeak, "two fingers at once")
            lift(250, 150, 1)
            lift(850, 150, 2)
            compare(keyboard.canceled, [])
        }

        // The setting goes off, or the layout away, under the finger.
        function test_swipeGone() {
            press(250, 150)
            swipeLoader.active = false
            tryCompare(buttonPressEffect, "effect", ThemeEffect.PressWeak)
            lift(250, 150)
            swipeLoader.active = true
        }
    }
}
