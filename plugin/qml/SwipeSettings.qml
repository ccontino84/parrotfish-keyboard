// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The two swipes over the keys, for the keyboard and the settings pages:
// their dconf keys, and that swipe typing takes the place of the swipe
// between keyboards.
import QtQuick 2.0
import Nemo.Configuration 1.0

QtObject {
    readonly property bool typing: _typing.value === true || _typing.value === "true"
    // Off while swipe typing is on; its own choice is kept.
    readonly property bool switching: !typing && _switching.value !== "off"

    function setTyping(on) {
        _typing.value = on
    }
    function setSwitching(on) {
        _switching.value = on ? "normal" : "off"
    }

    readonly property ConfigurationValue _typing: ConfigurationValue {
        key: "/apps/parrotfish-keyboard/swipe-typing"
        defaultValue: false
    }
    readonly property ConfigurationValue _switching: ConfigurationValue {
        key: "/apps/parrotfish-keyboard/swipe"   // normal, off (anything else: normal)
        defaultValue: "normal"
    }
}
