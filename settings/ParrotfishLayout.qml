// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Layout: which keys the keyboard has.
import QtQuick 2.0
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0
import Nemo.Configuration 1.0

Page {
    id: page

    ConfigurationValue {
        id: numberRowConfig
        key: "/apps/parrotfish-keyboard/number-row"
        defaultValue: true
    }

    ConfigurationValue {
        id: numpadConfig
        key: "/apps/parrotfish-keyboard/numpad"
        defaultValue: false
    }

    ConfigurationValue {
        id: numberRowHeightConfig
        key: "/apps/parrotfish-keyboard/number-row-height"
        defaultValue: "75"
    }

    ConfigurationValue {
        id: languageKeysConfig
        key: "/apps/parrotfish-keyboard/language-keys"
        defaultValue: false
    }

    ConfigurationValue {
        id: languageKeysSideConfig
        key: "/apps/parrotfish-keyboard/language-keys-side"
        defaultValue: "right"
    }

    ConfigurationValue {
        id: languagesConfig
        key: "/apps/parrotfish-keyboard/languages"
        defaultValue: ""
    }

    ConfigurationValue {
        id: stickyConfig
        key: "/apps/parrotfish-keyboard/sticky"
        defaultValue: true
    }

    ConfigurationValue {
        id: activeLayoutConfig
        key: "/sailfish/text_input/active_layout"   // Jolla's: the layout in use (parrotfish_jcuken.qml)
        defaultValue: ""
    }

    ConfigurationValue {
        id: stickySideConfig
        key: "/apps/parrotfish-keyboard/sticky-side"
        defaultValue: "right"
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column

            width: parent.width

            PageHeader {
                title: qsTr("Layout")
            }

            KeyboardPreview {
                page: page
            }

            // Three keys, one choice: number-row (on, off), its height, and
            // numpad (which turns the number row off).
            ComboBox {
                id: numberRowBox

                readonly property bool numpad: String(numpadConfig.value) === "true"
                readonly property bool on: numberRowConfig.value !== false && numberRowConfig.value !== "false"
                readonly property bool smaller: String(numberRowHeightConfig.value) !== "100"

                width: parent.width
                label: qsTr("Digits")
                description: numpad ? qsTr("A keypad behind the ?123 key") : !on ? qsTr("Digits behind the ?123 key") : ""
                currentIndex: numpad ? 3 : !on ? 0 : smaller ? 2 : 1
                menu: ContextMenu {
                    MenuItem {
                        text: qsTr("No row")
                        onClicked: {
                            numpadConfig.value = false
                            numberRowConfig.value = false
                        }
                    }
                    MenuItem {
                        text: qsTr("Normal row")
                        onClicked: {
                            numpadConfig.value = false
                            numberRowHeightConfig.value = "100"
                            numberRowConfig.value = true
                        }
                    }
                    MenuItem {
                        text: qsTr("Smaller row")
                        onClicked: {
                            numpadConfig.value = false
                            numberRowHeightConfig.value = "75"
                            numberRowConfig.value = true
                        }
                    }
                    MenuItem {
                        text: qsTr("Numpad")
                        onClicked: numpadConfig.value = true
                    }
                }
            }

            // Two keys, one choice: language-keys (on, off) and language-keys-side.
            ComboBox {
                readonly property bool on: String(languageKeysConfig.value) === "true"
                readonly property bool anyLetters: {
                    var codes = Languages.selected(languagesConfig.value)
                    for (var i = 0; i < codes.length; ++i)
                        if (Languages.extraKeys(codes[i]) !== "")
                            return true
                    return false
                }

                width: parent.width
                label: qsTr("Language keys")
                description: on && !anyLetters ? qsTr("None of your typing languages uses them")
                                               : qsTr("Accented letters that follow the language you type")
                currentIndex: !on ? 0 : languageKeysSideConfig.value === "left" ? 2 : 1
                menu: ContextMenu {
                    MenuItem {
                        text: qsTr("Off", "language keys")
                        onClicked: languageKeysConfig.value = false
                    }
                    MenuItem {
                        text: qsTr("Right")
                        onClicked: {
                            languageKeysSideConfig.value = "right"
                            languageKeysConfig.value = true
                        }
                    }
                    MenuItem {
                        text: qsTr("Left")
                        onClicked: {
                            languageKeysSideConfig.value = "left"
                            languageKeysConfig.value = true
                        }
                    }
                }
            }

            // Two keys, one choice: sticky (on, off) and sticky-side. Not for
            // the other scripts' layouts, which keep Jolla's keys.
            ComboBox {
                readonly property bool on: stickyConfig.value !== false && stickyConfig.value !== "false"
                readonly property bool otherScript: /parrotfish_(jcuken|greek)/.test(String(activeLayoutConfig.value))

                width: parent.width
                enabled: !otherScript
                label: qsTr("Sticky key")
                description: otherScript ? qsTr("Only for the Latin layouts")
                                         : qsTr("Keeps the last sign picked from its long press")
                currentIndex: !on ? 0 : stickySideConfig.value === "left" ? 2 : 1
                menu: ContextMenu {
                    MenuItem {
                        text: qsTr("Off", "sticky key")
                        onClicked: stickyConfig.value = false
                    }
                    MenuItem {
                        text: qsTr("Right")
                        onClicked: {
                            stickySideConfig.value = "right"
                            stickyConfig.value = true
                        }
                    }
                    MenuItem {
                        text: qsTr("Left")
                        onClicked: {
                            stickySideConfig.value = "left"
                            stickyConfig.value = true
                        }
                    }
                }
            }

            // dconf swipe: "normal" or "off" (anything else: on).
            TextSwitch {
                automaticCheck: false
                text: qsTr("Swipe to switch keyboards")
                description: qsTr("Long-press the spacebar to switch too")
                checked: swipeConfig.value !== "off"
                onClicked: swipeConfig.value = swipeConfig.value === "off" ? "normal" : "off"

                ConfigurationValue {
                    id: swipeConfig
                    key: "/apps/parrotfish-keyboard/swipe"
                    defaultValue: "normal"
                }
            }

            SettingSwitch {
                key: "backspace-drag"
                defaultValue: true
                text: qsTr("Drag Backspace to delete words")
                description: qsTr("Slide left from Backspace to delete words, back right to bring them back")
            }
        }

        VerticalScrollDecorator {}
    }
}
