import QtQuick 2.15
// Silica's BackgroundItem: a MouseArea that can be highlighted.
MouseArea {
    property bool highlighted: pressed
    property bool down: pressed
    property QtObject palette: QtObject { property color primaryColor: "white"; property color secondaryColor: "gray" }
}
