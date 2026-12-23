// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// What the focused field is, for the layout's handler choice
// (handlerchoice.js): a password, also once it is shown ("show password"
// drops the hints), and whether only Latin letters belong in it.
import QtQuick 2.6
import "handlerchoice.js" as HandlerChoice

Item {
    id: kind

    // hiddenText, extensions, focusTargetChanged (MInputMethodQuick).
    property QtObject field: null
    // The focus comes before the new field's own hints: until then (ms) they
    // are the last field's.
    property int settleTime: 1000

    // After each change of focus, once the new field's hints are there.
    signal settled()

    readonly property bool password: _hidden || _hiddenSeen
    readonly property bool latinOnly: HandlerChoice.latinOnly(_hints)
    readonly property bool swipeAllowed: field !== null && HandlerChoice.swipeAllowed(field.contentType, _hints, password)

    // Qt's input method hints; -1: none sent.
    readonly property int _hints: {
        var e = field ? field.extensions : null
        var h = e ? e["maliit-inputmethod-hints"] : undefined
        return typeof h === "number" ? h : -1
    }
    readonly property bool _hidden: field !== null && (field.hiddenText || (_hints >= 0 && (_hints & 0x1) !== 0))
    property bool _hiddenSeen: false

    on_HiddenChanged: if (_hidden) _hiddenSeen = true

    Connections {
        target: kind.field
        onFocusTargetChanged: {
            kind._hiddenSeen = false
            settleTimer.restart()
        }
    }

    Timer {
        id: settleTimer
        interval: kind.settleTime
        onTriggered: {
            if (kind._hidden)
                kind._hiddenSeen = true
            kind.settled()
        }
    }
}
