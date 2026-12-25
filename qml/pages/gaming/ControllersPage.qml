import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."

// Live test for game controllers: sticks, triggers and buttons
SettingsPage {
    id: page
    crumbs: ["Gaming", "Game controllers"]
    property int current: 0
    readonly property var pads: Backend.plmPads
    readonly property var axes: Backend.plmPadState.axes || []
    readonly property var buttons: Backend.plmPadState.buttons || []

    function reopen() { Backend.plmOpenPad(pads.length ? pads[Math.min(current, pads.length - 1)].id : "") }
    onPadsChanged: reopen()
    Component.onCompleted: { Backend.refreshPlmPads(); reopen() }
    Component.onDestruction: Backend.plmOpenPad("")
    Timer { interval: 2000; running: page.visible; repeat: true; onTriggered: Backend.refreshPlmPads() }

    component Stick: Rectangle {
        property real px: 0
        property real py: 0
        implicitWidth: 120
        implicitHeight: 120
        radius: 60
        color: Theme.controlBg
        border.color: Theme.strongStroke
        Rectangle {
            width: 24
            height: 24
            radius: 12
            color: Theme.accent
            x: 48 + parent.px * 46
            y: 48 + parent.py * 46
        }
    }

    SettingsCard {
        icon: "fl:xbox_controller_20_regular"
        title: "Controller"
        description: page.pads.length ? "" : "Connect a controller with USB or Bluetooth"
        FluentCombo {
            visible: page.pads.length > 0
            minWidth: 260
            model: page.pads.map(p => p.name)
            currentIndex: Math.min(page.current, page.pads.length - 1)
            onActivated: (i) => { page.current = i; page.reopen() }
        }
    }
    ColumnLayout {
        visible: page.pads.length > 0
        Layout.fillWidth: true
        spacing: 4
        SectionHeader { text: "Sticks and triggers" }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: axesFlow.implicitHeight + 40
            radius: Theme.radius
            color: Theme.cardBg
            border.color: Theme.cardBorder
            Flow {
                id: axesFlow
                anchors.fill: parent
                anchors.margins: 20
                spacing: 24
                Repeater {
                    model: Math.ceil(page.axes.length / 2)
                    delegate: ColumnLayout {
                        id: st
                        required property int index
                        readonly property real ax: page.axes[index * 2] || 0
                        readonly property real ay: page.axes[index * 2 + 1] || 0
                        spacing: 6
                        Stick { px: st.ax; py: st.ay }
                        FText { text: Math.round(st.ax * 100) + "%, " + Math.round(st.ay * 100) + "%"; font.pixelSize: Theme.fontCaption
                            color: Theme.textSecondary; Layout.alignment: Qt.AlignHCenter }
                    }
                }
            }
        }
        SectionHeader { text: "Buttons" }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: page.buttons.length
                delegate: Rectangle {
                    id: btn
                    required property int index
                    readonly property bool down: page.buttons[index] === 1
                    width: 40
                    height: 40
                    radius: 20
                    color: down ? Theme.accent : Theme.controlBg
                    border.color: Theme.controlBorder
                    Behavior on color { ColorAnimation { duration: Theme.durFaster } }
                    FText { anchors.centerIn: parent; text: btn.index + 1; color: btn.down ? Theme.textOnAccent : Theme.text }
                }
            }
        }
    }
}
