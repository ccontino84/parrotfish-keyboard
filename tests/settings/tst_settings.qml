// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
import QtQuick 2.15
import QtTest 1.2
import Nemo.Configuration 1.0
import MeeGo.Connman 0.2
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0
import "arrangements.js" as Arr
import "languageoptions.js" as LanguageOptions

// Every page loads and shows what dconf holds. run.sh's data: fr, uk, bg and
// el not installed (to download), a downloaded de that is not this
// release's (an update).
Item {
    id: root
    width: 540
    height: 960

    // The pages push others through pageStack; record what they push. A
    // pushed Component is created, and destroyed on pop as Silica does.
    QtObject {
        id: pageStack
        property var pushed: []
        property var created: []
        function animatorPush(url, props) { pushed = pushed.concat([String(url)]) }
        function push(page, props) {
            if (page.createObject === undefined)
                return animatorPush(page, props)
            var o = page.createObject(root, props || {})
            created = created.concat([o])
            return o
        }
        function pop() {
            var o = created[created.length - 1]
            created = created.slice(0, -1)
            if (o)
                o.destroy()
        }
    }

    TestCase {
        name: "Settings"
        when: windowShown

        function load(file, props) {
            var c = Qt.createComponent(file)
            verify(c.status === Component.Ready, file + ": " + c.errorString())
            var o = c.createObject(root, props || {})
            verify(o !== null, file)
            return o
        }

        // The first item passing `test`, among the shown ones only.
        function find(item, test) {
            if (!item.visible)
                return null
            if (test(item))
                return item
            var kids = item.children || []
            for (var i = 0; i < kids.length; ++i) {
                var f = find(kids[i], test)
                if (f)
                    return f
            }
            return null
        }

        function findAll(item, test, out) {
            out = out || []
            if (!item.visible)
                return out
            if (test(item))
                out.push(item)
            var kids = item.children || []
            for (var i = 0; i < kids.length; ++i)
                findAll(kids[i], test, out)
            return out
        }

        function menuItem(combo, text) {
            return find(combo.menu, function(i) { return i.text === text && i.clicked !== undefined })
        }

        function byLabel(page, label) {
            return find(page, function(i) { return i.label === label || i.text === label || i.title === label })
        }

        // A language's row, shown: InstalledRow, or DownloadRow.
        function row(page, code, download) {
            return find(page, function(i) {
                return i.code === code && i.languagesPage !== undefined && (i.get !== undefined) === !!download
            })
        }

        // The texts of the shown section headers, in order.
        function headers(page) {
            return findAll(page, function(i) { return i.toString().indexOf("SectionHeader") === 0 })
                   .map(function(i) { return i.text })
        }

        function init() {
            Dconf.values = {}
            MobileData.route = "wifi"
            Languages.setSystemLocale("en_GB")
        }

        function test_section() {
            var s = load("ParrotfishSettings.qml")
            verify(byLabel(s, "Version dev") !== null, "version shown")
            compare(byLabel(s, "Appearance").value, "No fill, no border")
            compare(byLabel(s, "Layout").value, "Number row, single key, sticky key")
            Dconf.values = {"/apps/parrotfish-keyboard/key-fill": "shaded",
                            "/apps/parrotfish-keyboard/key-border": "line",
                            "/apps/parrotfish-keyboard/languages": "en it ru"}
            compare(byLabel(s, "Appearance").value, "Shaded, line")
            compare(byLabel(s, "Typing").value, "English, Italiano, Русский")
            compare(byLabel(s, "Typing").description, "Swipe typing off")
            Dconf.values = {"/apps/parrotfish-keyboard/swipe-typing": true}
            compare(byLabel(s, "Typing").description, "Swipe typing on")
            Dconf.values = {"/apps/parrotfish-keyboard/number-row": false,
                            "/apps/parrotfish-keyboard/language-keys": true}
            compare(byLabel(s, "Layout").value, "Language keys, sticky key")
            Dconf.values = {"/apps/parrotfish-keyboard/numpad": true}
            compare(byLabel(s, "Layout").value, "Numpad, single key, sticky key")
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": "single"}
            compare(byLabel(s, "Layout").value, "Number row, single key, sticky key")
            Dconf.values = {"/apps/parrotfish-keyboard/number-row": false,
                            "/apps/parrotfish-keyboard/sticky": false}
            compare(byLabel(s, "Layout").value, "Off")
            verify(byLabel(s, "Voice input") === null, "no voice helper on the PC")
            var pages = [["Typing", "ParrotfishTyping.qml"], ["Layout", "ParrotfishLayout.qml"],
                         ["Appearance", "ParrotfishAppearance.qml"]]
            for (var i = 0; i < pages.length; ++i) {
                byLabel(s, pages[i][0]).clicked(null)
                var last = String(pageStack.pushed[pageStack.pushed.length - 1])
                verify(last.indexOf(pages[i][1]) >= 0, pages[i][0] + " opens " + last)
            }
            s.destroy()
        }

        // The language list (languages.json, run.sh's data).
        function test_languages() {
            compare(Languages.all.length, 25)
            verify(!Languages.all.filter(function(l) { return l.code === "cs" })[0].experimental)
            verify(Languages.all.filter(function(l) { return l.code === "hr" })[0].experimental)
            verify(Languages.all.filter(function(l) { return l.code === "ca" })[0].experimental)
            verify(Languages.all.filter(function(l) { return l.code === "vi" })[0].experimental)
            compare(Languages.script("uk"), "Cyrl")
            compare(Languages.script("el"), "Grek")
            verify(!Languages.isInstalled("fr") && Languages.isInstalled("ru"))
            compare(Languages.names(["it", "en"]), "English, Italiano")
            compare(Languages.switched("en it", "de", true), "de en it")
            compare(Languages.switched("en it", "it", false), "en")
            compare(Languages.switched("en it ru", "ru", false), "en it -Cyrl", "the last one: the script off")
            compare(Languages.switched("en -Cyrl", "ru", true), "en ru", "on again")
            compare(Languages.switched("-Latn -Cyrl", "ru", true), "ru -Latn", "other scripts' marks kept")
            compare(Languages.switched("", "it", true), "en it", "from the default")
            compare(Languages.switched("en", "ru", false), "en -Cyrl", "off: no default comes back")
            compare(Languages.scriptSwitched("en it", "Hans", false), "en it -Hans")
            compare(Languages.scriptSwitched("", "Hans", false), "-Hans")
            compare(Languages.scriptSwitched("en -Hans -Cyrl", "Hans", true), "en -Cyrl", "on again")
            compare(Languages.typing("-Hans").join(" "), "en", "Latin keeps its default")
            compare(Languages.switched("en -Hans", "it", true), "en it -Hans", "its mark kept")
            compare(Languages.switched("ru", "zh-Hans", true), "ru", "not in the list: nothing")
            verify(Languages.isOff("en -Cyrl", "Cyrl") && !Languages.isOff("en -Cyrl", "Latn"))
            compare(Languages.typing("en -Cyrl", "Cyrl").join(" "), "", "off: none")
            compare(Languages.selected("-Latn").join(" "), "", "off: not the default")
            compare(Languages.selected("it bogus en").join(" "), "en it")
            compare(Languages.typing("fr it").join(" "), "it", "fr not installed")
            compare(Languages.typingAll("en").join(" "), "en", "Cyrillic: none on unless the system's")
            compare(Languages.typingAll("en ru").join(" "), "en ru")
            compare(Languages.typingAll("en ru", ["en.qml", "parrotfish_azerty.qml"]).join(" "), "en", "no Cyrillic layout")
            compare(Languages.typingAll("en ru", ["en.qml"]).join(" "), "en ru", "no Parrotfish layout: all")
            compare(Languages.scriptsOn(["parrotfish_greek.qml", "parrotfish.qml", "parrotfish_qwertz.qml"]), ["Grek", "Latn"])
            compare(Languages.scriptsOn(["parrotfish_pinyin.qml", "en.qml"]), ["Hans"], "pinyin alone: no Latin layout on")
            compare(Languages.scriptsOn(["parrotfish.qml", "parrotfish_jcuken.qml"]), ["Latn", "Cyrl"])
            verify(Languages.scriptsOn(["en.qml"]).indexOf("Hans") >= 0, "no Parrotfish layout: all, pinyin too")
            compare(Languages.menuLetters(["de", "it"]), "äöüßàèéìòù")
            compare(Languages.punctuation(["es"]).period, "¡!.?¿")
            compare(Languages.punctuation(["en"]).comma, ":,;—")
            compare(Languages.punctuation(["it"]).comma, ":,;")
            var cases = [["it_IT", "it"], ["pt_AO", "pt_PT"], ["pt_BR", "pt_BR"], ["nn_NO", "nb"], ["de_CH", "de"],
                         ["fi_FI", "fi"], ["ja_JP", "en"]]
            for (var i = 0; i < cases.length; ++i) {
                Languages.setSystemLocale(cases[i][0])
                compare(Languages.selected("").join(" "), cases[i][1], cases[i][0])
            }
        }

        function test_typing() {
            var p = load("ParrotfishTyping.qml")
            compare(byLabel(p, "Typing languages").value, "English", "Cyrillic: none on unless the system's")
            compare(byLabel(p, "Autocorrect").currentIndex, 1)   // Normal, the default
            compare(byLabel(p, "Autocorrect").description, "Fixes words not in the dictionaries")
            var preview = find(p, function(i) { return i.__inputMethodExtensions !== undefined })
            verify(preview !== null, "preview")
            var clear = find(preview.parent, function(i) { return i.icon !== undefined && String(i.icon.source).indexOf("clear") >= 0 })
            verify(clear === null, "no clear button while empty")
            preview.text = "some text"
            clear = find(preview.parent, function(i) { return i.icon !== undefined && String(i.icon.source).indexOf("clear") >= 0 })
            verify(clear !== null, "clear button shown")
            clear.clicked(null)
            compare(preview.text, "")
            Dconf.values = {"/apps/parrotfish-keyboard/learning": "privacy"}
            compare(byLabel(p, "Learning").currentIndex, 1)
            compare(byLabel(p, "Learning").description, "Suggests nothing learned; only stops corrections you undo")
            byLabel(p, "Typing languages").clicked(null)
            verify(pageStack.pushed[pageStack.pushed.length - 1].indexOf("ParrotfishLanguages.qml") >= 0)
            p.destroy()
        }

        function test_typingAids() {
            var p = load("ParrotfishTyping.qml")
            compare(byLabel(p, "Typing aids").value, "3 on", "the default")
            Dconf.values = {"/apps/parrotfish-keyboard/double-space-period": false,
                            "/apps/parrotfish-keyboard/automatic-capitals": false,
                            "/apps/parrotfish-keyboard/clipboard-history": false}
            compare(byLabel(p, "Typing aids").value, "Off")
            byLabel(p, "Typing aids").clicked(null)
            verify(pageStack.pushed[pageStack.pushed.length - 1].indexOf("ParrotfishTypingAids.qml") >= 0)
            p.destroy()
            Dconf.values = {}
            var a = load("ParrotfishTypingAids.qml")
            verify(find(a, function(i) { return i.__inputMethodExtensions !== undefined }) === null, "no preview")
            verify(byLabel(a, "Period on double space").checked, "on by default")
            verify(!byLabel(a, "Replace emoticons").checked)
            byLabel(a, "Period on double space").clicked(null)
            verify(!byLabel(a, "Period on double space").checked, "switched off")
            verify(!byLabel(a, "Accent on long press").checked, "off by default")
            byLabel(a, "Accent on long press").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/long-press-accent"], true)
            verify(!byLabel(a, "Suggest offensive words").checked, "off by default")
            byLabel(a, "Suggest offensive words").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/offensive-words"], true)
            verify(byLabel(a, "Clipboard history").checked, "on by default")
            byLabel(a, "Clipboard history").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/clipboard-history"], false)
            verify(byLabel(a, "Long-press menu delay") === null, "on the Typing page")
            verify(byLabel(a, "Space before ! ? : ;") === null, "on the Typing languages page")
            a.destroy()
            Dconf.values = {"/apps/parrotfish-keyboard/long-press-accent": true,
                            "/apps/parrotfish-keyboard/offensive-words": true}
            p = load("ParrotfishTyping.qml")
            compare(byLabel(p, "Typing aids").value, "5 on")
            Dconf.values = {"/apps/parrotfish-keyboard/space-before-punctuation": true,
                            "/apps/parrotfish-keyboard/languages": "fr"}
            compare(byLabel(p, "Typing aids").value, "3 on", "French's option isn't one of them")
            verify(byLabel(p, "Drag Backspace to delete words") === null, "on the Gestures page")
            var delay = byLabel(p, "Long-press menu delay")
            compare(delay.value, 400, "the default")
            Dconf.values = {"/apps/parrotfish-keyboard/long-press-delay": "300"}
            compare(delay.value, 300)
            Dconf.values = {"/apps/parrotfish-keyboard/long-press-delay": "100"}
            compare(delay.value, 400, "out of range: the default")
            p.destroy()
        }

        function test_gestures() {
            var p = load("ParrotfishSettings.qml")
            var count = byLabel(p, "Gestures")
            compare(count.value, "2 on", "the default")
            count.clicked(null)
            verify(pageStack.pushed[pageStack.pushed.length - 1].indexOf("ParrotfishGestures.qml") >= 0)
            var g = load("ParrotfishGestures.qml")
            verify(find(g, function(i) { return i.__inputMethodExtensions !== undefined }) !== null, "preview")
            var drag = byLabel(g, "Drag Backspace to delete words")
            var slide = byLabel(g, "Slide the spacebar to move the cursor")
            var past = byLabel(g, "Keep moving past the spacebar's ends")
            var swipe = byLabel(g, "Swipe to switch keyboards")
            compare([drag.checked, slide.checked, past.checked, swipe.checked], [true, false, false, true])
            verify(!past.enabled, "needs the slide")
            slide.clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/space-cursor"], true)
            verify(past.enabled)
            past.clicked(null)
            compare(count.value, "4 on")
            slide.clicked(null)
            verify(past.checked && !past.enabled, "kept for when the slide is back")
            compare(count.value, "2 on", "disabled: not counted")
            swipe.clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/swipe"], "off")
            verify(!swipe.checked)
            drag.clicked(null)
            compare(count.value, "Off")
            verify(byLabel(g, "Swipe over the letters to type") === null, "on the Typing page")
            var t = load("ParrotfishTyping.qml")
            var typing = byLabel(t, "Swipe over the letters to type")
            verify(!typing.checked, "off by default")
            compare(typing.description, "Needs a typing language; swiping then no longer switches keyboards")
            typing.clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/swipe-typing"], true)
            compare(count.value, "Off", "swipe typing isn't a gesture here")
            verify(!swipe.checked && !swipe.enabled, "no switching while swipe typing is on")
            compare(swipe.description, "Off while swipe typing is on (Typing page)")
            typing.clicked(null)
            verify(!swipe.checked && swipe.enabled)
            compare(swipe.description, "Long-press the spacebar to switch too")
            swipe.clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/swipe"], "normal")
            compare(count.value, "1 on")
            typing.clicked(null)
            verify(!swipe.checked && !swipe.enabled)
            compare(count.value, "Off", "switching out while swipe typing is on")
            typing.clicked(null)
            t.destroy()
            g.destroy()
            p.destroy()
        }

        // The rules the keyboard and the settings pages share.
        function test_keySettings() {
            verify(KeySettings.stickyOn(undefined) && KeySettings.stickyOn(true) && KeySettings.stickyOn("true"))
            verify(!KeySettings.stickyOn(false) && !KeySettings.stickyOn("false"))
            compare(KeySettings.languageKeys("", true), "single", "unset, sticky key on: the Single key")
            compare(KeySettings.languageKeys(undefined, false), "", "unset, sticky key off: none")
            compare(KeySettings.languageKeys(true, false), "full")
            compare(KeySettings.languageKeys("true", true), "full")
            compare(KeySettings.languageKeys("single", false), "single")
            compare(KeySettings.languageKeys(false, true), "", "chosen off")
            verify(KeySettings.keysLeft("left", false, "", "right", "right"))
            verify(!KeySettings.keysLeft("right", true, true, "left", "left"), "chosen: the old ones don't count")
            verify(KeySettings.keysLeft("", true, "", "left", "right"), "1.6.0's sticky key on the left")
            verify(!KeySettings.keysLeft("", false, "", "left", "right"), "... unless it was off")
            verify(KeySettings.keysLeft("", false, true, "right", "left"), "1.6.0's language keys on the left")
            verify(!KeySettings.keysLeft("", true, "", "right", "left"), "... unless they were off")
        }

        function test_layout() {
            var p = load("ParrotfishLayout.qml")
            var digits = byLabel(p, "Digits")
            compare(digits.currentIndex, 2)   // Smaller row
            compare(byLabel(p, "Sticky key").currentIndex, 1)   // on
            compare(byLabel(p, "Language keys").currentIndex, 1, "the Single key by default")
            verify(find(p, function(i) { return i.__inputMethodExtensions !== undefined }) !== null, "preview")
            Dconf.values = {"/apps/parrotfish-keyboard/number-row": false,
                            "/apps/parrotfish-keyboard/sticky": false}
            compare(digits.currentIndex, 0)
            compare(digits.description, "Digits behind the ?123 key")
            compare(byLabel(p, "Sticky key").currentIndex, 0)   // off
            compare(byLabel(p, "Language keys").currentIndex, 0, "unset, sticky key off: none")
            Dconf.values = {"/apps/parrotfish-keyboard/numpad": true}
            compare(digits.currentIndex, 3)
            compare(digits.description, "A keypad behind the ?123 key")
            Dconf.values = {"/apps/parrotfish-keyboard/number-row-height": "100"}
            compare(digits.currentIndex, 1)
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": true,
                            "/apps/parrotfish-keyboard/language-keys-side": "left"}
            compare(byLabel(p, "Language keys").currentIndex, 2)   // the full set
            // One side for the sticky key and the language keys; 1.6.0's two until it is chosen.
            var side = byLabel(p, "Side")
            compare(side.currentIndex, 1, "1.6.0's language keys on the left")
            compare(side.description, "For the language keys and the sticky key")
            Dconf.values = {"/apps/parrotfish-keyboard/sticky-side": "left"}
            compare(byLabel(p, "Sticky key").currentIndex, 1)
            compare(side.currentIndex, 1, "1.6.0's sticky key on the left")
            compare(side.description, "For the sticky key")
            Dconf.values = {"/apps/parrotfish-keyboard/sticky-side": "left", "/apps/parrotfish-keyboard/sticky": false}
            verify(!side.visible, "neither key: no side")
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys-side": "left"}
            compare(side.currentIndex, 0, "language keys off in 1.6.0: their side doesn't count")
            menuItem(side, "Left").clicked()
            compare(Dconf.values["/apps/parrotfish-keyboard/added-keys-side"], "left")
            compare(side.currentIndex, 1)
            Dconf.values = {"/apps/parrotfish-keyboard/sticky-side": "left", "/apps/parrotfish-keyboard/added-keys-side": "right"}
            compare(side.currentIndex, 0, "the new setting first")
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": "single", "/apps/parrotfish-keyboard/sticky": false}
            compare(side.description, "For the language key")
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": true, "/apps/parrotfish-keyboard/sticky": false}
            compare(side.description, "For the language keys")
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": "single",
                            "/apps/parrotfish-keyboard/languages": "es en"}
            compare(byLabel(p, "Language keys").currentIndex, 1)
            compare(byLabel(p, "Language keys").description, "On the sticky key's long press: ñ")
            compare(byLabel(p, "Sticky key").currentIndex, 1)
            verify(byLabel(p, "Sticky key").enabled)
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": "single",
                            "/apps/parrotfish-keyboard/languages": "en"}
            compare(byLabel(p, "Language keys").description, "None of your typing languages has a letter for it")
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": "single", "/apps/parrotfish-keyboard/sticky": false,
                            "/apps/parrotfish-keyboard/languages": "es en", "/apps/parrotfish-keyboard/sticky-key": "@"}
            compare(byLabel(p, "Language keys").description, "One key that follows the language you type: ñ '")
            // Single key and sticky key together: the sticky key starts on the language letter.
            menuItem(byLabel(p, "Sticky key"), "On").clicked()
            compare(Dconf.values["/apps/parrotfish-keyboard/sticky"], true)
            compare(Dconf.values["/apps/parrotfish-keyboard/sticky-key"], "letter")
            Dconf.values = {"/apps/parrotfish-keyboard/sticky-key": "@"}
            menuItem(byLabel(p, "Language keys"), "Single key").clicked()
            compare(Dconf.values["/apps/parrotfish-keyboard/sticky-key"], "letter")
            Dconf.values = {"/apps/parrotfish-keyboard/sticky-key": "@", "/apps/parrotfish-keyboard/sticky": false}
            menuItem(byLabel(p, "Language keys"), "Single key").clicked()
            compare(Dconf.values["/apps/parrotfish-keyboard/sticky-key"], "@", "sticky key off: its sign kept")
            Dconf.values = {"/apps/parrotfish-keyboard/sticky-key": "@"}
            menuItem(byLabel(p, "Language keys"), "Full set").clicked()
            compare(Dconf.values["/apps/parrotfish-keyboard/sticky-key"], "@", "the full set keeps the sign")
            var none = "None of your typing languages uses them"
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": true, "/apps/parrotfish-keyboard/languages": "en"}
            compare(byLabel(p, "Language keys").description, none)   // English has none
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": true, "/apps/parrotfish-keyboard/languages": "en de"}
            verify(byLabel(p, "Language keys").description !== none, "German has some")
            Dconf.values = {"/sailfish/text_input/active_layout": "parrotfish_greek.qml"}
            compare(byLabel(p, "Sticky key").description, "Only for the Latin layouts")
            verify(byLabel(p, "Sticky key").enabled, "enabled: the description says where it applies")
            verify(side.visible)
            p.destroy()
        }

        function test_appearance() {
            var p = load("ParrotfishAppearance.qml")
            compare(byLabel(p, "Key height in portrait").value, 85)
            compare(byLabel(p, "Key height in landscape").value, 100)
            compare(byLabel(p, "Space between keys").value, 5)
            var space = byLabel(p, "Space key width")
            compare(space.value, 100)
            compare([space.minimumValue, space.maximumValue, space.stepSize], [82, 118, 6])
            Dconf.values = {"/apps/parrotfish-keyboard/space-width": "200"}
            compare(space.value, 100)   // out of range: the default
            Dconf.values = {"/apps/parrotfish-keyboard/space-width": "112"}
            compare(space.value, 112)
            compare(byLabel(p, "Key fill").currentIndex, 0)
            compare(byLabel(p, "Key border").currentIndex, 0)
            verify(byLabel(p, "Long-press hint").checked)
            var tint = byLabel(p, "Key highlight")
            compare(tint.currentIndex, 1)   // Subtle
            verify(tint.enabled, "always: it says where it applies")
            compare(tint.description, "Language keys and numpad digits")
            Dconf.values = {"/apps/parrotfish-keyboard/numpad": true, "/apps/parrotfish-keyboard/accent-tint": "25"}
            compare(tint.currentIndex, 2)
            Dconf.values = {"/apps/parrotfish-keyboard/language-keys": true, "/apps/parrotfish-keyboard/accent-tint": "0"}
            verify(tint.enabled)
            compare(tint.currentIndex, 0)
            var field = find(p, function(i) { return i.__inputMethodExtensions !== undefined })
            verify(field !== null && field.__inputMethodExtensions.parrotfishNoLearning === true)
            p.destroy()
        }

        function test_languagesPage() {
            var p = load("ParrotfishLanguages.qml")
            // The Keyboards key unread: every alphabet with a language installed.
            compare(headers(p), ["Latin", "Cyrillic", "Download"])
            compare(p.typed.join(" "), "en", "Cyrillic: none on unless the system's")
            verify(row(p, "en") && row(p, "en").on, "en"); verify(row(p, "ru") && !row(p, "ru").on, "ru"); verify(row(p, "it") && !row(p, "it").on, "it")
            verify(byLabel(p, "Tap a language to turn it on.") !== null, "Cyrillic, none on")
            verify(row(p, "fr", true) !== null && row(p, "uk", true) !== null && row(p, "el", true) !== null)
            verify(row(p, "fr") === null, "no switch for a language not installed")
            // Download: by alphabet.
            var groups = findAll(p, function(i) { return i.script !== undefined && i.count !== undefined })
            compare(groups.map(function(g) { return g.script }), ["Latn", "Cyrl", "Grek"])

            // Switches: only the tapped one's alphabet is written; the last
            // one off turns the alphabet off.
            row(p, "ru").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "ru", "Latin keeps its default")
            verify(byLabel(p, "Tap a language to turn it on.") === null)
            row(p, "it").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "en it ru")
            row(p, "en").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "it ru")
            row(p, "it").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "ru -Latn", "the last Latin one: off")
            compare(p.typed.join(" "), "ru")
            row(p, "ru").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "-Latn -Cyrl")
            verify(byLabel(p, "Tap a language to turn it on.") === null, "off: no line")
            compare(p.typed.join(" "), "", "nothing comes back")
            row(p, "en").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "en -Cyrl", "on again")
            Dconf.values = {}

            // Cyrillic's Keys: the switch key, or one language's rows.
            var keys = byLabel(p, "Keys")
            verify(keys !== null, "Cyrillic only")
            compare(keys.texts, ["Automatic", "Русский", "Українська", "Български", "Српски"])
            compare(keys.currentIndex, 0)
            compare(keys.description, "A key on the keyboard switches between them", "none on")
            Dconf.values = {"/apps/parrotfish-keyboard/languages": "en ru"}
            compare(keys.description, "Русский keys", "one on (the only Cyrillic one installed here)")
            Dconf.values = {"/apps/parrotfish-keyboard/fixed-keys-jcuken": "bg"}
            compare(keys.currentIndex, 3)
            compare(keys.description, "", "a fixed choice: no line")
            Dconf.values = {}

            // Keyboards: the Greek layout on, the Cyrillic one off.
            Dconf.values = {"/sailfish/text_input/enabled_layouts": ["en.qml", "parrotfish.qml", "parrotfish_greek.qml"]}
            compare(headers(p), ["Latin", "Cyrillic", "Greek", "Download"])
            verify(byLabel(p, "Turn on Auto (Кириллица) in Keyboards to type these.") !== null)
            verify(byLabel(p, "No languages yet: download one below.") !== null, "Greek")
            verify(!row(p, "ru").on, "Cyrillic off: its languages too")
            row(p, "ru").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], undefined, "Cyrillic off: nothing happens")
            // A choice of an alphabet that is off is kept.
            var v = Object.assign({}, Dconf.values)
            v["/apps/parrotfish-keyboard/languages"] = "en ru"
            Dconf.values = v
            row(p, "it").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "en it ru")

            // Mobile data: the second tap downloads.
            MobileData.route = "cellular"
            verify(p.mobileData)
            row(p, "fr", true).clicked(null)
            compare(p.armed, "fr")
            p.destroy()
        }

        function test_updates() {
            var p = load("ParrotfishLanguages.qml")
            verify(row(p, "de").downloadUsed, "tried first, though not this release's")
            verify(!row(p, "de").on && row(p, "de", true) === null, "off: no update offered")
            compare([p.updateCount, p.updateBytes], [0, 0])
            row(p, "de").clicked(null)
            verify(row(p, "de", true) !== null, "on: de's update")
            compare(p.updateCount, 1)
            verify(p.updateBytes > 1000000, p.updateBytes)
            compare(headers(p)[0], "Updates")
            LanguageDownloads.download("de")
            row(p, "de").clicked(null)
            verify(!row(p, "de").on && row(p, "de", true).busy, "off while it downloads: still there, to stop it")
            row(p, "de", true).cancel()
            verify(row(p, "de", true) === null, "stopped: gone")
            Dconf.values = {"/apps/parrotfish-keyboard/languages": "de", "/sailfish/text_input/enabled_layouts": ["parrotfish_greek.qml"]}
            compare(p.updateCount, 0, "its layout off")
            p.destroy()
        }

        function test_voice() {
            var p = load("ParrotfishVoice.qml")
            verify(byLabel(p, "Voice input") !== null)
            p.destroy()
            // The shared download face (DataDownload): nothing there, nothing running.
            compare(VoiceModel.state, "")
            compare(VoiceModel.error, "")
            verify(!VoiceModel.ready && VoiceModel.received === 0 && VoiceModel.diskUsage === 0)
            VoiceModel.cancel()
            VoiceModel.remove()
            verify(!VoiceModel.ready)
        }

        function test_learned() {
            var p = load("ParrotfishLearned.qml", {"learned": Qt.createQmlObject(
                "import Parrotfish.Keyboard 1.0; LearnedWords {}", root)})
            verify(byLabel(p, "Learned words") !== null)
            p.destroy()
        }

        // The Keys choice has the layout's rows (arrangements.js).
        function test_keySets() {
            var keys = LanguageOptions.options().filter(function(o) { return o.key.indexOf("fixed-keys-") === 0 })
            compare(keys.length, 1)
            compare(keys[0].values, [""].concat(Arr.keySets(keys[0].key.slice("fixed-keys-".length))))
        }

        // A language's option: under its row while it is on; an alphabet's: in its section.
        function test_languageOption() {
            var p = load("ParrotfishLanguages.qml")
            compare(p.languageName("uk"), "Українська")
            verify(byLabel(p, "Space before ! ? : ;") === null, "French not installed")
            p.destroy()
            p = load("ParrotfishLanguages.qml", {"options": [
                {"language": "it", "key": "a", "label": "For it", "description": ""},
                {"script": "Latn", "key": "b", "label": "For Latin", "description": ""},
                {"script": "Grek", "key": "c", "label": "For Greek", "description": ""}]})
            verify(byLabel(p, "For it") === null, "Italian is off")
            verify(byLabel(p, "For Latin") !== null)
            verify(byLabel(p, "For Greek") === null, "no Greek section")
            row(p, "it").clicked(null)
            var option = byLabel(p, "For it")
            verify(option !== null, "on")
            var it = row(p, "it")
            tryVerify(function() { return option.mapToItem(p, 0, 0).y === it.mapToItem(p, 0, 0).y + it.height }, 2000,
                      "right under it")
            row(p, "it").clicked(null)
            verify(byLabel(p, "For it") === null, "off again")
            p.destroy()
            var vietnamese = LanguageOptions.options().filter(function(o) { return o.language === "vi" })[0]
            var tones = load("LanguageOption.qml", {"option": vietnamese})
            var placement = byLabel(tones, "Tone placement")
            compare(placement.texts, ["hòa, thủy", "hoà, thuỷ"])
            compare([placement.currentIndex, placement.description], [0, ""])
            Dconf.values = {"/apps/parrotfish-keyboard/tone-placement": "new"}
            compare(placement.currentIndex, 1)
            tones.destroy()
            Dconf.values = {}
            var french = LanguageOptions.options().filter(function(o) { return o.language === "fr" })[0]
            var o = load("LanguageOption.qml", {"option": french})
            var space = byLabel(o, "Space before ! ? : ;")
            verify(!space.checked, "off by default")
            compare(space.description, "In French text, keeps the space after a picked suggestion")
            space.clicked()
            compare(Dconf.values["/apps/parrotfish-keyboard/space-before-punctuation"], true)
            verify(space.checked)
            o.destroy()
        }

        // A download's states, and what a tap does in each.
        function test_downloadRow() {
            var p = load("ParrotfishLanguages.qml")
            var r = load("DownloadRow.qml", {"languagesPage": p, "code": "xx", "name": "Xx", "size": 3000000})
            var downloads = 0
            r.download.connect(function() { ++downloads })
            function says(text) { return find(r, function(i) { return i.text === text }) !== null }
            verify(says("3 MB"))
            r.experimental = true
            r.note = "A note"
            verify(says("Experimental · A note · 3 MB"))
            r.clicked(null)
            compare(downloads, 1)
            r.job = {"state": "queued"}
            verify(says("Waiting"))
            r.job = {"state": "downloading", "received": 1500000, "total": 3000000}
            verify(says("1.5 of 3 MB"))
            r.clicked(null)
            compare(downloads, 1, "busy: nothing")
            r.job = {"state": "failed", "error": "space 5000000"}
            verify(says("Not enough storage: 5 MB more needed. Tap to try again"))
            compare(r.menu, null)
            r.leftovers = true
            verify(r.menu !== null, "Delete")
            r.clicked(null)
            compare(downloads, 2, "again")
            r.destroy()
            p.destroy()
        }

        // The pinyin data (run.sh: Chinese input installed, nothing downloaded).
        function test_chineseData() {
            verify(ChineseData.installed && !ChineseData.ready)
            verify(ChineseData.downloadSize > 30000000, ChineseData.downloadSize)
            var p = load("ParrotfishLanguages.qml")
            var item = find(p, function(i) { return i.code === "zh-Hans" && i.languagesPage !== undefined })
            verify(item !== null, "the row under Download")
            var labels = findAll(item, function(i) { return i.text !== undefined && String(i.text).indexOf("拼音") >= 0 })
            verify(labels.length === 1 && labels[0].text.indexOf("MB") > 0, labels.length ? labels[0].text : "none")
            verify(headers(p).indexOf("Download") >= 0, headers(p))
            p.destroy()
        }

        // An older download than the pins' tag: an update, with the Latin ones;
        // the installed row stays. Deleted at the end.
        function test_chineseUpdate() {
            var version = new XMLHttpRequest()
            version.open("PUT", Qt.resolvedUrl("../home/.local/share/parrotfish-keyboard/dictionaries/zh-Hans/version"),
                         false)
            version.send("chinese-0\n")
            verify(ChineseData.ready && ChineseData.downloaded && ChineseData.update)
            var p = load("ParrotfishLanguages.qml")
            verify(headers(p).indexOf("Updates") >= 0, headers(p))
            verify(find(p, function(i) { return i.code === "zh-Hans" && i.get !== undefined }) !== null,
                   "the update row")
            verify(find(p, function(i) { return i.code === "zh-Hans" && i.removeData !== undefined
                                                && i.get === undefined }) !== null, "the installed row")
            verify(p.updateBytes >= ChineseData.downloadSize, p.updateBytes)

            // Its switch; the Typing summary leaves it out when off.
            var chinese = row(p, "zh-Hans")
            var t = load("ParrotfishTyping.qml")
            var layouts = {"/sailfish/text_input/enabled_layouts": ["parrotfish.qml", "parrotfish_pinyin.qml"]}
            Dconf.values = layouts
            verify(chinese.on)
            compare(byLabel(t, "Typing languages").value, "English, 中文 (简体)")
            chinese.clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "-Hans")
            verify(!chinese.on)
            compare(p.updateCount, 0, "off: no update offered")
            compare(byLabel(t, "Typing languages").value, "English")
            row(p, "it").clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "en it -Hans", "another language: still off")
            chinese.clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], "en it")
            verify(chinese.on)
            Dconf.values = {"/sailfish/text_input/enabled_layouts": ["parrotfish.qml"]}
            verify(!chinese.on, "its layout off")
            chinese.clicked(null)
            compare(Dconf.values["/apps/parrotfish-keyboard/languages"], undefined, "nothing happens")
            Dconf.values = {}
            compare(byLabel(t, "Typing languages").value, "English, 中文 (简体)", "layouts unread: all count as on")
            p.destroy()
            var stamp = Qt.createQmlObject("import Nemo.Configuration 1.0; ConfigurationValue {"
                + " key: '/apps/parrotfish-keyboard/dictionaries-changed'; defaultValue: '' }", root)
            ChineseData.remove()
            verify(!ChineseData.ready, "deleted")
            compare(byLabel(t, "Typing languages").value, "English", "deleted: out of the summary at once")
            t.destroy()
            stamp.value = undefined
            stamp.destroy()
        }

        // Chinese has its own files (run.sh seeds a count): listed, and
        // cleared through Clear one language, whose page is gone by the time
        // the remorse runs.
        function test_learnedChinese() {
            var learned = Qt.createQmlObject("import Parrotfish.Keyboard 1.0; LearnedWords {}", root)
            function codes() {
                return learned.languages().map(function(l) { return l.code + ":" + l.name })
            }
            verify(codes().indexOf("zh-Hans:中文") >= 0, codes())
            var p = load("ParrotfishLearned.qml", {"learned": learned})
            byLabel(p, "Clear one language…").clicked()
            var chooser = pageStack.created[pageStack.created.length - 1]
            verify(chooser !== undefined, "the language page")
            var item = null
            tryVerify(function() {
                item = find(chooser, function(i) { return i.text === "中文" })
                return item !== null
            })
            Remorse.last = null
            item.parent.clicked(null)
            wait(0)
            verify(Remorse.last !== null, "remorse first")
            compare(Remorse.last.text, "Clearing 中文")
            Remorse.last.fn()
            verify(codes().indexOf("zh-Hans:中文") < 0, codes())   // the keyboard is told: run.sh checks
            p.destroy()
            learned.destroy()
        }

        // KeyboardInfo reads the real dconf (run.sh seeds autocorrect,
        // languages, number-row in a private session).
        function test_diagnostics() {
            var p = load("ParrotfishDiagnostics.qml", {"info": Qt.createQmlObject(
                "import Parrotfish.Keyboard 1.0; KeyboardInfo {}", root)})
            verify(p.text.indexOf("Parrotfish dev") === 0, p.text)
            verify(p.text.indexOf("\nautocorrect normal\n") >= 0, p.text)
            verify(p.text.indexOf("\nlanguages en it -Hans\n") >= 0, "a mark isn't a missing language: " + p.text)
            verify(p.text.indexOf("\nnumber-row false\n") >= 0, p.text)
            verify(p.text.indexOf("\nenabled_layouts ") >= 0, p.text)
            verify(p.text.indexOf("\nkey-fill -\n") >= 0, p.text)
            verify(p.text.indexOf("\ndictionaries ") >= 0, p.text)
            p.destroy()
        }

        // The field to try the keyboard in: a tap places the cursor, a long
        // press selects the word, as in Silica's fields. No input method here:
        // that it gets the word being typed first shows only on a device.
        function test_previewField() {
            var page = load("ParrotfishGestures.qml")
            var field = find(page, function(i) { return i.selectWord !== undefined })
            field.text = "one three"
            var three = field.positionToRectangle(6)
            mouseClick(field, three.x, three.y + three.height / 2)
            compare(field.cursorPosition, 6)
            verify(field.activeFocus)
            compare(field.selectedText, "")
            mousePress(field, three.x, three.y + three.height / 2)
            tryCompare(field, "selectedText", "three", 2000)
            mouseRelease(field, three.x, three.y + three.height / 2)
            compare(field.selectedText, "three", "stays")
            page.destroy()
        }

        // The clipboard's formats, never its text: the report is public.
        TextEdit { id: copied; text: "correct horse" }
        function test_diagnosticsClipboard() {
            copied.selectAll()
            copied.copy()
            var text = Qt.createQmlObject("import Parrotfish.Keyboard 1.0; KeyboardInfo {}", root).diagnostics()
            verify(/\nclipboard .*text\/plain/.test(text), text)
            compare(text.indexOf("correct horse"), -1)
        }

        // Reset asks first (remorse), then unsets every key, hidden and
        // old ones too (run.sh seeds sticky-key and key-tuning, and checks
        // that nothing is left afterwards).
        function test_resetAndReport() {
            var s = load("ParrotfishSettings.qml")
            var info = Qt.createQmlObject("import Parrotfish.Keyboard 1.0; KeyboardInfo {}", root)
            byLabel(s, "Reset").clicked()
            verify(Remorse.last !== null, "remorse first")
            compare(Remorse.last.text, "Settings back to defaults")
            verify(info.diagnostics().indexOf("\nautocorrect normal\n") >= 0, "not before the timer")
            Remorse.last.fn()
            var text = info.diagnostics()
            verify(text.indexOf("\nautocorrect -\n") >= 0, text)
            verify(text.indexOf("\nnumber-row -\n") >= 0, text)
            verify(text.indexOf("\nlanguages -\n") >= 0, "languages too: " + text)
            s.destroy()
        }
    }
}
