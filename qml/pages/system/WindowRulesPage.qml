import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."

// Rules that change how certain windows open and behave
SettingsPage {
    id: page
    crumbs: ["System", "Multitasking", "Window rules"]
    property bool waiting: false
    readonly property string base: "pages/system/"

    function openRule(id) { Router.open(base + "WindowRulePage.qml", { ruleId: id }) }

    Component.onCompleted: Backend.refreshPlmRules()

    Connections {
        target: Backend
        enabled: page.waiting
        function onPlmWindowDetected(w) {
            page.waiting = false
            const cls = String(w.resourceClass || "")
            if (cls)
                page.openRule(Backend.plmAddRule({ Description: "Settings for " + cls, wmclass: cls, wmclassmatch: 1 }))
        }
    }

    SettingsCard {
        icon: "fl:window_wrench_20_regular"
        title: "Add a rule"
        description: page.waiting ? "Click the window the rule is for. Press Esc to cancel"
                                  : "Pick an open window, or start with an empty rule"
        FluentButton { text: "Empty rule"; enabled: !page.waiting
            onClicked: page.openRule(Backend.plmAddRule({ Description: "New rule", Enabled: "false" })) }
        FluentButton { text: "Pick a window"; accent: true; enabled: !page.waiting
            onClicked: { page.waiting = true; Backend.plmDetectWindow() } }
    }

    SectionHeader { text: "Rules" }
    FText { visible: Backend.plmRules.length === 0; text: "No rules yet"; color: Theme.textSecondary }
    Repeater {
        model: Backend.plmRules.map(r => r.id)
        delegate: SettingsCard {
            id: card
            required property string modelData
            required property int index
            readonly property var rule: Backend.plmRules.find(r => r.id === modelData) || ({ name: "", enabled: false, data: {} })
            icon: "fl:window_settings_20_regular"
            title: rule.name
            description: rule.data.wmclass ? "For " + rule.data.wmclass : "For every window that matches"
            clickable: true
            onClicked: page.openRule(modelData)
            IconButton { icon: "fl:arrow_up_20_regular"; enabled: card.index > 0; onClicked: Backend.plmMoveRule(card.modelData, -1) }
            IconButton { icon: "fl:arrow_down_20_regular"; enabled: card.index < Backend.plmRules.length - 1; onClicked: Backend.plmMoveRule(card.modelData, 1) }
            FluentToggle { checked: card.rule.enabled; onToggled: (c) => Backend.plmSetRule(card.modelData, { Enabled: c ? "true" : "false" }) }
        }
    }
    FText {
        visible: Backend.plmRules.length > 1
        text: "When two rules set the same thing, the one higher in the list wins."
        color: Theme.textSecondary
        font.pixelSize: Theme.fontCaption
        Layout.topMargin: 4
    }
}
