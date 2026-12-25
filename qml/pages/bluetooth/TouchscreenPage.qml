import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."

// Touchscreens: on/off and the display they belong to (KWin input devices)
SettingsPage {
    id: page
    crumbs: ["Bluetooth & devices", "Touchscreen"]
    readonly property var outputs: (Backend.outputs || []).map(d => d.name)

    Component.onCompleted: { Backend.refreshInputDevices(); Backend.reloadOutputs() }

    FText { visible: Backend.touchDevices.length === 0; text: "No touchscreen found"; color: Theme.textSecondary }
    Repeater {
        model: Backend.touchDevices
        delegate: ExpanderCard {
            id: card
            required property var modelData
            icon: "fl:tap_single_20_regular"
            title: modelData.name
            expanded: true
            headerControls: [ FluentToggle { checked: card.modelData.enabled !== false; onToggled: (c) => Backend.setInputProperty("touch", "enabled", c) } ]
            ExpanderRow {
                title: "Display"
                description: "The display this touchscreen is part of"
                divider: false
                FluentCombo {
                    minWidth: 200
                    model: ["Automatic"].concat(page.outputs)
                    currentIndex: Math.max(0, page.outputs.indexOf(card.modelData.outputName || "") + 1)
                    onActivated: (i) => Backend.setInputProperty("touch", "outputName", i ? page.outputs[i - 1] : "")
                }
            }
        }
    }
    SectionHeader { text: "Related settings" }
    SettingsCard { icon: "fl:border_outside_20_regular"; title: "Swipes from the screen edge"; clickable: true; onClicked: Router.open("pages/system/ScreenEdgesPage.qml", {}) }
    SettingsCard { icon: "fl:keyboard_20_regular"; title: "Touch keyboard"; clickable: true; onClicked: Router.open("pages/time_language/TouchKeyboardPage.qml", {}) }
}
