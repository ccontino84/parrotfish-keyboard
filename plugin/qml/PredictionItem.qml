// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND LGPL-2.1-or-later
//
// What PredictionDelegate and PredictionColumnDelegate share: the touch
// handling of the delegates of Jolla's prediction list views (jolla-keyboard,
// Jolla Ltd., BSD-3-Clause), reached through ListView.view
// (SuggestionList's inner list). Changes: `candidates`, Chinese
// candidates, are picked on release after a long press too (no remove
// button for them); `highlightFirst`: the first one highlighted.
import QtQuick 2.6
import Sailfish.Silica 1.0

BackgroundItem {
    id: item

    property bool candidates: false
    property bool highlightFirst: false
    readonly property Item list: ListView.view
    readonly property bool labelHighlighted: highlighted || (highlightFirst && model.index === 0)
    property bool _held: false

    onPressed: _held = false

    onClicked: {
        if (list.showRemoveButton) {
            list.showRemoveButton = false
        } else {
            list.handler.select(model.text, model.index)
        }
    }

    onPressAndHold: {
        if (list.canRemove && !list.showRemoveButton) {
            list.currentIndex = index
            list.showRemoveButton = true
        } else {
            list.showRemoveButton = false
            _held = candidates
        }
    }

    // A long press emits no click.
    onReleased: {
        if (_held && containsMouse)
            list.handler.select(model.text, model.index)
    }
}
