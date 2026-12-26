.pragma library
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The options of one alphabet or one language, on ParrotfishLanguages.qml
// (LanguageOption.qml draws them). Each has
//   script       an alphabet's: at the top of its section, or
//   language     a language's: under its row, while it is on
//   key, label   under /apps/parrotfish-keyboard/, and its name
// and, for a switch, its description; for a choice,
//   values       the first is the default
//   text         function(value, name): name(code) is a language's name
//   describe     function(value, typed, name), under the chosen one: typed
//                are the alphabet's languages that are on (optional)
function options() {
    return [
        // The layout's rows: one language's, or automatic (one language on:
        // its own; else the switch key's). The languages are arrangements.js
        // keySets (tst_settings).
        {
            "script": "Cyrl",
            "key": "fixed-keys-jcuken",
            "label": qsTr("Keys"),
            "values": ["", "ru", "uk", "bg", "sr"],
            "text": function(value, name) { return value === "" ? qsTr("Automatic") : name(value) },
            "describe": function(value, typed, name) {
                //: %1: a language's name in that language, e.g. Български
                return value !== "" ? ""
                       : typed.length === 1 ? qsTr("%1 keys").arg(name(typed[0]))
                                            : qsTr("A key on the keyboard switches between them")
            }
        },
        // The handler applies it to French text only.
        {
            "language": "fr",
            "key": "space-before-punctuation",
            "label": qsTr("Space before ! ? : ;"),
            "description": qsTr("In French text, keeps the space after a picked suggestion")
        },
        {
            "language": "vi",
            "key": "tone-placement",
            //: Vietnamese: on which vowel of a word the tone mark is written
            "label": qsTr("Tone placement"),
            "values": ["old", "new"],
            "text": function(value) { return value === "new" ? "hoà, thuỷ" : "hòa, thủy" }
        }
    ]
}
