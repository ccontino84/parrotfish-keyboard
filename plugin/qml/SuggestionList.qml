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
// in its margin, the ListView its content.
import QtQuick 2.6
import Sailfish.Silica 1.0
import com.meego.maliitquick 1.0
import Parrotfish.Keyboard 1.0

SilicaFlickable {
    id: view

    property bool stacked
    property Item handler
    property bool canRemove
    property alias model: list.model
    property alias delegate: list.delegate
    property alias count: list.count
    property alias showRemoveButton: list.showRemoveButton

    signal predictionsChanged()

    // 0 is where the suggestions start.
    readonly property real _position: stacked ? contentY : contentX
    readonly property real _size: stacked ? height : width
    readonly property real _suggestions: stacked ? list.contentHeight : list.contentWidth
    readonly property real _rest: {
        var button = -clipboard.buttonLength
        return _pastButton ? Math.max(button, Math.min(0, _suggestions - _size)) : button
    }
    readonly property bool _more: clipboard.olderLength > 0
    // The oldest entry's text, after its padding, is out of sight.
    readonly property bool _olderHidden: _more && _position + (stacked ? topMargin : leftMargin) > Theme.paddingLarge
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

    // Room for the arrow.
    anchors.leftMargin: _more && !stacked ? Theme.paddingLarge : 0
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

    // Older entries that way.
    Icon {
        parent: view.parent
        x: view.stacked ? (view.width - width) / 2 : (view.anchors.leftMargin - width) / 2
        y: view.stacked ? 0 : (view.height - height) / 2
        z: 1
        width: Math.round(Theme.iconSizeSmall * 0.6)
        height: width
        rotation: view.stacked ? 180 : 90
        source: "image://theme/icon-s-arrow"
        color: Theme.secondaryColor
        visible: view.visible && opacity > 0
        opacity: view._olderHidden ? 1 : 0
        Behavior on opacity { FadeAnimation { duration: 100 } }
    }

    ClipboardItems {
        id: clipboard

        x: view.stacked ? 0 : -width
        y: view.stacked ? -height : 0
        width: view.stacked ? view.width : length
        height: view.stacked ? length : view.height
        stacked: view.stacked
        shownFrom: view._position + length
        shownTo: shownFrom + view._size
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

    ListView {
        id: list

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
