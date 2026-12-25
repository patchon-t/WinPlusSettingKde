import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."
import "../accounts"

// The shortcuts of one app, command or Plasma part
SettingsPage {
    id: page
    property string component
    property string componentName
    crumbs: ["Time & language", "Typing", "Keyboard shortcuts", componentName]

    readonly property var comp: Backend.plmShortcuts.find(c => c.id === component) || null
    readonly property var actions: comp ? comp.actions.filter(a => a.keys.length).concat(comp.actions.filter(a => !a.keys.length)) : []
    property int shown: 20           // KWin has 150+ actions: add them in steps so the page opens at once
    property var order: []           // keep the order while keys are edited
    property bool gone: false

    onActionsChanged: {
        const ids = actions.map(a => a.id)
        if (order.length !== ids.length)
            order = ids
    }
    onCompChanged: if (gone && !comp) Router.back()
    Component.onCompleted: { if (!Backend.plmShortcuts.length) Backend.refreshPlmShortcuts() }
    Timer { interval: 60; repeat: true; running: page.shown < page.order.length; onTriggered: page.shown += 20 }

    ResultBar {}
    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        visible: page.comp !== null
        Item { Layout.fillWidth: true }
        FluentButton { text: "Reset all to default"; onClicked: reset.open() }
        FluentButton {
            visible: page.comp !== null && (page.comp.kind === "command" || page.comp.kind === "app")
            text: "Remove"
            onClicked: remove.open()
        }
    }
    FText { visible: page.comp === null && !Backend.plmShortcutsLoading; text: "No shortcuts found"; color: Theme.textSecondary }

    Repeater {
        model: Math.min(page.shown, page.order.length)
        delegate: ShortcutCard {
            required property int index
            action: page.actions.find(a => a.id === page.order[index]) || ({ id: "", name: "", keys: [], defaults: [] })
            onClicked: dlg.edit(page.component, action)
        }
    }

    ShortcutDialog { id: dlg }
    AccDialog {
        id: reset
        title: "Reset these shortcuts?"
        message: "All shortcuts of " + page.componentName + " go back to their defaults."
        acceptText: "Reset"
        onConfirmed: Backend.plmResetComponent(page.component)
    }
    AccDialog {
        id: remove
        title: "Remove " + page.componentName + "?"
        message: page.comp && page.comp.kind === "command" ? "The command and its shortcut are deleted." : "Its shortcuts are turned off. The app stays installed."
        acceptText: "Remove"
        onConfirmed: { page.gone = true; Backend.plmRemoveComponent(page.component) }
    }
}
