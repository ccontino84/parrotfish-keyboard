// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// "…" for all the candidates, or the keyboard to close them (open).
import QtQuick 2.6
import Sailfish.Silica 1.0

BackgroundItem {
    id: button

    property bool open: false

    Label {
        anchors.centerIn: parent
        visible: !button.open
        text: "…"
        color: button.highlighted ? Theme.highlightColor : Theme.primaryColor
        font.pixelSize: Theme.fontSizeLarge
    }
    Icon {
        anchors.centerIn: parent
        visible: button.open
        source: "image://theme/icon-m-keyboard"
        highlighted: button.highlighted
    }
}
