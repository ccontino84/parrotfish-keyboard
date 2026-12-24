// SPDX-FileCopyrightText: Jolla Ltd.
// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: BSD-3-Clause AND LGPL-2.1-or-later
//
// The suggestions in a handler's bar, or stacked in the split landscape's
// middle column, after the clipboard (ClipboardItems): Jolla's
// PredictionListView.qml, HorizontalPredictionListView.qml and
// VerticalPredictionListView.qml (jolla-keyboard, Jolla Ltd., BSD-3-Clause).
// Changes: it rests at the paste button, the older clipboard entries before
// it; pulling it shows them; our delegates. A ListView goes back to its
// start when its content changes, so a Flickable scrolls: the clipboard is
// in its margin, the ListView its content. After a drag from Backspace, what
// it deleted takes the suggestions' place (DeleteOffer).
import QtQuick 2.6
import Sailfish.Silica 1.0
import com.meego.maliitquick 1.0
import Parrotfish.Keyboard 1.0

SilicaFlickable {
    id: view

    property bool stacked
    property Item handler
    property bool canRemove
    property alias drag: deleteOffer.drag   // the handler's DeleteDrag, if any
    property bool endArrow   // to the suggestions out of sight; the column cuts its last row instead
    property alias model: list.model
    property alias delegate: list.delegate
    property alias count: list.count
    property alias showRemoveButton: list.showRemoveButton

    signal predictionsChanged()

    // 0 is where the suggestions start.
    readonly property real _position: stacked ? contentY : contentX
    readonly property real _size: stacked ? height : width
    readonly property real _suggestions: deleteOffer.offering ? 0 : stacked ? list.contentHeight : list.contentWidth
    readonly property real _rest: {
        var button = -clipboard.buttonLength
        return _pastButton ? Math.max(button, Math.min(0, _suggestions - _size)) : button
    }
    readonly property bool _more: clipboard.olderLength > 0
    // The oldest entry's text, after its padding, is out of sight or at the arrow.
    readonly property bool _olderHidden: _more && _position + clipboard.length
                                         > Theme.paddingLarge - (stacked ? 0 : olderArrow.width)
    // What scrolls ends at the bar's arrows; at rest the paste button has room for the first.
    readonly property real _cut: _olderHidden && !stacked && Math.abs(_position - _rest) >= 1 ? olderArrow.width : 0
    readonly property bool _moreHidden: endArrow && _position + _size < _suggestions - Theme.paddingLarge + moreArrow.width
    readonly property real _endCut: _moreHidden ? moreArrow.width : 0
    // The column hides the paste button once the suggestions change, as Jolla's.
    property bool _pastButton: false
    property bool _resting: true
    // The drag brings the clipboard's text back; until it ends or has slid
    // into place the bounds are those without the text.
    property bool _pulled: false

    function toRest() {
        slide.stop()
        _pulled = false
        clipboard.release()
        _resting = true
        _place()
    }
    // Again after every change of the bounds, which may have moved it.
    function _place() {
        if (!_resting)
            return
        if (stacked)
            contentY = _rest
        else
            contentX = _rest
    }
    function _slideTo(position) {
        _resting = false
        slide.to = position
        slide.restart()
    }

    clip: true
    flickableDirection: stacked ? Flickable.VerticalFlick : Flickable.HorizontalFlick
    // Stopped at the oldest entry, a pull would be the keyboard's: another
    // layout, or closed.
    boundsBehavior: _more || clipboard.length > 0 && !stacked && (_pulled || !keyboard.expandedPaste)
                    ? Flickable.DragOverBounds : Flickable.StopAtBounds
    leftMargin: stacked ? 0 : clipboard.width
    topMargin: stacked ? clipboard.height : 0
    // At least as long as it takes to rest at the paste button.
    contentWidth: stacked ? width : Math.max(_suggestions, width - (_pulled ? clipboard.iconLength
                                                                            : clipboard.buttonLength))
    contentHeight: stacked ? Math.max(_suggestions, height - clipboard.buttonLength) : height

    on_RestChanged: _place()
    onLeftMarginChanged: {
        _place()
        if (clipboard.held) {   // it grew: in sight, its start above all
            var start = clipboard.held.x - clipboard.width
            contentX = Math.min(start, Math.max(contentX, start + clipboard.held.width - width))
        }
    }
    onTopMarginChanged: _place()
    onContentWidthChanged: _place()
    onContentHeightChanged: _place()
    Component.onCompleted: toRest()

    NumberAnimation {
        id: slide
        target: view
        property: view.stacked ? "contentY" : "contentX"
        duration: 200
        easing.type: Easing.OutQuad
        onStopped: view._pulled = false
    }

    onMovementStarted: {
        slide.stop()
        _resting = false
        _pulled = false
    }
    on_PositionChanged: {
        if (!dragging || keyboard.expandedPaste || clipboard.length === 0 || _position >= _rest)
            return
        // The text comes in on the button's left, just out of sight.
        _pulled = true
        keyboard.expandedPaste = true
    }
    onMovementEnded: {
        if (!_pulled)
            return
        if (_position <= _rest)
            _pulled = false
        else if (_position < _rest + clipboard.buttonLength - clipboard.iconLength - Theme.paddingLarge)   // as Jolla's
            _slideTo(_rest)
        else
            keyboard.expandedPaste = false
    }

    // Older entries.
    BarArrow {
        id: olderArrow
        parent: view.parent
        x: view.stacked ? (view.width - width) / 2 : 0
        y: view.stacked ? 0 : (view.height - height) / 2
        z: 1
        rotation: view.stacked ? 180 : 90
        visible: view.visible && opacity > 0
        shown: view._olderHidden
    }

    // More suggestions.
    BarArrow {
        id: moreArrow
        parent: view.parent
        x: view.x + view.width - width
        y: (view.height - height) / 2
        z: 1
        rotation: -90
        visible: view.visible && opacity > 0
        shown: view._moreHidden
    }

    // Sets the clipboard apart from the suggestions; only the part in sight,
    // so that the bar's edge doesn't cut its corners off.
    Rectangle {
        readonly property real start: Math.max(-clipboard.length, view._position)
        readonly property real extent: Math.max(0, Math.min(0, view._position + view._size) - start)

        x: view.stacked ? 0 : start
        y: view.stacked ? start : Theme.paddingSmall
        width: view.stacked ? view.width : extent
        height: view.stacked ? extent : view.height - 2 * Theme.paddingSmall
        radius: geometry.keyRadius
        color: Theme.rgba(Theme.primaryColor, 0.06)
    }

    Item {
        id: cutter

        x: clip ? view._position + view._cut : 0
        width: view.width - view._cut - view._endCut
        height: view.height
        clip: view._cut + view._endCut > 0

        Item {
            x: -cutter.x

            ClipboardItems {
                id: clipboard

                x: view.stacked ? 0 : -width
                y: view.stacked ? -height : 0
                width: view.stacked ? view.width : length
                height: view.stacked ? length : view.height
                stacked: view.stacked
                bubbleParent: view.parent
                onPasteRequested: {
                    view.handler.paste(text)
                    keyboard.expandedPaste = false
                    view.toRest()
                }
                // As many as fit beside the button; expandedPaste: the next key ends it.
                onOlderRequested: {
                    keyboard.expandedPaste = true
                    view._slideTo(Math.max(-(view.stacked ? height : width), -view._size))
                }
            }

            // As long as the bar has room beside the paste button.
            DeleteOffer {
                id: deleteOffer

                width: view.contentWidth
                height: view.contentHeight
                stacked: view.stacked
                onOfferingChanged: if (!view.dragging) view.toRest()
            }

            ListView {
                id: list

                visible: !deleteOffer.offering

                // What the delegates use.
                readonly property Item handler: view.handler
                readonly property bool canRemove: view.canRemove
                property bool showRemoveButton
                property real buttonMargin: showRemoveButton ? Theme.itemSizeExtraSmall : stacked ? 0 : Theme.paddingLarge
                readonly property bool stacked: view.stacked
                readonly property real maximumLabelWidth: view.width - 2 * Theme.paddingLarge

                Behavior on buttonMargin { NumberAnimation { duration: 100 } }

                // The Flickable scrolls; up to where it is, for the ListView to make
                // no more delegates than that.
                width: stacked ? view.width : _reach(contentWidth)
                height: stacked ? _reach(contentHeight) : view.height
                function _reach(content) {
                    return Math.max(view._size, Math.min(content, view._position + view._size))
                }
                interactive: false
                orientation: stacked ? ListView.Vertical : ListView.Horizontal
                currentIndex: -1
                highlightFollowsCurrentItem: false
                delegate: stacked ? columnDelegate : barDelegate

                onCanRemoveChanged: if (!canRemove) showRemoveButton = false
                onShowRemoveButtonChanged: if (!showRemoveButton) currentIndex = -1
                // The one held stays in sight as they all grow.
                onButtonMarginChanged: {
                    if (stacked || !showRemoveButton || !currentItem)
                        return
                    var hidden = currentItem.x + currentItem.width - (view.contentX + view.width)
                    if (hidden > 0) {
                        view._resting = false
                        view.contentX += hidden
                    }
                }
            }
        }
    }
    Component {
        id: barDelegate
        PredictionDelegate {}
    }
    Component {
        id: columnDelegate
        PredictionColumnDelegate { height: geometry.keyHeightLandscape }
    }

    onPredictionsChanged: {
        if (dragging)
            return
        _pastButton = stacked && !fresh.running
        toRest()
    }

    function _renew() {
        _pastButton = false
        fresh.restart()
        toRest()
    }
    // The paste button stays in the column at first.
    Timer {
        id: fresh
        interval: 1000
        running: true
    }
    // After Jolla's keyboard, which shows the text at any change (expandedPaste).
    Timer {
        id: copied
        interval: 10
        onTriggered: {
            if (ClipboardHistory.reused)
                keyboard.expandedPaste = false
            view._renew()
        }
    }
    Connections {
        target: Clipboard
        onTextChanged: copied.restart()
    }
    Connections {
        target: MInputMethodQuick
        onFocusTargetChanged: view._renew()
    }
    Connections {
        target: keyboard
        onExpandedPasteChanged: if (!keyboard.expandedPaste) view.toRest()
    }
}
