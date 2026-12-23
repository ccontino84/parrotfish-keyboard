.pragma library
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Which handler serves the field (the layout's `handler`), from `f`:
// own (the layout's, or none), plain (the layout's plainHandler, or
// none), paste (Jolla's paste handler); freeText: the field's content
// type is free text; password: hidden, or shown since; prediction: the
// field allows it; off: the own one's language is off (Chinese);
// ownWithoutPrediction: the own one composes (Chinese), with or without
// prediction, except where only Latin belongs (latinOnly()).
function choose(f) {
    if (!f.own)
        return f.paste
    var ownServes = !f.off && (f.ownWithoutPrediction ? !f.latinOnly : f.prediction)
    if (f.freeText && !f.password && ownServes)
        return f.own
    return f.plain ? f.plain : f.paste
}

// Whether only Latin letters belong in a free-text field: sensitive data,
// Latin-only, e-mail or URL hints, a user name (no prediction, no automatic
// capitals). `hints`: maliit's input method hints (Qt::InputMethodHints),
// -1 if the app sends none.
function latinOnly(hints) {
    if (hints < 0)
        return false
    return (hints & (0x2 | 0x200000 | 0x400000 | 0x800000)) !== 0
            || ((hints & 0x40) !== 0 && (hints & 0x4) !== 0)
}

// Whether swipe typing belongs in a field the plain handler serves (search
// fields, address bars): free text or URL, not hidden, sensitive, e-mail or
// digits. `contentType`: Maliit's (0 free text, 4 URL); `hints` as above.
function swipeAllowed(contentType, hints, password) {
    if (password || (contentType !== 0 && contentType !== 4))
        return false
    return hints < 0 || (hints & (0x1 | 0x2 | 0x10000 | 0x20000 | 0x100000 | 0x200000)) === 0
}
