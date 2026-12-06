// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// A hint in the bar or the split keyboard's middle column, centred with an
// icon (unlike a suggestion). The texts stay in the handlers (their
// translation contexts).
import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: hintArea

    property string text
    property bool warning: false   // else an information
    // The split keyboard's middle column: the icon above, the text wrapped.
    property bool stacked: false

    readonly property real _textSpace: Math.max(0, stacked ? width - 2 * Theme.paddingSmall
                                                           : width - 2 * Theme.paddingMedium - hintIcon.width - Theme.paddingSmall)

    Grid {
        anchors.centerIn: parent
        columns: hintArea.stacked ? 1 : 2
        spacing: Theme.paddingSmall
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Icon {
            id: hintIcon
            width: Theme.iconSizeSmall
            height: Theme.iconSizeSmall
            sourceSize.width: Theme.iconSizeSmall
            sourceSize.height: Theme.iconSizeSmall
            color: Theme.secondaryHighlightColor
            source: hintArea.warning ? "image://theme/icon-m-warning" : "image://theme/icon-m-about"
        }
        Label {
            width: Math.min(implicitWidth, hintArea._textSpace)
            truncationMode: hintArea.stacked ? TruncationMode.None : TruncationMode.Fade
            wrapMode: hintArea.stacked ? Text.Wrap : Text.NoWrap
            horizontalAlignment: hintArea.stacked ? Text.AlignHCenter : Text.AlignLeft
            color: Theme.secondaryHighlightColor
            font.pixelSize: Theme.fontSizeSmall
            text: hintArea.text
        }
    }
}
