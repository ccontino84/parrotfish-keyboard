.pragma library
.import "keydata.js" as KeyData
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The keys the layout shows: keydata.js's arrangements with the layout's
// settings. More of a key than there: added = a key not on Jolla's layout (a
// language key), fb = its caption for no letter, tinted = the language key's
// look even then (the Single key), letterSlot = the slot whose letter the
// sticky key offers. get()'s Latin arrangements carry their `numpad`.

var arrangements = KeyData.arrangements
var numpad = KeyData.numpad
var numpadMore = KeyData.numpadMore

// Pinyin (Chinese): QWERTY's letters, without the sticky key and accents;
// the CJK handler converts them (layouts_parrotfish_cjk.conf).
arrangements["pinyin"] = (function() {
    var q = withoutSticky(arrangements["qwerty"])
    var rows = []
    for (var r = 0; r < q.rows.length; ++r) {
        var keys = []
        for (var i = 0; i < q.rows[r].keys.length; ++i) {
            var k = q.rows[r].keys[i]
            var key = {"c": k.c, "s": k.s, "y": k.y, "y2": KeyData.pinyinSigns[k.c] || k.y2}
            if (key.y2.length > 1)
                key.fit = true
            keys.push(key)
        }
        rows.push({"split": q.rows[r].split, "keys": keys})
    }
    return {"name": "拼音", "script": "Hans", "symbolCaption": "拼音", "rows": rows}
})()

// What the sticky key can type, in its long-press menu's order.
var stickySigns = "'\"-_@#/"

// The long-press menu of a key typing `sign`: it first, then the sticky
// key's other signs.
function signsAfter(sign) {
    return sign + stickySigns.replace(sign, "")
}

// Shift and Backspace at Jolla's narrow width: eight keys or more in the
// bottom letter row (its tr.qml; seven keep the wide ones, as fr.qml), or the
// arrangement's own (ru.qml).
function narrowEnds(a) {
    return a.narrowEnds === true || a.rows[a.rows.length - 1].keys.length > 7
}

// The sticky key's long-press menu: the language letter it offers first, if any.
function stickyMenu(letter) {
    return letter !== "" && stickySigns.indexOf(letter) < 0 ? letter + stickySigns : stickySigns
}

// The sticky key at the end of its row. Without an apostrophe key (QWERTZ,
// QWERTY with the language keys) it goes in the bottom letter row.
function placeSticky(a) {
    if (!a.stickyInLastRow)
        return a
    var rows = a.rows.slice()
    var last = rows.length - 1
    rows[last] = {"split": rows[last].split,
                  "keys": rows[last].keys.concat([{"c": "'", "s": "'", "sticky": true}])}
    return {"name": a.name, "rows": rows}
}

// `a` without the sticky key: Jolla's rows (noSticky: caption → [y, y2];
// noStickyKey: the key in its place, with its signs).
function withoutSticky(a) {
    var rows = []
    for (var r = 0; r < a.rows.length; ++r) {
        var keys = []
        for (var i = 0; i < a.rows[r].keys.length; ++i) {
            var k = a.rows[r].keys[i]
            if (k.sticky && !a.noStickyKey)
                continue
            var copy = {}
            for (var p in k)
                if (p !== "sticky")
                    copy[p] = k[p]
            if (k.sticky) {
                copy.c = a.noStickyKey.c
                copy.s = a.noStickyKey.s
            }
            var signs = a.noSticky ? a.noSticky[k.c] : null
            if (signs) {
                copy.y = signs[0]
                copy.y2 = signs[1]
            }
            keys.push(copy)
        }
        rows.push({"split": a.rows[r].split, "keys": keys})
    }
    return {"name": a.name, "rows": rows}
}

// `a` with the language keys (a key's `slot`: its index in the language's
// extra-keys): QWERTZ's are de.qml's ü / ö ä; QWERTY and AZERTY get them at
// their `slots`. Without them, QWERTZ is QWERTY with Z and Y swapped.
function withLanguageKeys(a) {
    if (!a.slots)
        return a
    var rows = []
    for (var r = 0; r < a.rows.length; ++r) {
        var keys = [], sticky = null
        for (var i = 0; i < a.rows[r].keys.length; ++i) {
            var k = a.rows[r].keys[i]
            if (k.sticky && r < a.rows.length - 1)
                continue   // to the last row (placeSticky)
            if (k.sticky)
                sticky = keys.length
            keys.push(k)
        }
        for (i = 0; i < a.slots.length; ++i)
            if (a.slots[i].row === r)
                keys.push({"c": "", "s": "", "y": a.slots[i].y, "y2": a.slots[i].y2, "fit": true, "slot": i,
                           "added": true})
        // The sticky key stays the outermost; the signs keep their places.
        if (sticky !== null) {
            var outer = keys.slice()
            outer.push(outer.splice(sticky, 1)[0])
            keys = keepSigns(keys, outer)
        }
        rows.push({"split": a.rows[r].split, "keys": keys})
    }
    // A sticky key that was in the middle row goes to the last one.
    var moved = rows.length > 1 && a.rows[1].keys.some(function(k) { return k.sticky })
    return {"name": a.name, "rows": rows, "stickyInLastRow": moved || a.stickyInLastRow === true,
            "noStickyKey": a.noStickyKey}
}

function withoutLanguageKeys(name, a) {
    if (a.slots)
        return a
    var q = arrangements["qwerty"]
    var rows = []
    for (var r = 0; r < q.rows.length; ++r) {
        var keys = []
        for (var i = 0; i < q.rows[r].keys.length; ++i) {
            var k = q.rows[r].keys[i]
            var swap = k.c === "y" ? a.rows[0].keys[5] : k.c === "z" ? a.rows[2].keys[0] : null
            if (swap) {
                var copy = {}
                for (var p in k)
                    copy[p] = k[p]
                copy.c = swap.c
                copy.s = swap.s
                copy.a = swap.a
                copy.A = swap.A
                k = copy
            }
            keys.push(k)
        }
        rows.push({"split": q.rows[r].split, "keys": keys})
    }
    return {"name": a.name, "noSticky": q.noSticky, "rows": rows}
}

// With the sticky key off, a language key (slot 4) in its place, if a typing
// language has a letter for it (`withLetter`), so that the keys keep their places.
function withLanguageKeyInLastRow(a, withLetter) {
    var last = a.rows.length - 1
    var inPlace = a.rows[last].keys.some(function(k) { return k.sticky })
    if (!withLetter || !inPlace && !a.stickyInLastRow)
        return a
    var rows = a.rows.slice()
    var keys = rows[last].keys.slice()
    var key = {"c": "'", "s": "'", "fit": true, "slot": 4, "fb": "'", "added": true}
    var at = -1
    for (var i = 0; i < keys.length; ++i)
        if (keys[i].sticky)
            at = i
    if (at >= 0) {
        key.y = keys[at].y
        key.y2 = keys[at].y2
        keys[at] = key
    } else {
        keys.push(key)
    }
    rows[last] = {"split": rows[last].split, "keys": keys}
    return {"name": a.name, "rows": rows, "stickyInLastRow": false}
}

// The Single key setting with the sticky key off: one language key in the
// sticky key's place (after L, or after N on AZERTY), keeping its signs.
function withSingleKey(a) {
    var rows = []
    for (var r = 0; r < a.rows.length; ++r) {
        var keys = []
        for (var i = 0; i < a.rows[r].keys.length; ++i) {
            var k = a.rows[r].keys[i]
            keys.push(k.sticky ? {"c": "'", "s": "'", "y": k.y, "y2": k.y2, "slot": 0, "fb": "'", "added": true,
                                  "tinted": true} : k)
        }
        rows.push({"split": a.rows[r].split, "keys": keys})
    }
    return copyWithRows(a, rows)
}

// With the language keys and the sticky key on: the sticky key's long press
// also offers the language letter of the place it holds (`letterSlot`).
function stickyWithLetter(a, slot) {
    var rows = []
    for (var r = 0; r < a.rows.length; ++r) {
        var keys = []
        for (var i = 0; i < a.rows[r].keys.length; ++i) {
            var k = a.rows[r].keys[i]
            if (k.sticky) {
                k = copyOf(k)
                k.letterSlot = slot
            }
            keys.push(k)
        }
        rows.push({"split": a.rows[r].split, "keys": keys})
    }
    return copyWithRows(a, rows)
}

// The Left side setting: the sticky key and the language keys at the start of
// their rows, the sticky key outermost, in the number row too; the
// symbol-view signs stay in place.
function keysLeft(a) {
    var toLeft = function(keys, split) {
        var lead = [], slots = [], rest = [], half = split
        for (var i = 0; i < keys.length; ++i) {
            var k = keys[i]
            var group = k.sticky ? lead : k.slot !== undefined ? slots : rest
            if (group !== rest && i >= half)
                split += 1   // the same letters on each half
            group.push(k)
        }
        return {"split": split, "keys": keepSigns(keys, lead.concat(slots, rest))}
    }
    var rows = []
    for (var r = 0; r < a.rows.length; ++r)
        rows.push(toLeft(a.rows[r].keys, a.rows[r].split))
    var b = copyWithRows(a, rows)
    if (a.numbers) {
        var numbers = toLeft(a.numbers, Math.floor(a.numbers.length / 2))
        b.numbers = numbers.keys
        b.numbersSplit = numbers.split
    }
    return b
}

// `keys` in a new order (`moved`), each place keeping its symbol-view signs
// (only if every key has signs); `fit` belongs to the sign, not the key.
function keepSigns(keys, moved) {
    for (var i = 0; i < keys.length; ++i)
        if (keys[i].y === undefined)
            return moved
    var result = []
    for (i = 0; i < moved.length; ++i) {
        var copy = copyOf(moved[i])
        copy.y = keys[i].y
        copy.y2 = keys[i].y2
        if (keys[i].fit)
            copy.fit = true
        else
            delete copy.fit
        result.push(copy)
    }
    return result
}

// The index in a long-press `menu` (a key's accents) of the letter a long
// press starts on instead of the key's own (`own`), or -1: the first of the
// language's `letters` in the menu, none if that is `own`; with `letters`
// null (no language installed), the menu's only letter besides `own`.
function startAccent(menu, own, letters) {
    own = own.toLowerCase()
    var at = -1, i, c
    if (letters === null) {
        for (i = 0; i < menu.length; ++i) {
            c = menu.charAt(i).toLowerCase()
            if (c === c.toUpperCase() || c === own || (c >= "a" && c <= "z"))
                continue   // a sign (› too) or the key's own letter
            if (at >= 0)
                return -1
            at = i
        }
        return at
    }
    for (i = 0; i < letters.length; ++i) {
        c = letters.charAt(i)
        at = menu.indexOf(c)
        if (at >= 0)
            return c === own ? -1 : at
    }
    return -1
}

// What a long-press cell shows and types for the menu's `c` on the key
// `caption`: L's · is Catalan's whole l·l, as on Android and iOS.
function popupText(caption, c, shifted) {
    if (c !== "\u00b7" || caption.toLowerCase() !== "l")
        return c
    return shifted ? "L\u00b7L" : "l\u00b7l"
}

// Letters of their own rather than accented forms of their key's letter.
var ownLetters = "\u00df\u00e6\u0153\u00fe\u00f0"

// startAccent for a language key: the language's first letter besides
// `own`, else the menu's first other letter, else -1 (`own`).
function groupStartAccent(menu, own, letters) {
    own = own.toLowerCase()
    var i, c
    for (i = 0; letters !== null && i < letters.length; ++i) {
        c = letters.charAt(i)
        if (c !== own && menu.indexOf(c) >= 0)
            return menu.indexOf(c)
    }
    for (i = 0; i < menu.length; ++i) {
        c = menu.charAt(i).toLowerCase()
        if (c !== own && c !== c.toUpperCase())
            return i
    }
    return -1
}

// The long-press menus for a language key showing `letter`: the accented
// forms of the key that has it among its accents (è: E's), `letter`
// included, without the plain letter, ownLetters and the signs; none if
// `letter` has no other form. As accentMenus for the language's `letters`.
function menusOf(a, letter, letters) {
    var none = {"a": "", "A": "", "more": "", "moreShifted": ""}
    if (letter === "" || ownLetters.indexOf(letter) >= 0)
        return none
    var forms = function(accents, plain) {
        var out = ""
        for (var i = 0; i < accents.length; ++i) {
            var c = accents.charAt(i)
            if (c !== plain && c.toLowerCase() !== c.toUpperCase() && ownLetters.indexOf(c.toLowerCase()) < 0)
                out += c
        }
        return out
    }
    for (var r = 0; r < a.rows.length; ++r)
        for (var i = 0; i < a.rows[r].keys.length; ++i) {
            var k = a.rows[r].keys[i]
            if (k.slot === undefined && k.a && k.a.indexOf(letter) >= 0) {
                var lower = forms(k.a, k.c)
                return lower.length > 1 ? accentMenus(lower, forms(k.A || "", k.s), letters, letter) : none
            }
        }
    return none
}

// The script of the arrangement called `name` (ISO 15924).
function scriptOf(name) {
    var a = arrangements[name]
    return a && a.script ? a.script : "Latn"
}

// The switch key's label for `language` in arrangement `a`, or "".
function switchLabel(a, language) {
    for (var i = 0; a && a.switchKeys && i < a.switchKeys.length; ++i)
        if (a.switchKeys[i].language === language)
            return a.switchKeys[i].label
    return ""
}

// The languages of `codes` the arrangement called `name` has a switch key
// label for (ЙЦУКЕН: ru, uk, bg), in the order of `codes`.
function switchable(name, codes) {
    var a = arrangements[name], out = []
    for (var i = 0; i < codes.length; ++i)
        if (switchLabel(a, codes[i]) !== "")
            out.push(codes[i])
    return out
}

// The languages the arrangement called `name` has a switch key label for (ЙЦУКЕН: ru, uk, bg).
function keySets(name) {
    var a = arrangements[name], out = []
    for (var i = 0; a && a.switchKeys && i < a.switchKeys.length; ++i)
        out.push(a.switchKeys[i].language)
    return out
}

// The rows another script's layout shows: {"language": whose rows, or "";
// "switchTo": the switch key's next language, or "" for no key}.
// `fixed`: the settings' choice (no key); else the key's last tap
// (`chosen`), the last text's language (`remembered`), the first typing
// language. With no typing language the key goes through all the rows.
function keysShown(name, codes, fixed, chosen, remembered) {
    var all = keySets(name)
    if (all.indexOf(fixed) >= 0)
        return {"language": fixed, "switchTo": ""}
    var cycle = codes.length > 0 ? switchable(name, codes) : all
    var language = cycle.indexOf(chosen) >= 0 ? chosen
                 : codes.indexOf(remembered) >= 0 ? remembered
                 : codes.length > 0 ? codes[0]
                 : cycle.length > 0 ? cycle[0] : ""
    var at = cycle.indexOf(language)
    return {"language": language, "switchTo": cycle.length > 1 && at >= 0 ? cycle[(at + 1) % cycle.length] : ""}
}

// `language` if the arrangement called `name` has rows of its own for it, else "".
function variantOf(name, language) {
    var a = arrangements[name]
    return a && a.languages && a.languages[language] ? language : ""
}

// An arrangement of another script: its rows (or `variant`'s), the bottom
// row's extra key (`bottomSign`; none without one: Greek),
// the number row; `switchTo`: the language a key at the end of row 2 shows
// the keys of (ЙЦУКЕН with two of Russian, Ukrainian, Bulgarian), in place of a
// `switchSlot` key (ґ, then on г's long press);
// `narrowEnds`: Shift and Backspace at Jolla's narrow width (ru.qml);
// `symbolCaption`: the symbol key's label back to the letters (АБВ).
function other(a, variant, numberRow, switchTo) {
    var v = variant !== "" && a.languages ? a.languages[variant] : null
    var rows = v ? v.rows : a.rows
    var label = switchTo ? switchLabel(a, switchTo) : ""
    if (label !== "") {
        var keys = []
        for (var i = 0; i < rows[1].keys.length; ++i)
            if (!rows[1].keys[i].switchSlot)
                keys.push(rows[1].keys[i])
        keys.push({"c": label, "s": label, "switchTo": switchTo, "fit": true})
        rows = [rows[0], {"split": rows[1].split, "keys": keys}].concat(rows.slice(2))
    }
    var sign = v && v.bottomKey ? v.bottomKey : a.bottomKey
    var b = {"name": v && v.name ? v.name : a.name, "script": a.script, "rows": rows, "bottomSign": sign,
             "narrowEnds": a.narrowEnds === true,
             "symbolCaption": a.symbolCaption}
    return numberRow ? carry(b, withNumberRow(b)) : b
}

// `to` with the bottom-row fields of `from`.
function carry(from, to) {
    var fields = ["script", "bottomSign", "narrowEnds", "symbolCaption"]
    for (var i = 0; i < fields.length; ++i)
        if (from[fields[i]] !== undefined)
            to[fields[i]] = from[fields[i]]
    return to
}

// The arrangement called `name` (else QWERTY) with the layout's settings;
// `languageKeys`: "full", "single" (the Single key) or "";
// `lastRowLetter`: a typing language has a letter for the sticky key's place;
// `variant`: the typing language whose own rows to show (variantOf());
// `switchTo`: other(); `left`: the sticky key and the language keys on the left.
function get(name, numberRow, stickyOn, languageKeys, lastRowLetter, variant, switchTo, left) {
    var a = arrangements[name] || arrangements["qwerty"]
    if (!arrangements[name])
        name = "qwerty"
    if (scriptOf(name) !== "Latn")
        return other(a, variant || "", numberRow, switchTo || "")
    var full = languageKeys === "full", single = languageKeys === "single"
    a = full ? withLanguageKeys(a) : withoutLanguageKeys(name, a)
    if (full && stickyOn === false)
        a = withLanguageKeyInLastRow(a, lastRowLetter === true)
    if (single && stickyOn === false)
        a = withSingleKey(placeSticky(a))
    else
        a = stickyOn === false ? withoutSticky(a) : placeSticky(a)
    if (numberRow)
        a = withNumberRow(a)
    a = signsOnce(quotesTogether(marksLast(a)))
    if (stickyOn !== false && (full || single))
        a = stickyWithLetter(a, single ? 0 : 4)
    if (left === true)
        a = keysLeft(a)
    if (!numberRow)
        a.numpad = latinNumpad(a)
    return a
}

// Where a row of `count` keys splits in landscape: as many on each half, or
// one more where the arrangement's `split` has it (Jolla's keyboard gives
// all letters the fullest half's width).
function evenSplit(count, split) {
    var low = Math.floor(count / 2), high = Math.ceil(count / 2)
    return Math.abs(high - split) < Math.abs(low - split) ? high : low
}

// A digit's long-press menu and what goes behind its › ({a, more}; "" for
// other keys).
function digitMenu(c) {
    var m = KeyData.digitMenus[c]
    if (!m)
        return {"a": "", "more": ""}
    return {"a": m[0] + (m[1] !== "" ? more : ""), "more": m[1]}
}

// A numpad key's menus: the arrangement's own (`variant`'s rows' first), else the digit's.
function numpadMenu(arrangementKey, c, variant) {
    var own = (numpadMore[arrangementKey + "/" + variant] || numpadMore[arrangementKey] || {})[c]
    return own ? {"a": own, "more": ""} : digitMenu(c)
}

// The second symbol page's first row with the number row (11 for 11-key rows).
var freeRow = "¹ ² ³ ½ ¼ ¾ ± ≈ – … ≠"

function copyOf(k) {
    var copy = {}
    for (var p in k)
        copy[p] = k[p]
    return copy
}

function copyWithRows(a, rows) {
    var b = copyOf(a)
    b.rows = rows
    return b
}

// `a` with ! and ? at the end of the symbol view's second row: the signs
// after them (a language key's) go in front, each with its second-page sign.
function marksLast(a) {
    var keys = a.rows[1].keys
    var at = -1, i
    for (i = 0; i + 1 < keys.length; ++i)
        if (keys[i].y === "!" && keys[i + 1].y === "?")
            at = i
    if (at < 0 || at + 2 === keys.length)
        return a
    var tail = keys.slice(at + 2)
    for (i = 0; i < tail.length; ++i)
        if (!tail[i].y)
            return a
    var order = keys.slice(0, at).concat(tail, keys.slice(at, at + 2))
    var row = []
    for (i = 0; i < keys.length; ++i) {
        var copy = copyOf(keys[i])
        copy.y = order[i].y
        copy.y2 = order[i].y2
        row.push(copy)
    }
    var rows = a.rows.slice()
    rows[1] = {"split": a.rows[1].split, "keys": row}
    return copyWithRows(a, rows)
}

// The last row's signs on Jolla's page 1: by sign, as keepSigns moves signs
// off the keys they came with (an `added` key can hold one of these).
var jollaLastRow = "@&/\\';:"

// `a` (from marksLast) with " after ' and ; : ending the last row (in the
// sticky key's place, or of a language key's sign), and ÷ after *: the
// second row's " (a language key's) gives way to ÷. Page 2 stays in place.
function quotesTogether(a) {
    if (a.rows.length < 3)
        return a
    var mid = [], low = [], i
    for (i = 0; i < a.rows[1].keys.length; ++i)
        mid.push(a.rows[1].keys[i].y)
    for (i = 0; i < a.rows[2].keys.length; ++i)
        if (!a.rows[2].keys[i].sticky && a.rows[2].keys[i].y)
            low.push(a.rows[2].keys[i].y)
    if (low.length === a.rows[2].keys.length && jollaLastRow.indexOf(low[low.length - 1]) < 0)
        low.pop()   // a language key's sign gives way
    var quote = mid.indexOf("\""), star = mid.indexOf("*"), apostrophe = low.indexOf("'")
    if (quote < 0 || star < 0 || apostrophe < 0 || low.length + 1 !== a.rows[2].keys.length)
        return a
    mid.splice(quote, 1)
    mid.splice(mid.indexOf("*") + 1, 0, "\u00f7")
    low.splice(apostrophe + 1, 0, "\"")
    var rows = a.rows.slice(), signs = [mid, low]
    for (var r = 1; r <= 2; ++r) {
        var keys = []
        for (i = 0; i < a.rows[r].keys.length; ++i) {
            var copy = copyOf(a.rows[r].keys[i])
            copy.y = signs[r - 1][i]
            keys.push(copy)
        }
        rows[r] = {"split": a.rows[r].split, "keys": keys}
    }
    return copyWithRows(a, rows)
}

function unusedSign(seen) {
    for (var i = 0; i < KeyData.spareSigns.length; ++i)
        if (!seen[KeyData.spareSigns.charAt(i)])
            return KeyData.spareSigns.charAt(i)
    return ""
}

// `a` with each sign once on the symbol pages: the first page's before the
// second's, Jolla's keys before the ones we added; a sign shown already
// gives way to one the pages don't have at all, so no other key changes.
function signsOnce(a) {
    var seen = {}, present = {}, rows = [], added = [], r, i
    var numbers = a.numbers || []
    for (i = 0; i < numbers.length; ++i)
        seen[numbers[i].y] = present[numbers[i].y] = true
    for (r = 0; r < a.rows.length; ++r) {
        var keys = [], flags = []
        for (i = 0; i < a.rows[r].keys.length; ++i) {
            var k = a.rows[r].keys[i]
            keys.push(copyOf(k))
            flags.push(k.sticky === true || k.added === true || !k.y)
            present[k.y] = true
            if (k.y2)
                present[k.y2] = true
        }
        rows.push({"split": a.rows[r].split, "keys": keys})
        added.push(flags)
    }
    var passes = [[false, "y"], [true, "y"], [false, "y2"], [true, "y2"]]
    for (var p = 0; p < passes.length; ++p)
        for (r = 0; r < rows.length; ++r)
            for (i = 0; i < rows[r].keys.length; ++i) {
                if (added[r][i] !== passes[p][0])
                    continue
                var key = rows[r].keys[i], field = passes[p][1]
                if (!key[field] || seen[key[field]])
                    key[field] = unusedSign(present)
                seen[key[field]] = present[key[field]] = true
            }
    return copyWithRows(a, rows)
}

// The numpad of a Latin arrangement: the base `numpad`, and the signs of its
// first symbol page the base lacks (a language key's) at the start of rows
// 1-2 and before the 7, one more key wide (units); a row without one gets a
// spare sign.
function latinNumpad(a) {
    var base = numpad.rows.join("") + numpad.bottom, extra = [], seen = {}, r, i
    for (r = 0; r < a.rows.length; ++r)
        for (i = 0; i < a.rows[r].keys.length; ++i) {
            var k = a.rows[r].keys[i]
            if (k.y && base.indexOf(k.y) < 0 && extra.indexOf(k.y) < 0)
                extra.push(k.y)
            seen[k.y] = seen[k.y2] = true
        }
    if (extra.length === 0)
        return numpad
    var rows = numpad.rows.slice()
    for (r = 0; r < rows.length; ++r) {
        var sign = r < extra.length ? extra[r] : unusedSign(seen)
        seen[sign] = true
        var at = r === rows.length - 1 ? rows[r].indexOf("7") : 0   // the last row starts with @ &
        rows[r] = rows[r].slice(0, at) + sign + rows[r].slice(at)
    }
    return {"rows": rows, "bottom": numpad.bottom, "units": numpad.units + 1}
}

// `a` with a number row: the first symbol page's digits, in every view;
// the second page's first row moves to the first page, freeRow takes its place.
function withNumberRow(a) {
    var digits = a.rows[0].keys
    var numbers = []
    for (var i = 0; i < digits.length; ++i) {
        var n = {"c": digits[i].y, "s": digits[i].y, "y": digits[i].y, "y2": digits[i].y}
        if (digits[i].slot === 0) {
            n.slot = 3   // above the top row's language key: one too
            n.fb = digits[i].y
        }
        numbers.push(n)
    }
    var free = freeRow.split(" ")
    var rows = []
    for (var r = 0; r < a.rows.length; ++r) {
        var keys = []
        for (i = 0; i < a.rows[r].keys.length; ++i) {
            var k = a.rows[r].keys[i]
            var copy = {}
            for (var p in k)
                copy[p] = k[p]
            if (r === 0) {
                copy.y = k.y2
                copy.y2 = free[i] || ""
            }
            keys.push(copy)
        }
        rows.push({"split": a.rows[r].split, "keys": keys})
    }
    return {"name": a.name, "numbers": numbers, "rows": rows}
}

// The arrows of the long-press menus (LongPressMenu.qml).
var more = "\u22ef"   // ⋯, drawn as ›
var back = "\u22ee"   // ⋮, drawn as ‹ (with a key's other letters)

// A key's long-press menus for the typing languages' `letters`: {a, A,
// more, moreShifted}; the other letters go behind `more`. `letters` null:
// all in the menu.
function accentMenus(a, A, letters, plain) {
    // Vietnamese's only for a typing language that writes them: with ơ, O's
    // letters are wider than the screen.
    var written = function(accents) {
        return accents.split("").filter(function(c) {
            var lower = c.toLowerCase()
            return (lower !== "ơ" && lower !== "ư") || (letters !== null && letters.indexOf(lower) >= 0)
        }).join("")
    }
    a = written(a)
    A = written(A)
    if (letters === null)
        return {"a": a, "A": A, "more": "", "moreShifted": ""}
    var own = plain ? plain.toLowerCase() : ""
    var split = function(accents) {
        var keep = "", rest = ""
        for (var i = 0; i < accents.length; ++i) {
            var c = accents.charAt(i), lower = c.toLowerCase()
            // L's · (Catalan l·l) only for a typing language that writes it
            if (c === "·" && own === "l" && letters.indexOf(c) < 0)
                continue
            if (lower === c.toUpperCase() || (lower >= "a" && lower <= "z") || lower === own
                    || letters.indexOf(lower) >= 0)
                keep += c   // a sign, the plain letter or a typing language's letter
            else
                rest += c
        }
        return {"keep": keep, "rest": rest}
    }
    var s = split(a), S = split(A)
    if (s.rest === "")
        return {"a": s.keep, "A": S.keep, "more": "", "moreShifted": ""}
    return {"a": s.keep + more, "A": S.keep + more, "more": s.rest, "moreShifted": S.rest}
}
