.pragma library
// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: Oleksii Serdiuk
// SPDX-FileCopyrightText: 2013 Kamen Bundev, Vladislav Evgeniev
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND BSD-2-Clause AND LGPL-2.1-or-later
//
// The key arrangements of the Parrotfish layout, as data (arrangements.js
// adds the layout's settings). "split" is the child index where a split
// row's right half starts (row 3 counts Shift).
// Keys: c caption, s shifted, y and y2 the two symbol pages, a and A
// accents (not "as": a keyword for Qt 5.6's QML), fit = shrink the caption,
// sticky = the sticky key (stickySigns), slot = a language key's index in
// the language's letters.
//
// From en.qml (QWERTY), de.qml (QWERTZ) and fr.qml (AZERTY) of
// jolla-keyboard 0.10.4 (Jolla Ltd., BSD-3-Clause, notice below); ЙЦУКЕН
// from ru.qml (Jolla Ltd., as on Sailfish OS 5.1) and uk.qml (Oleksii Serdiuk
// and Jolla Ltd., notice below), ЯВЕРТЪ from bg.qml (Kamen Bundev and
// Vladislav Evgeniev, notice below), Greek from el.qml (Jolla Ltd.). Changes:
// QWERTY: a full-width apostrophe key (the sticky key) ends the middle row,
// whose symbol view is it.qml's with en.qml's `; M's second-page ~ is ×.
// AZERTY: the apostrophe (the sticky key) takes ç's place after N, ç goes to
// C's long press; ' on B and " on C's second page (÷ dropped). All Latin:
// more accents, from Jolla's da/fr/pt/ro and pl/cs/sl layouts, Vietnamese's
// ơ and ư, Catalan's · on L. ЙЦУКЕН: the sticky key in place of the bottom row's - (ru) or '
// (uk), the other language's letters on long press (ы: і, і: ы; э є, ъ ї,
// г ґ, е ё; и ѝ), a key switching between the languages (a 12th in row 2; ґ
// then on г's long press); ЯВЕРТЪ as its Bulgarian rows, ѝ also on и's
// long press, Ь on ь's; the Serbian rows ЉЊЕРТЗ are not Jolla's.
// Greek: ; types ; also shifted (: on its long press, with ' and ·).

/*
 * Copyright (C) 2012-2016 Jolla ltd and/or its subsidiary(-ies). All rights reserved.
 *
 * Contact: Pekka Vuorela <pekka.vuorela@jollamobile.com>
 *
 * Redistribution and use in source and binary forms, with or without modification,
 * are permitted provided that the following conditions are met:
 *
 * Redistributions of source code must retain the above copyright notice, this list
 * of conditions and the following disclaimer.
 * Redistributions in binary form must reproduce the above copyright notice, this list
 * of conditions and the following disclaimer in the documentation and/or other materials
 * provided with the distribution.
 * Neither the name of Jolla Ltd nor the names of its contributors may be
 * used to endorse or promote products derived from this software without specific
 * prior written permission.
 *
 * THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY
 * EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF
 * MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL
 * THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
 * EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
 * SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION)
 * HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
 * OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
 * SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 *
 */


/*
 * Copyright (c) 2013 – 2015, Oleksii Serdiuk
 * Copyright (c) 2013 – 2022, Jolla Ltd.
 * All rights reserved.
 *
 * Contact: Pekka Vuorela <pekka.vuorela@jolla.com>
 * Contact: Oleksii Serdiuk <contacts[at]oleksii[dot]name>
 *
 *  Redistribution and use in source and binary forms, with or without
 *  modification, are permitted provided that the following conditions are met:
 *     * Redistributions of source code must retain the above copyright
 *       notice, this list of conditions and the following disclaimer.
 *     * Redistributions in binary form must reproduce the above copyright
 *       notice, this list of conditions and the following disclaimer in the
 *       documentation and/or other materials provided with the distribution.
 *     * Neither the name of the Jolla Ltd. nor the
 *       names of its contributors may be used to endorse or promote products
 *       derived from this software without specific prior written permission.
 *
 * THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
 * ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
 * WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
 * DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR
 * ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
 * (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
 * LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
 * ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
 * (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
 * SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 *
 */


/*
 * Copyright (c) 2013, Kamen Bundev, Vladislav Evgeniev
 *
 * Redistribution and use in source and binary forms, with or without
 * modification, are permitted provided that the following conditions are met:
 *
 * 1. Redistributions of source code must retain the above copyright notice, this
 *    list of conditions and the following disclaimer.
 * 2. Redistributions in binary form must reproduce the above copyright notice,
 *    this list of conditions and the following disclaimer in the documentation
 *    and/or other materials provided with the distribution.
 *
 * THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
 * ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
 * WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
 * DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR
 * ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
 * (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
 * LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
 * ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
 * (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
 * SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */


var arrangements = {
    // noSticky: the signs without the sticky key (withoutSticky), as on en.qml.
    "qwerty": { "name": "QWERTY", "noSticky": {"k": ["!", "¡"], "l": ["?", "¿"], "m": [":", "~"]},
                "slots": [{"row": 0, "y": "%", "y2": "‰"}, {"row": 1, "y": "?", "y2": "¿"},
                          {"row": 1, "y": "\"", "y2": "·"}], "rows": [
        { "split": 5, "keys": [
            {"c": "q", "s": "Q", "y": "1", "y2": "€"},
            {"c": "w", "s": "W", "y": "2", "y2": "£"},
            {"c": "e", "s": "E", "y": "3", "y2": "$", "a": "èeéêë€ęě", "A": "ÈEÉÊË€ĘĚ"},
            {"c": "r", "s": "R", "y": "4", "y2": "¥", "a": "rř", "A": "RŘ"},
            {"c": "t", "s": "T", "y": "5", "y2": "₹", "a": "tþțť", "A": "TÞȚŤ"},
            {"c": "y", "s": "Y", "y": "6", "y2": "%", "a": "ýy¥", "A": "ÝY¥"},
            {"c": "u", "s": "U", "y": "7", "y2": "<", "a": "űûùuúüůư", "A": "ŰÛÙUÚÜŮƯ"},
            {"c": "i", "s": "I", "y": "8", "y2": ">", "a": "îïìií", "A": "ÎÏÌIÍ"},
            {"c": "o", "s": "O", "y": "9", "y2": "[", "a": "őøöôòoóõœơ", "A": "ŐØÖÔÒOÓÕŒƠ"},
            {"c": "p", "s": "P", "y": "0", "y2": "]"}
        ] },
        { "split": 5, "keys": [
            {"c": "a", "s": "A", "y": "*", "y2": "`", "a": "aäàâáãåæăą", "A": "AÄÀÂÁÃÅÆĂĄ"},
            {"c": "s", "s": "S", "y": "#", "y2": "^", "a": "sßș$śš", "A": "SẞȘ$ŚŠ"},
            {"c": "d", "s": "D", "y": "+", "y2": "|", "a": "dðďđ", "A": "DÐĎĐ"},
            {"c": "f", "s": "F", "y": "-", "y2": "_"},
            {"c": "g", "s": "G", "y": "=", "y2": "§"},
            {"c": "h", "s": "H", "y": "(", "y2": "{"},
            {"c": "j", "s": "J", "y": ")", "y2": "}"},
            {"c": "k", "s": "K", "y": "~", "y2": "°"},
            {"c": "l", "s": "L", "y": "!", "y2": "¡", "a": "lł·", "A": "LŁ·"},
            {"c": "'", "s": "'", "y": "?", "y2": "¿", "sticky": true}
        ] },
        { "split": 5, "keys": [
            {"c": "z", "s": "Z", "y": "@", "y2": "«", "a": "zżźž", "A": "ZŻŹŽ"},
            {"c": "x", "s": "X", "y": "&", "y2": "»"},
            {"c": "c", "s": "C", "y": "/", "y2": "\"", "a": "cçćč", "A": "CÇĆČ"},
            {"c": "v", "s": "V", "y": "\\", "y2": "“"},
            {"c": "b", "s": "B", "y": "'", "y2": "”"},
            {"c": "n", "s": "N", "y": ";", "y2": "„", "a": "nñńň", "A": "NÑŃŇ"},
            {"c": "m", "s": "M", "y": ":", "y2": "×"}
        ] }
    ] },
    "qwertz": { "name": "QWERTZ", "stickyInLastRow": true, "rows": [
        { "split": 5, "keys": [
            {"c": "q", "s": "Q", "y": "1", "y2": "€"},
            {"c": "w", "s": "W", "y": "2", "y2": "£"},
            {"c": "e", "s": "E", "y": "3", "y2": "$", "a": "èeéëê€ęě", "A": "ÈEÉËÊ€ĘĚ"},
            {"c": "r", "s": "R", "y": "4", "y2": "¥", "a": "rř", "A": "RŘ"},
            {"c": "t", "s": "T", "y": "5", "y2": "₹", "a": "tțť", "A": "TȚŤ"},
            {"c": "z", "s": "Z", "y": "6", "y2": "¤", "a": "zżźž", "A": "ZŻŹŽ"},
            {"c": "u", "s": "U", "y": "7", "y2": "<", "a": "üùuúûůư", "A": "ÜÙUÚÛŮƯ"},
            {"c": "i", "s": "I", "y": "8", "y2": ">", "a": "îïiìí", "A": "ÎÏIÌÍ"},
            {"c": "o", "s": "O", "y": "9", "y2": "[", "a": "öòóôõoøœơ", "A": "ÖÒÓÔÕOØŒƠ"},
            {"c": "p", "s": "P", "y": "0", "y2": "]"},
            {"c": "ü", "s": "Ü", "y": "%", "y2": "‰", "fit": true, "slot": 0}
        ] },
        { "split": 5, "keys": [
            {"c": "a", "s": "A", "y": "*", "y2": "`", "a": "aäàáãâåæăą", "A": "AÄÀÁÃÂÅÆĂĄ"},
            {"c": "s", "s": "S", "y": "#", "y2": "^", "a": "sßşș$śš", "A": "SẞŞȘ$ŚŠ"},
            {"c": "d", "s": "D", "y": "+", "y2": "|", "a": "dðďđ", "A": "DÐĎĐ"},
            {"c": "f", "s": "F", "y": "-", "y2": "_"},
            {"c": "g", "s": "G", "y": "=", "y2": "§", "a": "gğ", "A": "GĞ"},
            {"c": "h", "s": "H", "y": "(", "y2": "{"},
            {"c": "j", "s": "J", "y": ")", "y2": "}"},
            {"c": "k", "s": "K", "y": "\"", "y2": "°"},
            {"c": "l", "s": "L", "y": "~", "y2": "·", "a": "lł·", "A": "LŁ·"},
            {"c": "ö", "s": "Ö", "y": "!", "y2": "¡", "fit": true, "slot": 1},
            {"c": "ä", "s": "Ä", "y": "?", "y2": "¿", "fit": true, "slot": 2}
        ] },
        { "split": 5, "keys": [
            {"c": "y", "s": "Y", "y": "@", "y2": "«", "a": "ýy¥", "A": "ÝY¥"},
            {"c": "x", "s": "X", "y": "&", "y2": "»"},
            {"c": "c", "s": "C", "y": "/", "y2": "÷", "a": "cçćč", "A": "CÇĆČ"},
            {"c": "v", "s": "V", "y": "\\", "y2": "“"},
            {"c": "b", "s": "B", "y": "'", "y2": "”"},
            {"c": "n", "s": "N", "y": ";", "y2": "„", "a": "nñńň", "A": "NÑŃŇ"},
            {"c": "m", "s": "M", "y": ":", "y2": "×"}
        ] }
    ] },
    // noStickyKey: without the sticky key, Jolla's key in its place (fr.qml's ç).
    "azerty": { "name": "AZERTY", "noStickyKey": {"c": "ç", "s": "Ç"},
                "slots": [{"row": 0, "y": "%", "y2": "‰"}, {"row": 1, "y": "\"", "y2": "·"},
                          {"row": 2, "y": "…", "y2": "–"}], "rows": [
        { "split": 5, "keys": [
            {"c": "a", "s": "A", "y": "1", "y2": "€", "a": "aâàæäáãåăą", "A": "AÂÀÆÄÁÃÅĂĄ"},
            {"c": "z", "s": "Z", "y": "2", "y2": "£", "a": "zżźž", "A": "ZŻŹŽ"},
            {"c": "e", "s": "E", "y": "3", "y2": "$", "a": "èeéêëęě", "A": "ÈEÉÊËĘĚ"},
            {"c": "r", "s": "R", "y": "4", "y2": "¥", "a": "rř", "A": "RŘ"},
            {"c": "t", "s": "T", "y": "5", "y2": "₹", "a": "tþțť", "A": "TÞȚŤ"},
            {"c": "y", "s": "Y", "y": "6", "y2": "%", "a": "ýy¥", "A": "ÝY¥"},
            {"c": "u", "s": "U", "y": "7", "y2": "<", "a": "üûuùúůư", "A": "ÜÛUÙÚŮƯ"},
            {"c": "i", "s": "I", "y": "8", "y2": ">", "a": "íìîiï", "A": "ÍÌÎIÏ"},
            {"c": "o", "s": "O", "y": "9", "y2": "[", "a": "øöòóôoœõơ", "A": "ØÖÒÓÔOŒÕƠ"},
            {"c": "p", "s": "P", "y": "0", "y2": "]"}
        ] },
        { "split": 5, "keys": [
            {"c": "q", "s": "Q", "y": "*", "y2": "`"},
            {"c": "s", "s": "S", "y": "#", "y2": "^", "a": "sșśš", "A": "SȘŚŠ"},
            {"c": "d", "s": "D", "y": "+", "y2": "|", "a": "dðďđ", "A": "DÐĎĐ"},
            {"c": "f", "s": "F", "y": "-", "y2": "_"},
            {"c": "g", "s": "G", "y": "=", "y2": "§"},
            {"c": "h", "s": "H", "y": "(", "y2": "{"},
            {"c": "j", "s": "J", "y": ")", "y2": "}"},
            {"c": "k", "s": "K", "y": "~", "y2": "°"},
            {"c": "l", "s": "L", "y": "!", "y2": "¡", "a": "lł·", "A": "LŁ·"},
            {"c": "m", "s": "M", "y": "?", "y2": "¿"}
        ] },
        { "split": 5, "keys": [
            {"c": "w", "s": "W", "y": "@", "y2": "«"},
            {"c": "x", "s": "X", "y": "&", "y2": "»"},
            {"c": "c", "s": "C", "y": "/", "y2": "\"", "a": "cçćč", "A": "CÇĆČ"},
            {"c": "v", "s": "V", "y": "\\", "y2": "“"},
            {"c": "b", "s": "B", "y": "'", "y2": "”"},
            {"c": "n", "s": "N", "y": ";", "y2": "„", "a": "nñńň", "A": "NÑŃŇ"},
            {"c": "'", "s": "'", "y": ":", "y2": "‰", "sticky": true}
        ] }
    ] },
    // Other scripts: Jolla's rows as they are, with the bottom row's extra
    // key (`bottomKey`; not a sticky key: ' is part of Ukrainian words).
    // `languages`: the rows (and name) of the typing
    // language's own layout (uk.qml, bg.qml; sr: ours); `switchKeys`: the languages the
    // switch key cycles through, in order, with its label for each (other()).
    "jcuken": { "name": "ЙЦУКЕН", "script": "Cyrl", "bottomKey": "-", "narrowEnds": true, "symbolCaption": "АБВ",
                "switchKeys": [{"language": "ru", "label": "РУС"}, {"language": "uk", "label": "УКР"},
                               {"language": "bg", "label": "БЪЛ"}, {"language": "sr", "label": "СРП"}], "rows": [
        { "split": 6, "keys": [
            {"c": "й", "s": "Й", "y": "1", "y2": "€"},
            {"c": "ц", "s": "Ц", "y": "2", "y2": "£"},
            {"c": "у", "s": "У", "y": "3", "y2": "$", "a": "уў", "A": "УЎ"},
            {"c": "к", "s": "К", "y": "4", "y2": "¥"},
            {"c": "е", "s": "Е", "y": "5", "y2": "₹", "a": "ёе€", "A": "ЁЕ€"},
            {"c": "н", "s": "Н", "y": "6", "y2": "₽"},
            {"c": "г", "s": "Г", "y": "7", "y2": "<", "a": "гґ", "A": "ГҐ"},
            {"c": "ш", "s": "Ш", "y": "8", "y2": ">"},
            {"c": "щ", "s": "Щ", "y": "9", "y2": "["},
            {"c": "з", "s": "З", "y": "0", "y2": "]"},
            {"c": "х", "s": "Х", "y": "№", "y2": "¢"},
            {"c": "ъ", "s": "Ъ", "y": "%", "y2": "‰", "a": "ъї", "A": "ЪЇ", "fit": true}
        ] },
        { "split": 5, "keys": [
            {"c": "ф", "s": "Ф", "y": "*", "y2": "`"},
            {"c": "ы", "s": "Ы", "y": "#", "y2": "√", "a": "ыі", "A": "ЫІ"},
            {"c": "в", "s": "В", "y": "+", "y2": "±"},
            {"c": "а", "s": "А", "y": "×", "y2": "_"},
            {"c": "п", "s": "П", "y": "=", "y2": "≈"},
            {"c": "р", "s": "Р", "y": "(", "y2": "{"},
            {"c": "о", "s": "О", "y": ")", "y2": "}"},
            {"c": "л", "s": "Л", "y": "\"", "y2": "°"},
            {"c": "д", "s": "Д", "y": "~", "y2": "·"},
            {"c": "ж", "s": "Ж", "y": "!", "y2": "¡"},
            {"c": "э", "s": "Э", "y": "?", "y2": "¿", "a": "эє", "A": "ЭЄ"}
        ] },
        { "split": 6, "keys": [
            {"c": "я", "s": "Я", "y": "@", "y2": "«"},
            {"c": "ч", "s": "Ч", "y": "&", "y2": "»"},
            {"c": "с", "s": "С", "y": "/", "y2": "÷"},
            {"c": "м", "s": "М", "y": "\\", "y2": "“"},
            {"c": "и", "s": "И", "y": "'", "y2": "”", "a": "иѝ", "A": "ИЍ"},
            {"c": "т", "s": "Т", "y": ";", "y2": "„"},
            {"c": "ь", "s": "Ь", "y": ":", "y2": "©"},
            {"c": "б", "s": "Б", "y": "^", "y2": "®"},
            {"c": "ю", "s": "Ю", "y": "|", "y2": "§"}
        ] }
    ], "languages": { "uk": { "bottomKey": "'", "rows": [
        { "split": 6, "keys": [
            {"c": "й", "s": "Й", "y": "1", "y2": "€"},
            {"c": "ц", "s": "Ц", "y": "2", "y2": "£"},
            {"c": "у", "s": "У", "y": "3", "y2": "$"},
            {"c": "к", "s": "К", "y": "4", "y2": "¥"},
            {"c": "е", "s": "Е", "y": "5", "y2": "₹", "a": "её", "A": "ЕЁ"},
            {"c": "н", "s": "Н", "y": "6", "y2": "₴"},
            {"c": "г", "s": "Г", "y": "7", "y2": "<", "a": "гґ₴", "A": "ГҐ₴"},
            {"c": "ш", "s": "Ш", "y": "8", "y2": ">"},
            {"c": "щ", "s": "Щ", "y": "9", "y2": "["},
            {"c": "з", "s": "З", "y": "0", "y2": "]"},
            {"c": "х", "s": "Х", "y": "№", "y2": "¢"},
            {"c": "ї", "s": "Ї", "y": "%", "y2": "‰", "a": "їъ", "A": "ЇЪ", "fit": true}
        ] },
        { "split": 6, "keys": [
            {"c": "ф", "s": "Ф", "y": "*", "y2": "`"},
            {"c": "і", "s": "І", "y": "#", "y2": "√", "a": "іы", "A": "ІЫ"},
            {"c": "в", "s": "В", "y": "+", "y2": "±"},
            {"c": "а", "s": "А", "y": "×", "y2": "_"},
            {"c": "п", "s": "П", "y": "=", "y2": "≈"},
            {"c": "р", "s": "Р", "y": "(", "y2": "{"},
            {"c": "о", "s": "О", "y": ")", "y2": "}"},
            {"c": "л", "s": "Л", "y": "\"", "y2": "°"},
            {"c": "д", "s": "Д", "y": "~", "y2": "·"},
            {"c": "ж", "s": "Ж", "y": "²", "y2": "³"},
            {"c": "є", "s": "Є", "y": "!", "y2": "¡", "a": "єэ", "A": "ЄЭ"},
            {"c": "ґ", "s": "Ґ", "y": "?", "y2": "¿", "switchSlot": true}
        ] },
        { "split": 6, "keys": [
            {"c": "я", "s": "Я", "y": "@", "y2": "«"},
            {"c": "ч", "s": "Ч", "y": "&", "y2": "»"},
            {"c": "с", "s": "С", "y": "/", "y2": "÷"},
            {"c": "м", "s": "М", "y": "\\", "y2": "“"},
            {"c": "и", "s": "И", "y": "-", "y2": "”"},
            {"c": "т", "s": "Т", "y": ";", "y2": "„"},
            {"c": "ь", "s": "Ь", "y": ":", "y2": "©"},
            {"c": "б", "s": "Б", "y": "^", "y2": "®"},
            {"c": "ю", "s": "Ю", "y": "|", "y2": "§"}
        ] }
    ] },
    // Bulgarian phonetic (bg.qml): Shift on ь types ѝ.
    "bg": { "name": "ЯВЕРТЪ", "rows": [
        { "split": 5, "keys": [
            {"c": "я", "s": "Я", "y": "1", "y2": "€"},
            {"c": "в", "s": "В", "y": "2", "y2": "£"},
            {"c": "е", "s": "Е", "y": "3", "y2": "$"},
            {"c": "р", "s": "Р", "y": "4", "y2": "¥"},
            {"c": "т", "s": "Т", "y": "5", "y2": "₹"},
            {"c": "ъ", "s": "Ъ", "y": "6", "y2": "¤"},
            {"c": "у", "s": "У", "y": "7", "y2": "<"},
            {"c": "и", "s": "И", "y": "8", "y2": ">", "a": "иѝ", "A": "ИЍ"},
            {"c": "о", "s": "О", "y": "9", "y2": "["},
            {"c": "п", "s": "П", "y": "0", "y2": "]"},
            {"c": "ч", "s": "Ч", "y": "%", "y2": "‰", "fit": true}
        ] },
        { "split": 5, "keys": [
            {"c": "а", "s": "А", "y": "*", "y2": "`"},
            {"c": "с", "s": "С", "y": "#", "y2": "^"},
            {"c": "д", "s": "Д", "y": "+", "y2": "|"},
            {"c": "ф", "s": "Ф", "y": "×", "y2": "_"},
            {"c": "г", "s": "Г", "y": "=", "y2": "§"},
            {"c": "х", "s": "Х", "y": "(", "y2": "{"},
            {"c": "й", "s": "Й", "y": ")", "y2": "}"},
            {"c": "к", "s": "К", "y": "\"", "y2": "°"},
            {"c": "л", "s": "Л", "y": "~", "y2": "·"},
            {"c": "ш", "s": "Ш", "y": "!", "y2": "¡"},
            {"c": "щ", "s": "Щ", "y": "?", "y2": "¿"}
        ] },
        { "split": 5, "keys": [
            {"c": "з", "s": "З", "y": "@", "y2": "«"},
            {"c": "ь", "s": "ѝ", "y": "&", "y2": "»", "a": "ьѝ", "A": "ѝЬ"},
            {"c": "ц", "s": "Ц", "y": "/", "y2": "÷"},
            {"c": "ж", "s": "Ж", "y": "\\", "y2": "“"},
            {"c": "б", "s": "Б", "y": "'", "y2": "”"},
            {"c": "н", "s": "Н", "y": ";", "y2": "„"},
            {"c": "м", "s": "М", "y": ":", "y2": "√"},
            {"c": "ю", "s": "Ю", "y": "≈", "y2": "±"}
        ] }
    ] },
    // Serbian: the order of its PC keyboard (signs as on ЯВЕРТЪ).
    "sr": { "name": "ЉЊЕРТЗ", "rows": [
        { "split": 5, "keys": [
            {"c": "љ", "s": "Љ", "y": "1", "y2": "€"},
            {"c": "њ", "s": "Њ", "y": "2", "y2": "£"},
            {"c": "е", "s": "Е", "y": "3", "y2": "$"},
            {"c": "р", "s": "Р", "y": "4", "y2": "¥"},
            {"c": "т", "s": "Т", "y": "5", "y2": "₹"},
            {"c": "з", "s": "З", "y": "6", "y2": "¤"},
            {"c": "у", "s": "У", "y": "7", "y2": "<"},
            {"c": "и", "s": "И", "y": "8", "y2": ">"},
            {"c": "о", "s": "О", "y": "9", "y2": "["},
            {"c": "п", "s": "П", "y": "0", "y2": "]"},
            {"c": "ш", "s": "Ш", "y": "%", "y2": "‰", "fit": true}
        ] },
        { "split": 5, "keys": [
            {"c": "а", "s": "А", "y": "*", "y2": "`"},
            {"c": "с", "s": "С", "y": "#", "y2": "^"},
            {"c": "д", "s": "Д", "y": "+", "y2": "|"},
            {"c": "ф", "s": "Ф", "y": "×", "y2": "_"},
            {"c": "г", "s": "Г", "y": "=", "y2": "§"},
            {"c": "х", "s": "Х", "y": "(", "y2": "{"},
            {"c": "ј", "s": "Ј", "y": ")", "y2": "}"},
            {"c": "к", "s": "К", "y": "\"", "y2": "°"},
            {"c": "л", "s": "Л", "y": "~", "y2": "·"},
            {"c": "ч", "s": "Ч", "y": "!", "y2": "¡"},
            {"c": "ћ", "s": "Ћ", "y": "?", "y2": "¿"}
        ] },
        { "split": 5, "keys": [
            {"c": "џ", "s": "Џ", "y": "@", "y2": "«"},
            {"c": "ц", "s": "Ц", "y": "&", "y2": "»"},
            {"c": "в", "s": "В", "y": "/", "y2": "÷"},
            {"c": "б", "s": "Б", "y": "\\", "y2": "“"},
            {"c": "н", "s": "Н", "y": "'", "y2": "”"},
            {"c": "м", "s": "М", "y": ";", "y2": "„"},
            {"c": "ђ", "s": "Ђ", "y": ":", "y2": "√"},
            {"c": "ж", "s": "Ж", "y": "≈", "y2": "±"}
        ] }
    ] } } },
    // d, D: the letter after Jolla's tonos dead key (`dead`).
    "greek": { "name": "Ελληνικά", "script": "Grek", "symbolCaption": "ΑΒΓ", "rows": [
        { "split": 5, "keys": [
            {"c": ";", "s": ";", "y": "1", "y2": "€", "a": ";'·:", "A": ";'·:"},
            {"c": "ς", "s": "ς", "y": "2", "y2": "£"},
            {"c": "ε", "s": "Ε", "y": "3", "y2": "$", "a": "έε€", "A": "ΈΕ€", "d": "΄έ", "D": "΄Έ"},
            {"c": "ρ", "s": "Ρ", "y": "4", "y2": "¥"},
            {"c": "τ", "s": "Τ", "y": "5", "y2": "₹"},
            {"c": "υ", "s": "Υ", "y": "6", "y2": "%", "a": "ύυϋΰ", "A": "ΎΥΫ", "d": "΄ύ", "D": "΄Ύ"},
            {"c": "θ", "s": "Θ", "y": "7", "y2": "<"},
            {"c": "ι", "s": "Ι", "y": "8", "y2": ">", "a": "ίιϊΐ", "A": "ΊΙΪ", "d": "΄ί", "D": "΄Ί"},
            {"c": "ο", "s": "Ο", "y": "9", "y2": "[", "a": "όο", "A": "ΌΟ", "d": "΄ό", "D": "΄Ό"},
            {"c": "π", "s": "Π", "y": "0", "y2": "]"}
        ] },
        { "split": 5, "keys": [
            {"c": "α", "s": "Α", "y": "*", "y2": "`", "a": "αά", "A": "ΑΆ", "d": "΄ά", "D": "΄Ά"},
            {"c": "σ", "s": "Σ", "y": "#", "y2": "^"},
            {"c": "δ", "s": "Δ", "y": "+", "y2": "|"},
            {"c": "φ", "s": "Φ", "y": "-", "y2": "_"},
            {"c": "γ", "s": "Γ", "y": "=", "y2": "§"},
            {"c": "η", "s": "Η", "y": "(", "y2": "{", "a": "ηή", "A": "ΗΉ", "d": "΄ή", "D": "΄Ή"},
            {"c": "ξ", "s": "Ξ", "y": ")", "y2": "}"},
            {"c": "κ", "s": "Κ", "y": "!", "y2": "¡"},
            {"c": "λ", "s": "Λ", "y": "?", "y2": "¿"},
            {"c": "΄", "s": "΄", "dead": true}
        ] },
        { "split": 5, "keys": [
            {"c": "ζ", "s": "Ζ", "y": "@", "y2": "«"},
            {"c": "χ", "s": "Χ", "y": "&", "y2": "»"},
            {"c": "ψ", "s": "Ψ", "y": "/", "y2": "\""},
            {"c": "ω", "s": "Ω", "y": "\\", "y2": "“", "a": "ωώ", "A": "ΩΏ", "d": "΄ώ", "D": "΄Ώ"},
            {"c": "β", "s": "Β", "y": "'", "y2": "”"},
            {"c": "ν", "s": "Ν", "y": ";", "y2": "„"},
            {"c": "μ", "s": "Μ", "y": ":", "y2": "~"}
        ] }
    ] }
}

// Pinyin's Chinese signs on QWERTY's keys (arrangements.js), on the second
// symbol page in place of [ ] { } « » „ ¡ ¿ (“ ” ¥ are there).
var pinyinSigns = {"o": "【", "p": "】", "h": "（", "j": "）", "z": "《", "x": "》",
                   "k": "‘", "l": "’", "n": "——"}

// The digits' long press (number row and numpad): the digit, its
// superscript and 1/n; Unicode's other fractions with that denominator behind ›.
var digitMenus = {"1": ["1\u00b9", ""], "2": ["2\u00b2\u00bd", ""], "3": ["3\u00b3\u2153", "\u2154"],
                  "4": ["4\u2074\u00bc", "\u00be"], "5": ["5\u2075\u2155", "\u2156\u2157\u2158"],
                  "6": ["6\u2076\u2159", "\u215a"], "7": ["7\u2077\u2150", ""],
                  "8": ["8\u2078\u215b", "\u215c\u215d\u215e"], "9": ["9\u2079\u2151", ""],
                  "0": ["0\u2070\u2152", ""]}

// The symbol view's first page with the numpad: rows 1-2 nine keys (the
// ends padded to the edges), row 3 seven between 1/2 and Backspace, the
// digits next to Backspace; `bottom`, after the spacebar, puts 0 under 8.
// Jolla's signs keep their row where they can. `units`: keys across.
var numpad = {"rows": ["()~;:123!", "*#+-=456?", "@&/\\789"], "bottom": "'0", "units": 10}

// Signs of an arrangement's 123 page (or of its rows for a language,
// "jcuken/bg") the numpad has no key for: on the long press of a numpad
// key (key: its menu, the key's own sign first).
var numpadMore = {
    "jcuken": {"#": "#\u2116", "*": "*\u00d7", "+": "+%", "~": "~^", "\\": "\\|", "'": "'\""},
    "jcuken/bg": {"*": "*\u00d7", "+": "+%", "=": "=\u2248", "'": "'\""},
    "jcuken/sr": {"*": "*\u00d7", "+": "+%", "=": "=\u2248", "'": "'\""}
}

// A key whose sign is shown already shows the first of these not on the
// symbol pages yet.
var spareSigns = "%\"\u2026\u2030\u00b7\u2013~\u00a4\u00f7\u00d7\u00b0\u00b9\u00b2\u00b3\u00bd\u00bc\u00be\u00b1\u2248\u2260\u00a2\u00a9\u00ae\u00b6\u2020"
