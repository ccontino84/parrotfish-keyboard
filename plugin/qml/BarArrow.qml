// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// More that way, out of sight, in the bar or the split landscape's column.
import QtQuick 2.6
import Sailfish.Silica 1.0

Icon {
    property bool shown

    width: Math.round(Theme.iconSizeSmall * 0.6)
    height: width
    source: "image://theme/icon-s-arrow"
    color: Theme.secondaryColor
    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity { FadeAnimation { duration: 100 } }
}
