// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Behind a secret of the clipboard (its parent): the time until it goes,
// running out.
import QtQuick 2.6
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0

Rectangle {
    property real until   // ClipboardHistory's; 0: not a secret
    property bool stacked

    visible: until > 0
    y: stacked ? 0 : Theme.paddingSmall
    width: parent.width * Math.max(0, Math.min(1, (until - ClipboardHistory.now) / ClipboardHistory.secretTime))
    height: parent.height - 2 * y
    radius: geometry.keyRadius
    // On the clipboard's panel, a function key's shade.
    color: Theme.rgba(Theme.primaryColor, 0.12)
}
