// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// After a drag from Backspace (DeleteDrag), what it deleted, in the
// suggestions' place (SuggestionList): a tap puts it back.
import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: offer

    property QtObject drag
    property bool stacked
    readonly property bool offering: drag !== null && drag.offering

    visible: offering

    BackgroundItem {
        anchors.fill: parent
        onClicked: offer.drag.restore()
    }

    // Where the preview (DeleteBar) had it.
    DeletedText {
        visible: !offer.stacked
        anchors.verticalCenter: parent.verticalCenter
        x: offer.width - width - 2 * Theme.paddingSmall
        width: Math.max(0, Math.min(implicitWidth, offer.width - 4 * Theme.paddingSmall))
        text: offer.offering && !offer.stacked ? offer.drag.oneLine(offer.drag.offer) : ""
    }

    DeleteLines {
        visible: offer.stacked
        anchors.fill: parent
        drag: offer.drag
        steps: offer.offering && offer.stacked ? offer.drag.offerSteps : []
    }
}
