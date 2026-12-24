.pragma library
// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: Oleksii Serdiuk
// SPDX-FileCopyrightText: 2013 Kamen Bundev, Vladislav Evgeniev
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND BSD-2-Clause AND LGPL-2.1-or-later
//
// The key arrangements of the Parrotfish layout, as data. "split" is the
// child index where a split row's right half starts (row 3 counts Shift).
// Keys: c caption, s shifted, y and y2 the two symbol pages, a and A
// accents (not "as": a keyword for Qt 5.6's QML), fit = shrink the caption,
// sticky = the sticky key (stickySigns), added = a key not on Jolla's
// layout (a language key), slot = a language key's index in the language's
// letters, fb = its caption for no letter, tinted = the language key's look
// even then (the Single key), letterSlot = the slot whose letter the sticky
// key offers. get()'s Latin arrangements carry their `numpad`.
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
// long press, Ь on ь's.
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
    // language's own layout (uk.qml, bg.qml); `switchKeys`: the languages the
    // switch key cycles through, in order, with its label for each (other()).
    "jcuken": { "name": "ЙЦУКЕН", "script": "Cyrl", "bottomKey": "-", "narrowEnds": true, "symbolCaption": "АБВ",
                "switchKeys": [{"language": "ru", "label": "РУС"}, {"language": "uk", "label": "УКР"},
                               {"language": "bg", "label": "БЪЛ"}], "rows": [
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

// Pinyin (Chinese): QWERTY's letters, without the sticky key and accents;
// the CJK handler converts them (layouts_parrotfish_cjk.conf). Chinese signs
// on the second symbol page, in place of [ ] { } « » „ ¡ ¿ (“ ” ¥ are there).
arrangements["pinyin"] = (function() {
    var q = withoutSticky(arrangements["qwerty"])
    var chinese = {"o": "【", "p": "】", "h": "（", "j": "）", "z": "《", "x": "》",
                   "k": "‘", "l": "’", "n": "——"}
    var rows = []
    for (var r = 0; r < q.rows.length; ++r) {
        var keys = []
        for (var i = 0; i < q.rows[r].keys.length; ++i) {
            var k = q.rows[r].keys[i]
            var key = {"c": k.c, "s": k.s, "y": k.y, "y2": chinese[k.c] || k.y2}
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

// The digits' long press (number row and numpad): the digit, its
// superscript and 1/n; Unicode's other fractions with that denominator behind ›.
var digitMenus = {"1": ["1\u00b9", ""], "2": ["2\u00b2\u00bd", ""], "3": ["3\u00b3\u2153", "\u2154"],
                  "4": ["4\u2074\u00bc", "\u00be"], "5": ["5\u2075\u2155", "\u2156\u2157\u2158"],
                  "6": ["6\u2076\u2159", "\u215a"], "7": ["7\u2077\u2150", ""],
                  "8": ["8\u2078\u215b", "\u215c\u215d\u215e"], "9": ["9\u2079\u2151", ""],
                  "0": ["0\u2070\u2152", ""]}

// A digit's long-press menu and what goes behind its › ({a, more}; "" for
// other keys).
function digitMenu(c) {
    var m = digitMenus[c]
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
    "jcuken/bg": {"*": "*\u00d7", "+": "+%", "=": "=\u2248", "'": "'\""}
}

// A key whose sign is shown already shows the first of these not on the
// symbol pages yet.
var spareSigns = "%\"\u2026\u2030\u00b7\u2013~\u00a4\u00f7\u00d7\u00b0\u00b9\u00b2\u00b3\u00bd\u00bc\u00be\u00b1\u2248\u2260\u00a2\u00a9\u00ae\u00b6\u2020"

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
    for (var i = 0; i < spareSigns.length; ++i)
        if (!seen[spareSigns.charAt(i)])
            return spareSigns.charAt(i)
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
