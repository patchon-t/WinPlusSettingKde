import QtQuick
import QtQuick.Layouts
import WinSettings
import "."

// Win11 InfoBar with the outcome of the last action (Backend.plmResult). Hides after a few seconds.
Rectangle {
    id: bar
    property bool ok: true
    property string message
    property bool showSuccess: true
    property bool open: false

    Layout.fillWidth: true
    implicitHeight: open ? 48 : 0
    visible: implicitHeight > 0
    clip: true
    radius: Theme.radius
    color: ok ? (Theme.dark ? "#393d1b" : "#dff6dd") : (Theme.dark ? "#442726" : "#fde7e9")
    border.color: Theme.cardBorder
    Behavior on implicitHeight { NumberAnimation { duration: Theme.durFast
        easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.decelerate } }

    Connections {
        target: Backend
        function onPlmResult(ok, message) {
            if (ok && !bar.showSuccess)
                return
            bar.ok = ok
            bar.message = message
            bar.open = true
            hide.restart()
        }
    }
    Timer { id: hide; interval: 6000; onTriggered: bar.open = false }

    RowLayout {
        width: parent.width
        height: 48
        spacing: 12
        Icon {
            Layout.leftMargin: 16
            name: bar.ok ? "fl:checkmark_circle_20_regular" : "fl:error_circle_20_regular"
            size: 20
        }
        FText { text: bar.message; Layout.fillWidth: true; elide: Text.ElideRight }
        IconButton { icon: "fl:dismiss_20_regular"; Layout.rightMargin: 8; onClicked: bar.open = false }
    }
}
