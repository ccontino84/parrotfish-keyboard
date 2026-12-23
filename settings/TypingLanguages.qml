// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The typing languages as the settings show and change them: the dconf
// keys they depend on, and what the keyboard makes of them (Languages).
import QtQuick 2.0
import Nemo.Configuration 1.0
import Parrotfish.Keyboard 1.0

QtObject {
    id: typing

    // The languages typed in, as the keyboard picks them: none of an
    // alphabet whose Parrotfish layouts are all off in Jolla's Keyboards.
    // A JS array: Qt 5.6 gives a QStringList as a sequence that concat() doesn't spread.
    readonly property var codes: {
        var revision = Languages.revision
        var list = Languages.typingAll(_languages.value, _layouts.value)
        var out = []
        for (var i = 0; i < list.length; ++i)
            out.push(list[i])
        return out
    }
    // Their names in one line, Chinese's too; "" for none.
    readonly property string names: {
        var ready = ChineseData.ready
        var separator = qsTr(", ", "list separator")
        return ChineseData.withChinese(Languages.names(codes, separator), _languages.value, _layouts.value, separator)
    }
    // The alphabets of the Parrotfish layouts that are on; none on: all.
    readonly property var scriptsOn: Languages.scriptsOn(_layouts.value)
    // A Parrotfish layout is on (else enabled_layouts is unread: all count as on).
    readonly property bool layoutsKnown: {
        var layouts = _layouts.value || []
        for (var i = 0; i < layouts.length; ++i)
            if (String(layouts[i]).indexOf("parrotfish") === 0)
                return true
        return false
    }

    // The alphabet was turned off: a plain keyboard.
    function isOff(script) {
        return Languages.isOff(_languages.value, script)
    }
    function setOn(code, on) {
        _languages.value = Languages.switched(_languages.value, code, on)
    }
    function setScriptOn(script, on) {
        _languages.value = Languages.scriptSwitched(_languages.value, script, on)
    }

    readonly property ConfigurationValue _languages: ConfigurationValue {
        key: "/apps/parrotfish-keyboard/languages"
        defaultValue: ""
    }
    readonly property ConfigurationValue _layouts: ConfigurationValue {
        key: "/sailfish/text_input/enabled_layouts"
        defaultValue: []
    }
}
