// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Between two entries (its parent's) of the bar, or of the split landscape's column.
import QtQuick 2.6
import Sailfish.Silica 1.0

Rectangle {
    property bool stacked
    readonly property real _thickness: Math.max(1, Math.round(Theme.pixelRatio))

    width: stacked ? Math.round(parent.width / 2) : _thickness
    height: stacked ? _thickness : Math.round(parent.height / 2)
    color: Theme.primaryColor
    opacity: 0.3
}
