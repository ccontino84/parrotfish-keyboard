// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// A hint in the bar, centred with an icon (unlike a suggestion). The texts
// stay in the handlers (their translation contexts).
import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: hintArea

    property string text
    property bool warning: false   // else an information

    Row {
        anchors.centerIn: parent
        spacing: Theme.paddingSmall

        Icon {
            id: hintIcon
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.iconSizeSmall
            height: Theme.iconSizeSmall
            sourceSize.width: Theme.iconSizeSmall
            sourceSize.height: Theme.iconSizeSmall
            color: Theme.secondaryHighlightColor
            source: hintArea.warning ? "image://theme/icon-m-warning" : "image://theme/icon-m-about"
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth,
                            hintArea.width - 2 * Theme.paddingMedium - hintIcon.width - Theme.paddingSmall)
            truncationMode: TruncationMode.Fade
            color: Theme.secondaryHighlightColor
            font.pixelSize: Theme.fontSizeSmall
            text: hintArea.text
        }
    }
}
