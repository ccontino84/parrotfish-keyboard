// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND LGPL-2.1-or-later
//
// A suggestion in the handlers' bar: the delegate of Jolla's
// HorizontalPredictionListView.qml (jolla-keyboard, Jolla Ltd.,
// BSD-3-Clause). Changes: a divider; `candidates` (PredictionItem) larger
// and not shortened.
import QtQuick 2.6
import Sailfish.Silica 1.0

PredictionItem {
    id: delegate

    width: Theme.paddingLarge + label.width + list.buttonMargin
    height: list.height
    clip: list.canRemove

    BarDivider {
        visible: model.index > 0
        anchors.verticalCenter: parent.verticalCenter
        color: label.color
    }

    Label {
        id: label

        x: Theme.paddingLarge
        width: delegate.candidates ? implicitWidth
                                   : Math.min(implicitWidth, list.maximumLabelWidth + Theme.paddingLarge
                                                             - list.buttonMargin)
        height: delegate.height
        text: list.handler.formatText(model.text)
        highlighted: delegate.labelHighlighted
        font.pixelSize: delegate.candidates ? Theme.fontSizeMedium : Theme.fontSizeSmall
        font.bold: model.whole === true
        verticalAlignment: Text.AlignVCenter
        truncationMode: delegate.candidates ? TruncationMode.None : TruncationMode.Fade
        textFormat: delegate.candidates ? Text.AutoText : Text.StyledText
    }

    IconButton {
        x: label.x + label.width
        height: delegate.height
        width: delegate.height
        icon.source: "image://theme/icon-m-input-remove"
        enabled: list.showRemoveButton
        opacity: list.showRemoveButton ? 1 : 0

        onClicked: list.handler.remove(model.text, model.index)

        Behavior on opacity { FadeAnimator { duration: 100 } }
    }
}
