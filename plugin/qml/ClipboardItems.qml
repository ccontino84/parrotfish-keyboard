// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The clipboard before the suggestions (SuggestionList): the older entries,
// the newest next to the paste button. A tap pastes one, a long press offers
// to remove it.
import QtQuick 2.6
import Sailfish.Silica 1.0
import Parrotfish.Keyboard 1.0

Item {
    id: items

    property bool stacked
    property alias bubbleParent: button.bubbleParent
    // The part in sight, along the bar.
    property real shownFrom: 0
    property real shownTo: length
    property Item held   // the entry that shows the remove button
    readonly property real olderLength: stacked ? _older.length * geometry.keyHeightLandscape : older.width
    readonly property alias buttonLength: button.length
    readonly property alias iconLength: button.iconLength

    signal pasteRequested(string text)
    signal olderRequested()

    readonly property bool _allowed: !keyboard._pasteDisabled
    readonly property var _older: _allowed ? ClipboardHistory.older : []

    readonly property real length: olderLength + buttonLength

    Connections {
        target: ClipboardHistory
        onChanged: items.held = null
    }

    function release() {
        held = null
    }

    // An entry goes when it is used: not from its own handlers.
    function _paste(id) {
        pasteRequested(ClipboardHistory.use(id))
    }

    // Sets the clipboard apart from the suggestions; only the part in sight,
    // so that the bar's edge doesn't cut its corners off.
    Rectangle {
        readonly property real start: Math.max(0, items.shownFrom)
        readonly property real extent: Math.max(0, Math.min(items.length, items.shownTo) - start)

        x: items.stacked ? 0 : start
        y: items.stacked ? start : Theme.paddingSmall
        width: items.stacked ? items.width : extent
        height: items.stacked ? extent : items.height - 2 * Theme.paddingSmall
        radius: geometry.keyRadius
        color: Theme.rgba(Theme.primaryColor, 0.06)
    }

    Grid {
        id: older

        columns: items.stacked ? 1 : Math.max(1, items._older.length)

        Repeater {
            model: items._older.length

            BackgroundItem {
                id: entry

                // Oldest first.
                readonly property var item: items._older[items._older.length - 1 - index]
                                            || ({ "id": -1, "label": "", "until": 0 })
                readonly property bool removable: items.held === entry
                property real removeWidth: removable ? Theme.itemSizeExtraSmall : 0
                Behavior on removeWidth { NumberAnimation { duration: 100 } }

                width: items.stacked ? items.width : label.width + 2 * Theme.paddingLarge + removeWidth
                height: items.stacked ? geometry.keyHeightLandscape : items.height

                onClicked: {
                    if (items.held)
                        items.held = null
                    else
                        items._paste(item.id)
                }
                onPressAndHold: items.held = removable ? null : entry

                SecretTime { stacked: items.stacked; until: entry.item.until }

                Label {
                    id: label
                    x: items.stacked ? Theme.paddingMedium : Theme.paddingLarge
                    width: items.stacked ? parent.width - 2 * x - entry.removeWidth
                                         : Math.min(implicitWidth, Screen.width / 2)
                    height: parent.height
                    font.pixelSize: Theme.fontSizeSmall
                    color: entry.highlighted ? Theme.highlightColor : Theme.secondaryColor
                    truncationMode: TruncationMode.Fade
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: items.stacked && implicitWidth <= width ? Text.AlignHCenter : Text.AlignLeft
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                    text: entry.item.label
                }

                IconButton {
                    anchors.right: parent.right
                    width: Theme.itemSizeExtraSmall
                    height: parent.height
                    icon.source: "image://theme/icon-m-input-remove"
                    enabled: entry.removable
                    opacity: entry.removable ? 1 : 0
                    onClicked: ClipboardHistory.remove(entry.item.id)
                    Behavior on opacity { FadeAnimator { duration: 100 } }
                }

                // Between the entries, as between the suggestions.
                BarDivider {
                    x: items.stacked ? (entry.width - width) / 2 : entry.width - width
                    y: items.stacked ? entry.height - height : (entry.height - height) / 2
                    stacked: items.stacked
                }
            }
        }
    }

    ClipboardButton {
        id: button

        x: items.stacked ? 0 : items.olderLength
        y: items.stacked ? items.olderLength : 0
        width: items.stacked ? items.width : length
        height: items.stacked ? length : items.height
        stacked: items.stacked
        available: items._allowed && (ClipboardHistory.preview !== "" || items._older.length > 0)
        older: items._older.length
        onPasteRequested: {
            if (ClipboardHistory.preview !== "")
                items.pasteRequested(Clipboard.text)
            else
                items.olderRequested()
        }
    }
}
