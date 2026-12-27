// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Typing: languages, autocorrect, learning, typing aids, swipe typing.
import QtQuick 2.0
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0

Page {
    id: page

    TypingLanguages { id: typing }
    SwipeSettings { id: swipes }

    LearnedWords {
        id: learnedWords
    }

    // How many switches of ParrotfishTypingAids.qml are on.
    readonly property int aidsOn: [autocaps.on, doubleSpacePeriod.on, replaceEmoticons.on, accentFirst.on,
                                   offensive.on, clipboard.on]
                                  .filter(function(on) { return on }).length

    SettingFlag { id: autocaps; name: "automatic-capitals"; byDefault: true }
    SettingFlag { id: doubleSpacePeriod; name: "double-space-period"; byDefault: true }
    SettingFlag { id: replaceEmoticons; name: "replace-emoticons" }
    SettingFlag { id: accentFirst; name: "long-press-accent" }
    SettingFlag { id: offensive; name: "offensive-words" }
    SettingFlag { id: clipboard; name: "clipboard-history"; byDefault: true }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column

            width: parent.width

            PageHeader {
                title: qsTr("Typing")
            }

            KeyboardPreview {
                page: page
            }

            ValueButton {
                label: qsTr("Typing languages")
                value: typing.names || qsTr("None", "typing languages")
                onClicked: pageStack.animatorPush(Qt.resolvedUrl("ParrotfishLanguages.qml"))
            }

            SettingCombo {
                key: "autocorrect"
                label: qsTr("Autocorrect")
                values: ["strong", "normal", "gentle", "off"]
                defaultValue: "normal"
                // The context of Off, Normal, None: their gender in some languages.
                texts: [qsTr("Strong"), qsTr("Normal", "autocorrect"), qsTr("Gentle"), qsTr("Off", "autocorrect")]
                descriptions: [qsTr("Also fixes real words typed by mistake"),
                               qsTr("Fixes words not in the dictionaries"),
                               qsTr("Fixes only obvious slips"),
                               ""]
            }

            SettingCombo {
                key: "learning"
                label: qsTr("Learning")
                values: ["on", "privacy", "off"]
                texts: [qsTr("On"), qsTr("Undos only"), qsTr("Off", "learning")]
                descriptions: [qsTr("Learns your words and what you type after them"),
                               qsTr("Suggests nothing learned; only stops corrections you undo"),
                               qsTr("Learns nothing")]
            }

            ValueButton {
                label: qsTr("Learned words")
                value: learnedWords.count
                onClicked: pageStack.animatorPush(Qt.resolvedUrl("ParrotfishLearned.qml"), { "learned": learnedWords })
            }

            ValueButton {
                label: qsTr("Typing aids")
                // The number of typing aids on.
                value: page.aidsOn > 0 ? qsTr("%n on", "typing aids", page.aidsOn) : qsTr("Off", "typing aids")
                onClicked: pageStack.animatorPush(Qt.resolvedUrl("ParrotfishTypingAids.qml"))
            }

            TextSwitch {
                automaticCheck: false
                checked: swipes.typing
                onClicked: swipes.setTyping(!swipes.typing)
                text: qsTr("Swipe over the letters to type")
                description: qsTr("Needs a typing language; swiping then no longer switches keyboards")
            }

            SettingSlider {
                key: "long-press-delay"
                label: qsTr("Long-press menu delay")
                minimumValue: 250
                maximumValue: 800
                stepSize: 50
                defaultValue: 400
                suffix: " ms"
            }
        }

        VerticalScrollDecorator {}
    }
}
