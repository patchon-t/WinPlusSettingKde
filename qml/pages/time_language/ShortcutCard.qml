import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."

// One action: its name and its keys drawn as key caps
SettingsCard {
    id: card
    property var action: ({ id: "", name: "", keys: [], defaults: [] })
    title: action.name
    clickable: true
    chevron: false

    Repeater {
        model: card.action.keys
        delegate: Rectangle {
            id: cap
            required property var modelData
            implicitHeight: 26
            implicitWidth: label.implicitWidth + 16
            radius: Theme.radius
            color: Theme.controlBg
            border.color: Theme.controlBorder
            FText { id: label; anchors.centerIn: parent; text: cap.modelData.text; font.pixelSize: Theme.fontCaption }
        }
    }
    FText { visible: card.action.keys.length === 0; text: "None"; color: Theme.textSecondary }
}
