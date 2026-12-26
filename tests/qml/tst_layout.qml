// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The layout's pure parts (ctest: qml-layout): the arrangements with each
// setting, the long-press menus, which handler serves a field, the slide on
// the spacebar's numbers and how far it goes. run-layout.sh
// puts layouts/parrotfish next to this file.
import QtQuick 2.0
import QtTest 1.0
import "parrotfish"
import "parrotfish/arrangements.js" as Arr
import "parrotfish/handlerchoice.js" as HandlerChoice
import "parrotfish/spacecursor.js" as Slide
import "parrotfish/swipeloop.js" as SwipeLoop

TestCase {
    name: "Layout"

    // An arrangement in short: "split:keys | ..." per row, each key its
    // caption ("_" for none), "*" for the sticky key, "#n" for slot n;
    // "N[...]" first for a number row.
    function show(a) {
        var rows = []
        for (var r = 0; r < a.rows.length; ++r) {
            var keys = []
            for (var i = 0; i < a.rows[r].keys.length; ++i)
                keys.push(key(a.rows[r].keys[i]))
            rows.push(a.rows[r].split + ":" + keys.join(" "))
        }
        var numbers = ""
        if (a.numbers) {
            var n = []
            for (i = 0; i < a.numbers.length; ++i)
                n.push(key(a.numbers[i]))
            numbers = "N[" + n.join("") + "] "
        }
        return numbers + rows.join(" | ")
    }

    function key(k) {
        return (k.c || "_") + (k.sticky ? "*" : "") + (k.slot !== undefined ? "#" + k.slot : "")
    }

    // get() with the defaults of the settings, `changes` over them.
    function arrangement(name, changes) {
        var s = {"numberRow": false, "stickyOn": true, "languageKeys": "",
                 "lastRowLetter": false, "variant": "", "switchTo": "", "left": false}
        for (var p in changes)
            s[p] = changes[p]
        return Arr.get(name, s.numberRow, s.stickyOn, s.languageKeys, s.lastRowLetter, s.variant, s.switchTo,
                       s.left)
    }

    function test_defaults() {
        compare(show(arrangement("qwerty", {})),
                "5:q w e r t y u i o p | 5:a s d f g h j k l '* | 5:z x c v b n m")
        compare(show(arrangement("qwertz", {})),
                "5:q w e r t z u i o p | 5:a s d f g h j k l '* | 5:y x c v b n m", "QWERTY with Y and Z swapped")
        compare(show(arrangement("azerty", {})),
                "5:a z e r t y u i o p | 5:q s d f g h j k l m | 5:w x c v b n '*")
        compare(show(arrangement("unknown", {})), show(arrangement("qwerty", {})), "else QWERTY")
    }

    function test_sticky() {
        compare(show(arrangement("qwerty", {"stickyOn": false})),
                "5:q w e r t y u i o p | 5:a s d f g h j k l | 5:z x c v b n m")
        // Off: Jolla's rows; AZERTY's has ç after N, with the sticky key's signs.
        compare(show(arrangement("azerty", {"stickyOn": false})),
                "5:a z e r t y u i o p | 5:q s d f g h j k l m | 5:w x c v b n ç")
        compare(places(arrangement("azerty", {"stickyOn": false})), places(arrangement("azerty", {})))
        compare(show(arrangement("azerty", {"stickyOn": false, "languageKeys": "full"})).split(" | ")[2],
                "5:w x c v b n _#2 ç", "the full set, no letter for the place: ç")
        compare(show(arrangement("azerty", {"stickyOn": false, "languageKeys": "full", "lastRowLetter": true}))
                .split(" | ")[2], "5:w x c v b n _#2 '#4", "a letter for it: the language key")
        compare(Arr.signsAfter("@"), "@'\"-_#/")
        compare(Arr.stickyMenu(""), Arr.stickySigns)
        compare(Arr.stickyMenu("ñ"), "ñ" + Arr.stickySigns, "the language letter first")
        compare(Arr.stickyMenu("'"), Arr.stickySigns, "' once")
    }

    // The sticky key's place: with the language keys and the sticky key on,
    // the sticky key offers the language letter of that place.
    function stickyKey(a) {
        for (var r = 0; r < a.rows.length; ++r)
            for (var i = 0; i < a.rows[r].keys.length; ++i)
                if (a.rows[r].keys[i].sticky)
                    return a.rows[r].keys[i]
        return null
    }
    // The ends follow the bottom row's length, not its kind of keys: AZERTY's
    // seventh key is the sticky key, a language key or Jolla's ç.
    function test_narrowEnds() {
        var names = ["qwerty", "qwertz", "azerty"], modes = ["", "full", "single"]
        for (var n = 0; n < names.length; ++n)
            for (var k = 0; k < modes.length; ++k)
                for (var m = 0; m < 4; ++m) {
                    var a = arrangement(names[n], {"languageKeys": modes[k], "stickyOn": (m & 1) !== 0,
                                                   "lastRowLetter": (m & 2) !== 0})
                    compare(Arr.narrowEnds(a), a.rows[2].keys.length === 8, names[n] + " " + modes[k] + " " + m)
                }
        verify(!Arr.narrowEnds(arrangement("azerty", {})))
        verify(!Arr.narrowEnds(arrangement("azerty", {"stickyOn": false})))
        verify(Arr.narrowEnds(arrangement("azerty", {"languageKeys": "full"})))
        verify(Arr.narrowEnds(arrangement("jcuken", {})), "the Cyrillic layout's own")
    }

    function test_stickyLetter() {
        compare(stickyKey(arrangement("qwerty", {})).letterSlot, undefined, "no language keys: signs only")
        compare(stickyKey(arrangement("qwerty", {"languageKeys": "full"})).letterSlot, 4, "the full set's 5th")
        compare(stickyKey(arrangement("azerty", {"languageKeys": "single"})).letterSlot, 0, "the Single key's")
        compare(stickyKey(arrangement("qwerty", {"languageKeys": "single", "stickyOn": false})), null)
    }

    function test_languageKeys() {
        compare(show(arrangement("qwerty", {"languageKeys": "full"})),
                "5:q w e r t y u i o p _#0 | 5:a s d f g h j k l _#1 _#2 | 5:z x c v b n m '*",
                "the sticky key to the last row")
        compare(show(arrangement("qwertz", {"languageKeys": "full"})),
                "5:q w e r t z u i o p ü#0 | 5:a s d f g h j k l ö#1 ä#2 | 5:y x c v b n m '*")
        compare(show(arrangement("qwertz", {"languageKeys": "full", "stickyOn": false, "lastRowLetter": true})),
                "5:q w e r t z u i o p ü#0 | 5:a s d f g h j k l ö#1 ä#2 | 5:y x c v b n m '#4",
                "a language key in the sticky key's place")
    }

    // With the sticky key off: one language key in the sticky key's place,
    // with its signs; on: the sticky key, as without language keys.
    function test_singleKey() {
        var single = {"languageKeys": "single", "stickyOn": false}
        compare(show(arrangement("qwerty", single)),
                "5:q w e r t y u i o p | 5:a s d f g h j k l '#0 | 5:z x c v b n m")
        compare(show(arrangement("qwertz", single)),
                "5:q w e r t z u i o p | 5:a s d f g h j k l '#0 | 5:y x c v b n m")
        compare(show(arrangement("azerty", single)),
                "5:a z e r t y u i o p | 5:q s d f g h j k l m | 5:w x c v b n '#0", "after N")
        var names = ["qwerty", "qwertz", "azerty"]
        for (var n = 0; n < names.length; ++n) {
            compare(places(arrangement(names[n], single)), places(arrangement(names[n], {})),
                    names[n] + ": the sticky key's signs")
            compare(show(arrangement(names[n], {"languageKeys": "single"})), show(arrangement(names[n], {})),
                    names[n] + ": with the sticky key, the sticky key's rows")
            compare(places(arrangement(names[n], {"languageKeys": "single"})), places(arrangement(names[n], {})))
        }
    }

    // The Left side: the sticky key and the language keys at the start of
    // their rows, the sticky key outermost; the halves keep their letters.
    function test_keysLeft() {
        var left = {"left": true}
        compare(show(arrangement("qwerty", left)),
                "5:q w e r t y u i o p | 6:'* a s d f g h j k l | 5:z x c v b n m")
        compare(show(arrangement("azerty", left)),
                "5:a z e r t y u i o p | 5:q s d f g h j k l m | 6:'* w x c v b n", "before W")
        compare(show(arrangement("qwertz", {"left": true, "languageKeys": "full"})),
                "6:ü#0 q w e r t z u i o p | 7:ö#1 ä#2 a s d f g h j k l | 6:'* y x c v b n m")
        compare(show(arrangement("qwertz", {"left": true, "languageKeys": "full", "stickyOn": false,
                                            "lastRowLetter": true})),
                "6:ü#0 q w e r t z u i o p | 7:ö#1 ä#2 a s d f g h j k l | 6:'#4 y x c v b n m")
        compare(show(arrangement("qwerty", {"left": true, "languageKeys": "single", "stickyOn": false})),
                "5:q w e r t y u i o p | 6:'#0 a s d f g h j k l | 5:z x c v b n m")
        compare(show(arrangement("qwerty", {"left": true, "languageKeys": "single"})),
                show(arrangement("qwerty", left)), "the sticky key, offering the letter")
        var numbers = arrangement("qwerty", {"left": true, "numberRow": true, "languageKeys": "full"})
        compare(show(numbers).split(" ")[0], "N[%#31234567890]", "the number row's language key too")
        compare(numbers.numbersSplit, 6)
        compare(show(arrangement("jcuken", left)), show(arrangement("jcuken", {})), "other scripts: Jolla's keys")
        var none = {"stickyOn": false}
        compare(show(arrangement("azerty", {"left": true, "stickyOn": false})), show(arrangement("azerty", none)),
                "AZERTY's ç stays after N")
    }

    function test_numberRow() {
        var a = arrangement("qwerty", {"numberRow": true})
        compare(show(a), "N[1234567890] 5:q w e r t y u i o p | 5:a s d f g h j k l '* | 5:z x c v b n m")
        compare(a.rows[0].keys[0].y, arrangement("qwerty", {}).rows[0].keys[0].y2,
                "the second page's first row moves to the first")
        compare(a.rows[0].keys[0].y2, Arr.freeRow.split(" ")[0])
        compare(show(arrangement("qwerty", {"numberRow": true, "languageKeys": "full"})),
                "N[1234567890%#3] 5:q w e r t y u i o p _#0 | 5:a s d f g h j k l _#1 _#2 | 5:z x c v b n m '*",
                "a key above the top row's language key")
    }

    // The symbol pages' signs: "y" (first page) or "y2" per row, joined.
    function signs(a, field) {
        var rows = []
        for (var r = 0; r < a.rows.length; ++r) {
            var s = ""
            for (var i = 0; i < a.rows[r].keys.length; ++i)
                s += a.rows[r].keys[i][field] || "_"
            rows.push(s)
        }
        return rows.join(" ")
    }

    // Each place's signs on both pages and their shrinking, number row first.
    function places(a) {
        var rows = [a.numbers || []], out = []
        for (var r = 0; r < a.rows.length; ++r)
            rows.push(a.rows[r].keys)
        for (r = 0; r < rows.length; ++r) {
            var s = ""
            for (var i = 0; i < rows[r].length; ++i)
                s += (rows[r][i].y || "_") + (rows[r][i].y2 || "_") + (rows[r][i].fit ? "*" : "")
            out.push(s)
        }
        return out.join(" ")
    }

    function test_symbolPages_data() {
        var data = []
        var names = ["qwerty", "qwertz", "azerty"], modes = ["", "full", "single"]
        for (var n = 0; n < names.length; ++n)
            for (var k = 0; k < modes.length; ++k)
                for (var m = 0; m < 16; ++m)
                    data.push({"tag": names[n] + " " + modes[k] + " " + m, "name": names[n],
                               "changes": {"languageKeys": modes[k], "stickyOn": (m & 1) !== 0,
                                           "numberRow": (m & 2) !== 0, "lastRowLetter": (m & 4) !== 0,
                                           "left": (m & 8) !== 0}})
        return data
    }

    function test_symbolPages(data) {
        var a = arrangement(data.name, data.changes)
        var shown = {}, all = []
        var numbers = a.numbers || []
        for (var i = 0; i < numbers.length; ++i)
            all.push(numbers[i].y)
        var fields = ["y", "y2"]
        for (var f = 0; f < 2; ++f)
            for (var r = 0; r < a.rows.length; ++r)
                for (i = 0; i < a.rows[r].keys.length; ++i)
                    all.push(a.rows[r].keys[i][fields[f]])
        for (i = 0; i < all.length; ++i) {
            verify(!!all[i], "every key a sign")
            verify(!shown[all[i]], all[i] + " shown once")
            shown[all[i]] = true
        }
        var page = signs(a, "y").split(" ")
        compare(page[1].slice(-2), "!?", "! ? end the second row")
        if (a.rows[2].keys.length === 8 && data.changes.languageKeys === "full")
            verify(page[1].indexOf("*\u00f7") === 0 && page[2].slice(-4) === "'\";:", "quotes together")
        var right = {}
        for (var p in data.changes)
            right[p] = data.changes[p]
        right.left = false
        compare(places(a), places(arrangement(data.name, right)), "the same pages on either side")
        if (data.changes.numberRow)
            return
        var pad = a.numpad.rows.join("") + a.numpad.bottom
        var first = page.join("")
        for (i = 0; i < first.length; ++i)
            verify(pad.indexOf(first.charAt(i)) >= 0, first.charAt(i) + " on the numpad")
        compare(a.numpad.rows[0].slice(-1) + a.numpad.rows[1].slice(-1), "!?", "right of the digits")
        if (data.changes.languageKeys !== "full")
            compare(a.numpad, Arr.numpad, "without language keys: as before")
    }

    function test_symbolPagesWithLanguageKeys() {
        var qwertz = arrangement("qwertz", {"languageKeys": "full"})
        compare(signs(qwertz, "y"), "1234567890% *\u00f7#+-=()~!? @&/\\'\";:", "\" after ', \u00f7 after *")
        compare(qwertz.numpad, {"rows": ["%()~;:123!", "\u00f7*#+-=456?", "@&/\\\"789"], "bottom": "'0", "units": 11})
        var qwerty = arrangement("qwerty", {"languageKeys": "full"})
        compare(signs(qwerty, "y"), signs(qwertz, "y"))
        compare(signs(qwerty, "y2"), "€£$¥₹…<>[]‰ \u0060^|_§{}°·¡¿ «»–“”„×¤", "Y, C and the sticky key give way")
        compare(signs(arrangement("azerty", {"languageKeys": "full", "stickyOn": false}), "y"), signs(qwertz, "y"),
                "a language key's sign gives way in the last row")
        var noRoom = arrangement("qwerty", {"languageKeys": "full", "stickyOn": false})
        compare(signs(noRoom, "y"), "1234567890% *#+-=()~\"!? @&/\\';:", "no room in the last row: as before")
        compare(noRoom.numpad.rows, ["%()~;:123!", "\"*#+-=456?", "@&/\\\u00a4789"], "a spare sign fills row 3")
    }

    function test_otherScripts() {
        var uk = arrangement("jcuken", {"variant": "uk", "switchTo": "ru"})
        compare(show(uk), "6:й ц у к е н г ш щ з х ї | 6:ф і в а п р о л д ж є РУС | 6:я ч с м и т ь б ю")
        compare(uk.bottomSign, "'", "the bottom row's extra key")
        compare(uk.rows[1].keys[11].switchTo, "ru")
        compare(uk.script, "Cyrl")
        compare(uk.name, "ЙЦУКЕН")
        var bg = arrangement("jcuken", {"variant": "bg", "switchTo": "ru"})
        compare(show(bg), "5:я в е р т ъ у и о п ч | 5:а с д ф г х й к л ш щ РУС | 5:з ь ц ж б н м ю",
                "Bulgarian: ЯВЕРТЪ, the switch key a 12th in row 2")
        compare(bg.name, "ЯВЕРТЪ", "its own name: own learned slips, the spacebar's label")
        compare(bg.bottomSign, "-")
        compare(show(arrangement("jcuken", {"variant": "bg"})), "5:я в е р т ъ у и о п ч | 5:а с д ф г х й к л ш щ | 5:з ь ц ж б н м ю",
                "Bulgarian alone: no switch key")
        var sr = arrangement("jcuken", {"variant": "sr", "switchTo": "ru"})
        compare(show(sr), "5:љ њ е р т з у и о п ш | 5:а с д ф г х ј к л ч ћ РУС | 5:џ ц в б н м ђ ж", "Serbian")
        compare(sr.name, "ЉЊЕРТЗ")
        compare(sr.bottomSign, "-")
        var greek = arrangement("greek", {"numberRow": true})
        compare(greek.bottomSign, undefined, "Greek: no extra bottom key")
        compare(greek.numbers.length, 10)
        compare(greek.script, "Grek", "carried with the number row")
        var pinyin = arrangement("pinyin", {})
        compare(show(pinyin), "5:q w e r t y u i o p | 5:a s d f g h j k l | 5:z x c v b n m", "no sticky key")
        compare(pinyin.rows[2].keys[0].y2, "《", "Chinese signs")
        compare(Arr.scriptOf("pinyin"), "Hans")
        compare(Arr.scriptOf("unknown"), "Latn")
        compare(Arr.switchable("jcuken", ["en", "uk", "ru"]), ["uk", "ru"])
        compare(Arr.switchable("jcuken", ["bg", "ru", "uk"]), ["bg", "ru", "uk"])
        compare(Arr.variantOf("jcuken", "uk"), "uk")
        compare(Arr.variantOf("jcuken", "bg"), "bg")
        compare(Arr.variantOf("jcuken", "ru"), "", "Russian: the arrangement's own rows")
        compare(Arr.variantOf("qwerty", "uk"), "")
        // The rows shown: the switch key's, or the settings' fixed choice.
        compare(Arr.keySets("jcuken"), ["ru", "uk", "bg", "sr"])
        compare(Arr.keySets("greek"), [])
        compare(Arr.keysShown("jcuken", ["ru", "uk"], "", "", ""), {"language": "ru", "switchTo": "uk"})
        compare(Arr.keysShown("jcuken", ["ru", "uk"], "", "uk", ""), {"language": "uk", "switchTo": "ru"}, "the key's tap")
        compare(Arr.keysShown("jcuken", ["ru", "uk"], "", "bg", "uk"), {"language": "uk", "switchTo": "ru"}, "a tap on a language now off")
        compare(Arr.keysShown("jcuken", ["bg"], "", "ru", ""), {"language": "bg", "switchTo": ""}, "one language: its rows, no key")
        compare(Arr.keysShown("jcuken", [], "", "", ""), {"language": "ru", "switchTo": "uk"}, "none on: all rows")
        compare(Arr.keysShown("jcuken", [], "", "sr", ""), {"language": "sr", "switchTo": "ru"})
        compare(Arr.keysShown("jcuken", ["ru", "uk"], "bg", "uk", ""), {"language": "bg", "switchTo": ""}, "fixed: no key")
        compare(Arr.keysShown("jcuken", [], "uk", "", ""), {"language": "uk", "switchTo": ""})
        compare(Arr.keysShown("jcuken", ["ru"], "xx", "", ""), {"language": "ru", "switchTo": ""}, "an unknown choice")
        compare(Arr.keysShown("greek", ["el"], "", "", ""), {"language": "el", "switchTo": ""})
        compare(Arr.keysShown("greek", [], "", "", ""), {"language": "", "switchTo": ""})
    }

    // Every letter of the Latin languages' menus and keys (data/rules, put
    // together by run-layout.sh) is on a key's long press, in all arrangements
    // (but ß on AZERTY).
    function test_languageLetters() {
        var file = new XMLHttpRequest()
        file.open("GET", Qt.resolvedUrl("languages.txt"), false)
        file.send()
        var letters = {}, languages = file.responseText.split("name ").slice(1)
        verify(languages.length > 20)
        for (var i = 0; i < languages.length; ++i) {
            if (/^script /m.test(languages[i]))
                continue
            var found = languages[i].match(/^(menu-letters|extra-keys|single-key) .*/mg) || []
            for (var j = 0; j < found.length; ++j)
                found[j].split(" ").slice(1).join("").replace("-", "").split("").forEach(function(c) { letters[c] = true })
        }
        verify(letters["ư"] && letters["ß"])
        ;["qwerty", "qwertz", "azerty"].forEach(function(name) {
            var menus = "", shifted = ""
            Arr.arrangements[name].rows.forEach(function(row) {
                row.keys.forEach(function(k) { menus += k.c + (k.a || ""); shifted += k.s + (k.A || "") })
            })
            for (var c in letters) {
                verify(menus.indexOf(c) >= 0 || (name === "azerty" && c === "ß"), name + ": " + c)
                verify(c === "ß" || shifted.indexOf(c.toUpperCase()) >= 0, name + ": " + c.toUpperCase())
            }
        })
    }

    // Nine cells are the widest long-press menu a portrait screen holds; A's
    // ten run a little over its edge.
    function test_menuWidth_data() {
        return [{"tag": "none installed", "letters": null}, {"tag": "en", "letters": ""},
                {"tag": "vi", "letters": "êôưđơâă"}, {"tag": "fi vi", "letters": "äöêôưđơâă"},
                {"tag": "ro", "letters": "ășîțâ"}, {"tag": "sr_Latn", "letters": "šćčžđ"}]
    }
    function test_menuWidth(data) {
        ;["qwerty", "qwertz", "azerty"].forEach(function(name) {
            Arr.arrangements[name].rows.forEach(function(row) {
                row.keys.forEach(function(k) {
                    var m = Arr.accentMenus(k.a || "", k.A || "", data.letters, k.c)
                    var most = k.c === "a" ? 10 : 9
                    verify(m.a.length <= most, name + " " + k.c + ": " + m.a)
                    verify(m.more.length + 1 <= most, name + " " + k.c + ": " + m.more)   // and the arrow back
                    var shown = (m.a + m.more).indexOf("ơ") >= 0
                    compare(shown, k.c === "o" && data.letters !== null && data.letters.indexOf("ơ") >= 0)
                })
            })
        })
    }

    function test_accentMenus() {
        var e = arrangement("qwerty", {}).rows[0].keys[2]
        compare(Arr.accentMenus(e.a, e.A, "èé", "e"),
                {"a": "èeé€" + Arr.more, "A": "ÈEÉ€" + Arr.more, "more": "êëęě", "moreShifted": "ÊËĘĚ"},
                "the typing languages' letters first, the others behind ›")
        compare(Arr.accentMenus(e.a, e.A, null, "e"), {"a": e.a, "A": e.A, "more": "", "moreShifted": ""},
                "no language: all")
        compare(Arr.startAccent(e.a, "e", "è"), 0, "starts on the language's letter")
        compare(Arr.startAccent(e.a, "e", "e"), -1, "not if that's the key's own")
        compare(Arr.startAccent(e.a, "e", null), -1, "no language, several letters: none")
        compare(Arr.startAccent("ñ", "n", null), 0, "no language, one letter")
        var qwerty = arrangement("qwerty", {})
        compare(Arr.menusOf(qwerty, "è", null), {"a": "èéêëęě", "A": "ÈÉÊËĘĚ", "more": "", "moreShifted": ""},
                "a language key: E's accented forms, no plain e or €")
        compare(Arr.menusOf(qwerty, "è", "àèéìòù"),
                {"a": "èé" + Arr.more, "A": "ÈÉ" + Arr.more, "more": "êëęě", "moreShifted": "ÊËĘĚ"},
                "the typing languages' forms, the others behind ›")
        compare(Arr.menusOf(qwerty, "ö", "äöüß").a, "ö" + Arr.more, "none of theirs besides its own: all behind ›")
        compare(Arr.menusOf(qwerty, "", null).a, "")
        compare(Arr.menusOf(qwerty, "ß", null).a, "", "a letter of its own: no menu")
        compare(Arr.menusOf(qwerty, "ł", null).a, "", "no other form: no menu")
        compare(Arr.menusOf(qwerty, "š", null).a, "șśš", "without ß")
        var menu = Arr.menusOf(qwerty, "è", null).a
        compare(Arr.groupStartAccent(menu, "è", "àèéìòù"), 1, "a language key: the language's next letter")
        compare(Arr.groupStartAccent(menu, "é", "àèéìòù"), 0)
        compare(Arr.groupStartAccent(Arr.menusOf(qwerty, "ü", "äöüß").a, "ü", "äöüß"), -1,
                "no other letter in the menu: the key's own")
        compare(Arr.groupStartAccent("őøöôòóõ", "ö", "äöüß"), 0, "none of the language's: the menu's first other")
        compare(Arr.groupStartAccent(menu, "è", null), 1, "no language: never the key's own")
        compare(Arr.groupStartAccent(Arr.menusOf(qwerty, "è", "àèéìòù").a, "è", "àèéìòù"), 1)
    }

    function test_digitMenus() {
        compare(Arr.digitMenu("5"), {"a": "5⁵⅕" + Arr.more, "more": "⅖⅗⅘"})
        compare(Arr.digitMenu("7"), {"a": "7⁷⅐", "more": ""})
        compare(Arr.digitMenu("x"), {"a": "", "more": ""})
        compare(Arr.numpadMenu("jcuken", "#"), {"a": "#№", "more": ""}, "the arrangement's own")
        compare(Arr.numpadMenu("jcuken", "#", "uk"), {"a": "#№", "more": ""}, "a language without its own")
        compare(Arr.numpadMenu("jcuken", "=", "bg"), {"a": "=≈", "more": ""}, "the language's rows' own")
        compare(Arr.numpadMenu("jcuken", "#", "bg"), Arr.digitMenu("#"), "no № on ЯВЕРТЪ's page")
        compare(Arr.numpadMenu("jcuken", "#", "sr"), Arr.digitMenu("#"), "nor on ЉЊЕРТЗ's")
        compare(Arr.numpadMenu("qwerty", "5"), Arr.digitMenu("5"))
        compare(Arr.evenSplit(11, 5), 5)
        compare(Arr.evenSplit(11, 6), 6)
        compare(Arr.evenSplit(10, 4), 5)
    }

    // The handlers as their names; a field's hints over free text with prediction.
    function field(changes) {
        var f = {"own": "own", "plain": "plain", "paste": "paste", "ownWithoutPrediction": false, "latinOnly": false,
                 "off": false,
                 "freeText": true, "password": false, "prediction": true}
        for (var p in changes)
            f[p] = changes[p]
        return f
    }

    function test_handlerChoice_data() {
        return [
            {"tag": "no handler of its own", "f": {"own": undefined}, "want": "paste"},
            {"tag": "free text", "f": {}, "want": "own"},
            {"tag": "password", "f": {"password": true}, "want": "plain"},
            {"tag": "e-mail or URL", "f": {"freeText": false}, "want": "plain"},
            {"tag": "prediction off", "f": {"prediction": false}, "want": "plain"},
            {"tag": "prediction off, no plain", "f": {"prediction": false, "plain": null}, "want": "paste"},
            {"tag": "password, no plain", "f": {"password": true, "plain": null}, "want": "paste"},
            {"tag": "Chinese: prediction off", "f": {"ownWithoutPrediction": true, "prediction": false}, "want": "own"},
            {"tag": "Chinese: password", "f": {"ownWithoutPrediction": true, "password": true}, "want": "plain"},
            {"tag": "Chinese: URL", "f": {"ownWithoutPrediction": true, "freeText": false}, "want": "plain"},
            {"tag": "Chinese: Latin only", "f": {"ownWithoutPrediction": true, "latinOnly": true}, "want": "plain"},
            {"tag": "Chinese off", "f": {"ownWithoutPrediction": true, "off": true}, "want": "plain"},
            {"tag": "Latin: the hints don't matter", "f": {"latinOnly": true}, "want": "own"}
        ]
    }

    function test_handlerChoice(data) {
        compare(HandlerChoice.choose(field(data.f)), data.want)
    }

    // latinOnly(hints): Qt::InputMethodHints.
    function test_latinOnly_data() {
        return [
            {"tag": "no hints", "hints": -1, "want": false},
            {"tag": "sensitive data", "hints": 0x2, "want": true},
            {"tag": "e-mail", "hints": 0x200000, "want": true},
            {"tag": "URL", "hints": 0x400000, "want": true},
            {"tag": "Latin only", "hints": 0x800000, "want": true},
            {"tag": "user name", "hints": 0x44, "want": true},
            {"tag": "prediction off only", "hints": 0x40, "want": false},
            {"tag": "no automatic capitals only", "hints": 0x4, "want": false}
        ]
    }

    function test_latinOnly(data) {
        compare(HandlerChoice.latinOnly(data.hints), data.want)
    }

    // Swipe paths for SwipeLoop.find(): keys 36 wide; `line` adds points
    // from the path's end to x, y; `circle` a full turn of radius r.
    function line(path, x, y) {
        var x0 = path.length ? path[path.length - 2] : x, y0 = path.length ? path[path.length - 1] : y
        var steps = Math.max(1, Math.round(Math.sqrt(Math.pow(x - x0, 2) + Math.pow(y - y0, 2)) / 5))
        for (var i = path.length ? 1 : 0; i <= steps; ++i)
            path.push(x0 + (x - x0) * i / steps, y0 + (y - y0) * i / steps)
        return path
    }
    function circle(path, r, turns) {
        var x0 = path[path.length - 2], y0 = path[path.length - 1]
        var n = Math.round(24 * turns)
        for (var i = 1; i <= n; ++i) {
            var a = Math.PI / 2 + 2 * Math.PI * i / 24
            path.push(x0 + r * Math.cos(a), y0 - r + r * Math.sin(a))
        }
        return path
    }
    function loopIn(path) {
        // As SwipeTyping.qml: checked at every point.
        for (var n = 2; n <= path.length / 2; ++n) {
            var loop = SwipeLoop.find(path.slice(0, 2 * n), 0, 36)
            if (loop)
                return loop
        }
        return null
    }

    function test_swipeLoop() {
        verify(loopIn(line(line([], 0, 50), 300, 50)) === null, "a straight swipe")
        var p = circle(line(line([], 0, 50), 100, 50), 11, 1)
        var start = line(line([], 0, 50), 100, 50).length / 2 - 1
        var loop = loopIn(p)
        verify(loop !== null, "a loop")
        verify(Math.abs(loop.from - start) <= 2, "from the loop's start " + start + ", not " + loop.from)
        verify(loopIn(circle(line(line([], 0, 50), 100, 50), 11, 0.7)) === null, "most of a turn")
        verify(loopIn(circle(line(line([], 0, 50), 100, 50), 40, 1)) === null, "a turn larger than a key")
        verify(loopIn(line(line(line([], 0, 50), 100, 50), 0, 50)) === null, "there and back (pop)")
        verify(loopIn(line(line(line(line([], 0, 50), 50, 100), 100, 50), 150, 100)) === null, "corners (zigzag)")
        verify(loopIn(line(line(line(line([], 0, 50), 100, 50), 100, 100), 0, 100)) === null, "a U")
        p = circle(line(line([], 0, 50), 100, 50), 11, 1)
        line(p, 200, 0)
        verify(SwipeLoop.find(p, 0, 36) === null, "found when it ends, not later")
        // A quick loop with few points (25 a second): it crosses its path on the way out.
        p = [0, 50, 60, 50, 100, 50, 110, 38, 98, 28, 88, 40, 104, 56, 140, 70]
        loop = loopIn(p)
        verify(loop !== null, "a coarse loop")
        compare([loop.from, loop.to], [2, 6], "from after the crossed point, found at the crossing")
        // p-o-p-u as the emulator sends it (25 a second): two turns back, no area.
        verify(loopIn([342, 601, 322, 601, 318, 601, 337, 601, 322, 601, 302, 601, 282, 601, 262, 601,
                       242, 601, 248, 611, 265, 622]) === null, "there and back twice (popular)")
        // k-i-n: up and down again with a kink at i.
        verify(loopIn([262, 648, 270, 634, 270, 614, 267, 617, 264, 637, 260, 658, 256, 678]) === null,
               "up and down (working)")
    }

    // Swipe typing in the plain handler's fields. Content types: 0 free
    // text, 1 number, 2 phone, 3 e-mail, 4 URL.
    function test_swipeAllowed_data() {
        return [
            {"tag": "search field", "type": 0, "hints": 0x40, "password": false, "want": true},
            {"tag": "no hints", "type": 0, "hints": -1, "password": false, "want": true},
            {"tag": "address bar", "type": 4, "hints": 0x400000 | 0x40 | 0x4, "password": false, "want": true},
            {"tag": "user name", "type": 0, "hints": 0x44, "password": false, "want": true},
            {"tag": "password", "type": 0, "hints": 0x40, "password": true, "want": false},
            {"tag": "hidden", "type": 0, "hints": 0x1, "password": false, "want": false},
            {"tag": "sensitive data", "type": 0, "hints": 0x2, "password": false, "want": false},
            {"tag": "e-mail hint", "type": 0, "hints": 0x200000, "password": false, "want": false},
            {"tag": "digits only", "type": 0, "hints": 0x10000, "password": false, "want": false},
            {"tag": "e-mail", "type": 3, "hints": -1, "password": false, "want": false},
            {"tag": "number", "type": 1, "hints": -1, "password": false, "want": false},
            {"tag": "phone", "type": 2, "hints": -1, "password": false, "want": false}
        ]
    }

    function test_swipeAllowed(data) {
        compare(HandlerChoice.swipeAllowed(data.type, data.hints, data.password), data.want)
    }

    // Characters as the editor's cursor steps through them, never more.
    function test_slideCharacters_data() {
        return [
            { tag: "letters", text: "abc", count: 3 },
            { tag: "pair", text: "a\uD83D\uDE00b", count: 3 },
            { tag: "mark", text: "e\u0301t", count: 2 },
            { tag: "flag", text: "\uD83C\uDDEE\uD83C\uDDF9", count: 1 },
            { tag: "two flags", text: "\uD83C\uDDEE\uD83C\uDDF9\uD83C\uDDEB\uD83C\uDDF7", count: 2 },
            { tag: "skin tone", text: "\uD83D\uDC4D\uD83C\uDFFD", count: 1 },
            { tag: "joined", text: "\uD83D\uDC69\u200D\uD83D\uDCBB", count: 1 },
            { tag: "crlf", text: "a\r\nb", count: 3 },
            { tag: "empty", text: "", count: 0 }
        ]
    }
    function test_slideCharacters(data) {
        compare(Slide.characters(data.text), data.count)
    }

    function test_slideNumbers() {
        compare(Slide.gain(0), 1, "slow: one per half key")
        compare(Slide.gain(Slide.slowSpeed), 1)
        compare(Slide.gain(5), 2, "half way")
        compare(Slide.gain(Slide.quickSpeed), Slide.maxGain)
        compare(Slide.gain(50), Slide.maxGain, "capped")
        compare(Slide.whole(2.7), 2)
        compare(Slide.whole(-2.7), -2, "towards zero: the rest waits")
        compare(Slide.edgeRate(0), Slide.minRate, "a drifting finger: the slowest")
        compare(Slide.edgeRate(2), 4, "2 keys a second: 4 characters")
        compare(Slide.edgeRate(3), 6 * Slide.gain(3), "the slide's rate, with its gain")
        compare(Slide.edgeRate(20), Slide.maxRate, "capped")
        compare(Slide.edgeInterval(20), 1000 / Slide.maxRate)
        compare(Slide.smoothSpeed(4, 1, 0), 4, "no time: unchanged")
        compare(Slide.smoothSpeed(0, 1, 50), 10, "1 key in 50 ms (20 a second), half taken")
        compare(Slide.smoothSpeed(0, -1, 50), 10, "either way")
    }

    // A multi-line editor as maliit shows it: only the cursor's paragraph,
    // each key's report one `delay` after the last; a key past the text's
    // ends changes nothing (`strays`).
    QtObject {
        id: editor
        property string surroundingText
        property int cursorPosition
        property bool surroundingTextValid: true
        property bool hasSelection: false
        property var paragraphs: [""]
        property int line: 0
        property int at: 0
        property int strays: 0
        property var reports: []
        function open(texts, l, c) {
            reports = []
            paragraphs = texts
            line = l
            at = c
            strays = 0
            show([texts[l], c])
        }
        function show(r) {
            surroundingText = r[0]
            cursorPosition = r[1]
        }
        function key(way) {
            if (way < 0 ? at > 0 : at < paragraphs[line].length) {
                at += way
            } else if (way < 0 ? line > 0 : line < paragraphs.length - 1) {
                line += way
                at = way < 0 ? paragraphs[line].length : 0
            } else {
                ++strays
            }
            reports = reports.concat([[paragraphs[line], at]])
        }
    }
    Timer {
        id: reporter
        interval: 5
        repeat: true
        running: editor.reports.length > 0
        onTriggered: {
            var next = editor.reports[0]
            editor.reports = editor.reports.slice(1)
            editor.show(next)
        }
    }
    CursorRoom {
        id: room
        field: editor
        reportTime: 80
        onArrow: editor.key(way)
    }
    SignalSpy {
        id: readySpy
        target: room
        signalName: "ready"
    }

    // `count` characters `way`, waiting as the slide does; how many moved.
    function slide(way, count) {
        var moved = 0
        for (var i = 0; i < count; ++i) {
            var result = room.move(way)
            for (var waits = 0; result === "wait"; ++waits) {
                verify(waits < 5, "waits forever")
                readySpy.clear()
                readySpy.wait(1000)
                result = room.move(way)
            }
            if (result === "end")
                break
            ++moved
        }
        return moved
    }

    function test_cursorRoom_paragraphs() {
        editor.open(["ab", "", "cdef"], 0, 1)
        room.begin()
        slide(1, 4)   // b, the empty line, cdef's start, c
        compare([editor.line, editor.at], [2, 1], "a burst crosses two ends")
        slide(1, 20)
        compare([editor.line, editor.at, editor.strays], [2, 4, 1], "the text's end: one key past it")
        slide(-1, 2)
        slide(1, 20)
        compare([editor.line, editor.at, editor.strays], [2, 4, 1], "back and forth: the end is known")
        slide(-1, 6)
        slide(1, 20)
        compare([editor.line, editor.at, editor.strays], [2, 4, 1], "also after another paragraph")
        slide(-1, 40)
        compare([editor.line, editor.at, editor.strays], [0, 0, 2], "the text's start")
    }

    // The probe's answer is a report after it, not one of an earlier move or
    // an unchanged one (the commit's).
    function test_cursorRoom_lateReports() {
        editor.open(["abcdefghij"], 0, 0)
        room.begin()
        for (var i = 0; i < 10; ++i)
            compare(room.move(1), "moved")
        compare(room.move(1), "wait", "ten reports to come")
        slide(1, 5)
        compare([editor.at, editor.strays], [10, 1])
        editor.open(["I am", "here"], 0, 4)
        room.begin()
        reporter.interval = 60
        compare(room.move(1), "moved")
        editor.cursorPositionChanged()
        wait(30)
        compare(room.move(1), "wait", "unchanged: no answer yet")
        reporter.interval = 5
        slide(1, 2)
        compare([editor.line, editor.at], [1, 2])
    }

    // Back and forth before any report: the count matches what the field
    // shows, but its reports are still to come.
    function test_cursorRoom_backAndForth() {
        editor.open(["abcd", "ef"], 0, 0)
        room.begin()
        reporter.interval = 40
        room.move(1)
        room.move(-1)
        compare(room.move(-1), "wait")
        slide(-1, 3)
        compare([editor.line, editor.at, editor.strays, room._paragraph], [0, 0, 1, 0])
        reporter.interval = 5
        slide(1, 5)
        compare([editor.line, editor.at, editor.strays], [1, 0, 1])
        tryCompare(room, "_paragraph", 1)
    }

    // The first key only drops the selection, at its end that way.
    function test_cursorRoom_selection() {
        editor.open(["hello"], 0, 5)
        editor.hasSelection = true
        room.begin()
        room.move(-1)
        editor.reports = []
        editor.at = 0   // all of it was selected
        editor.show(["hello", 0])
        editor.hasSelection = false
        slide(-1, 6)
        compare([editor.at, editor.strays], [0, 1])
    }

    // A report after the time given: the paragraph was not the last.
    function test_cursorRoom_slowReport() {
        editor.open(["ab", "cd"], 0, 2)
        room.begin()
        reporter.interval = 150
        compare(room.move(1), "moved")
        readySpy.clear()
        readySpy.wait(1000)
        compare(room.move(1), "end")
        tryCompare(editor, "surroundingText", "cd")
        wait(1)
        reporter.interval = 5
        compare(slide(1, 1), 1)
        compare([editor.line, editor.at], [1, 1])
        slide(-1, 2)
        compare(slide(1, 2), 2, "nor is it later")
        compare([editor.line, editor.at], [1, 1])
    }

    function test_cursorRoom_otherFields() {
        // The app changed the text (here it took two characters away).
        editor.open(["abcd"], 0, 4)
        room.begin()
        editor.open(["ab"], 0, 2)
        compare(slide(-1, 10), 5)
        compare([editor.at, editor.strays], [0, 3], "two too many, and the probe")
        editor.open(["abcdef"], 0, 2)
        room.begin()
        editor.open(["abcdef"], 0, 6)
        slide(-1, 10)
        compare([editor.at, editor.strays], [0, 1], "counted again")
        // No text reported: without limit.
        editor.open([""], 0, 0)
        editor.surroundingTextValid = false
        room.begin()
        compare(slide(1, 7), 7)
        editor.surroundingTextValid = true
        room.stop()
    }

    QtObject {
        id: focused
        property bool hiddenText: false
        property var extensions: ({})
        property bool active: true
        signal focusTargetChanged(bool activeEditor)
        function hints(h) { extensions = {"maliit-inputmethod-hints": h} }
    }
    FieldKind {
        id: fieldKind
        field: focused
        settleTime: 30
    }

    // The focus comes first, then the new field's own state.
    function test_fieldKind() {
        function go(hidden) {
            focused.focusTargetChanged(true)
            wait(5)
            focused.hiddenText = hidden
            focused.hints(hidden ? 0x1 : 0)
        }
        go(false)
        wait(50)
        verify(!fieldKind.password && !fieldKind.latinOnly, "free text")
        go(true)
        verify(fieldKind.password, "a password, at once")
        wait(50)
        focused.hiddenText = false
        focused.hints(0)
        verify(fieldKind.password, "shown: still one")
        focused.hiddenText = true
        go(false)
        verify(!fieldKind.password, "free text after it")
        wait(50)
        verify(!fieldKind.password, "and later")
        focused.hints(0x200000)
        verify(fieldKind.latinOnly && !fieldKind.password, "e-mail")
        focused.hints(0)
        focused.hiddenText = true
        focused.hiddenText = false
        verify(fieldKind.password, "a password set later, then shown")
        go(true)
        focused.hiddenText = false
        focused.hints(0)
        wait(50)
        verify(fieldKind.password, "shown right after the focus")
    }

    QtObject { id: clipHistory; property bool secretField: false }
    Component {
        id: layoutPart
        Item {
            id: part
            readonly property Item kind: FieldKind { field: focused; settleTime: 30 }
            readonly property Item secret: SecretField { field: focused; kind: part.kind; history: clipHistory }
        }
    }

    // Copied from a password: the layouts loaded before and after it is shown.
    function test_secretField() {
        focused.active = true
        focused.focusTargetChanged(true)
        focused.hints(0)
        focused.hiddenText = false
        wait(50)
        clipHistory.secretField = false
        focused.hiddenText = true
        var first = layoutPart.createObject(null)
        compare(clipHistory.secretField, true, "loaded in a password")
        focused.hiddenText = false
        compare(clipHistory.secretField, true, "shown")
        var later = layoutPart.createObject(null)
        focused.active = false
        compare(clipHistory.secretField, false, "hidden keyboard")
        focused.active = true
        compare(clipHistory.secretField, true, "the later one doesn't know: no word from it")
        focused.focusTargetChanged(true)
        compare(clipHistory.secretField, false, "another field")
        focused.hiddenText = true
        compare(clipHistory.secretField, true, "a password again")
        focused.hiddenText = false
        focused.focusTargetChanged(true)
        first.destroy()
        later.destroy()
        wait(50)
    }

    // The layout that saw the password is unloaded in it (a switch to a far one).
    function test_secretFieldLeft() {
        focused.active = true
        focused.focusTargetChanged(true)
        focused.hints(0)
        focused.hiddenText = true
        var first = layoutPart.createObject(null)
        first.destroy()
        wait(0)
        focused.hiddenText = false
        var next = layoutPart.createObject(null)
        compare(clipHistory.secretField, true, "loaded after it: no word from it")
        focused.focusTargetChanged(true)
        wait(50)
        compare(clipHistory.secretField, false, "the next free field")
        next.destroy()
        wait(0)
    }

    QtObject {
        id: jollaArea
        signal pressed(var touchPoints)
        signal updated(var touchPoints)
        signal released(var touchPoints)
        signal canceled(var touchPoints)
    }
    QtObject {
        id: jollaPager
        property bool moving: false
        property bool interactive: true
    }
    KeyTouches {
        id: keyTouches
        property string log: ""
        function add(what, points) {
            log += what
            for (var i = 0; i < points.length; ++i)
                log += points[i].pointId
        }
        area: jollaArea
        pager: jollaPager
        onPressed: add("p", points)
        onUpdated: add("u", points)
        onReleased: add(canceled ? "c" : "r", points)
    }

    // After a layout swipe Jolla's area reports no press for the finger's
    // next touch.
    function test_keyTouches() {
        var a = [{ "pointId": 0 }], b = [{ "pointId": 1 }]
        function log() {
            var l = keyTouches.log
            keyTouches.log = ""
            return l
        }
        function swipe() {   // takes the touches
            jollaPager.moving = true
            jollaPager.moving = false
        }
        jollaArea.pressed(a)
        jollaArea.updated(a)
        jollaArea.released(a)
        compare(log(), "p0u0r0", "passed on")
        jollaArea.pressed(a)
        swipe()
        log()
        jollaArea.updated(a)
        jollaArea.updated(a)
        jollaArea.canceled(a)
        compare(log(), "p0u0u0c0", "the next touch: pressed where first seen")
        jollaArea.pressed(a)
        swipe()
        jollaArea.released(a)   // a tap
        jollaArea.pressed(a)
        jollaArea.updated(a)
        jollaArea.released(a)
        compare(log(), "p0r0p0u0r0", "a press of its own")
        swipe()   // no finger: the layout menu
        jollaArea.pressed(a)
        jollaArea.updated(a)
        compare(log(), "p0u0")
        jollaPager.moving = true
        jollaArea.pressed(b)   // another finger while it moves
        jollaArea.released(b)
        jollaPager.moving = false
        log()
        jollaArea.updated(a)
        compare(log(), "p0u0", "still the first finger's")
        jollaArea.released(a)
        jollaArea.pressed(a)
        jollaPager.moving = true
        jollaArea.updated(a)   // a second swipe while it moves, taken too
        jollaPager.moving = false
        log()
        jollaArea.updated(a)
        compare(log(), "p0u0", "the touch after two swipes")
        jollaPager.interactive = false   // a drag has claimed the touch
        swipe()
        jollaArea.updated(a)
        compare(log(), "u0", "it stays the drag's")
        jollaPager.interactive = true
        jollaArea.released(a)
    }
}
