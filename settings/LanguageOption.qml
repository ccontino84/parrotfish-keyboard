// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// An option of languageoptions.js: a switch, or a choice.
import QtQuick 2.0

Loader {
    id: loader

    property var option
    // The alphabet's languages that are on, and a language's name.
    property var typed: []
    property var languageName

    sourceComponent: option.values ? choice : toggle

    Component {
        id: toggle

        SettingSwitch {
            key: loader.option.key
            text: loader.option.label
            description: loader.option.description
        }
    }

    Component {
        id: choice

        SettingCombo {
            key: loader.option.key
            label: loader.option.label
            values: loader.option.values
            texts: values.map(function(value) { return loader.option.text(value, loader.languageName) })
            descriptions: loader.option.describe ? values.map(function(value) {
                return loader.option.describe(value, loader.typed, loader.languageName)
            }) : null
        }
    }
}
