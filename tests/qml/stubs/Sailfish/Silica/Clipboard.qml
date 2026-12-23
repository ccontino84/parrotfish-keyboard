pragma Singleton
import QtQuick 2.15
// Silica's Clipboard; the tests set its text beside Qt's own clipboard.
QtObject {
    property string text
    readonly property bool hasText: text !== ""
}
