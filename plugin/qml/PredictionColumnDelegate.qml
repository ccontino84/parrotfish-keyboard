// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND LGPL-2.1-or-later
//
// A suggestion in the split landscape's middle column of the handlers: the
// delegate of Jolla's VerticalPredictionListView.qml (jolla-keyboard, Jolla
// Ltd., BSD-3-Clause); its height is the user's (a landscape key's).
// Changes: a divider; `candidates` (PredictionItem) larger.
import QtQuick 2.6
import Sailfish.Silica 1.0

PredictionItem {
    id: delegate

    width: list ? list.width : 0

    BarDivider {
        visible: model.index > 0
        stacked: true
        anchors.horizontalCenter: parent.horizontalCenter
        color: label.color
    }

    Label {
        id: label

        width: delegate.width - list.buttonMargin
        height: delegate.height
        text: list.handler.formatText(model.text)
        highlighted: delegate.labelHighlighted
        font.pixelSize: delegate.candidates ? Theme.fontSizeMedium : Theme.fontSizeSmall
        font.bold: model.whole === true
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        textFormat: delegate.candidates ? Text.AutoText : Text.StyledText
        fontSizeMode: Text.HorizontalFit
    }

    IconButton {
        x: delegate.width - width
        width: Theme.itemSizeExtraSmall
        height: delegate.height
        icon.source: "image://theme/icon-m-input-remove"
        enabled: list.showRemoveButton
        opacity: list.showRemoveButton ? 1 : 0

        onClicked: list.handler.remove(model.text, model.index)

        Behavior on opacity { FadeAnimator { duration: 100 } }
    }
}
