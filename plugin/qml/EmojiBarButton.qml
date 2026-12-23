// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The bar's emoji button, at its right end, for the layout's emoji panel
// (layout.emojiView, which the handler changes on toggleRequested). A tap on
// an offered emoji (offer) emits offerTaken instead; a long press always
// toggles.
import QtQuick 2.6
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0

BackgroundItem {
    id: button

    property var layout: null   // keyboard.layout
    property bool allowed: true   // e.g. not during voice input
    property string offer: ""
    signal offerTaken()
    signal toggleRequested()

    readonly property bool available: allowed && layout !== null && layout !== undefined
                                      && layout.emojiView !== undefined && layout.emojiAllowed !== false
    readonly property bool open: available && layout.emojiView === true

    width: available ? height : 0
    visible: available
    onClicked: {
        if (offer !== "")
            offerTaken()
        else
            toggleRequested()
    }
    onPressAndHold: toggleRequested()

    Rectangle {
        id: frame
        anchors.centerIn: parent
        width: Math.round(parent.height * 0.8)
        height: width
        radius: width / 4
        color: Theme.highlightBackgroundColor
        opacity: Theme.highlightBackgroundOpacity
        visible: button.offer !== ""
    }

    Icon {
        id: keys
        anchors.centerIn: parent
        visible: button.open
        source: "image://theme/icon-m-keyboard"
        highlighted: button.highlighted
    }

    Image {
        id: image
        anchors.centerIn: parent
        visible: !button.open
        readonly property int side: Math.round(parent.height * 0.55)
        width: side
        height: side
        sourceSize.width: side
        sourceSize.height: side
        source: !button.available || side <= 0 ? ""
                : button.offer !== "" ? EmojiUtil.source(button.offer)
                : EmojiUtil.source("🙂")
    }
}
