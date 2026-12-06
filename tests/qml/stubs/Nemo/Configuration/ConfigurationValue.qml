import QtQuick 2.15
// Changed only when its own key's value changes, as dconf notifies.
QtObject {
    property string key
    property var defaultValue
    property var value: defaultValue

    function _sync() {
        var v = Dconf.values[key] !== undefined ? Dconf.values[key] : defaultValue
        if (v !== value)
            value = v
    }

    property Connections _dconf: Connections {
        target: Dconf
        function onValuesChanged() { _sync() }
    }
    Component.onCompleted: _sync()
}
