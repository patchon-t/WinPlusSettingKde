import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."
import "../accounts"
import "../apps"
import "../system"

// Every keyboard shortcut of Plasma and the apps, grouped by owner
SettingsPage {
    id: page
    crumbs: ["Time & language", "Typing", "Keyboard shortcuts"]
    property string filter: ""
    readonly property string base: "pages/time_language/"

    readonly property var hits: {
        const q = filter.toLowerCase().trim(), out = []
        if (q.length < 2)
            return out
        for (const c of Backend.plmShortcuts)
            for (const a of c.actions)
                if ((a.name + " " + a.keys.map(k => k.text).join(" ")).toLowerCase().indexOf(q) >= 0 && out.length < 40)
                    out.push({ component: c.id, owner: c.name, action: a })
        return out
    }
    function count(c) {
        const n = c.actions.filter(a => a.keys.length).length
        return n + (n === 1 ? " shortcut set" : " shortcuts set")
    }

    Component.onCompleted: Backend.refreshPlmShortcuts()

    ResultBar {}
    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        spacing: 8
        AppsSearch { Layout.preferredWidth: 320; placeholderText: "Search by action or key, e.g. Meta+D"; onTextChanged: page.filter = text }
        Item { Layout.fillWidth: true }
        FluentButton { text: "Add an app"; onClicked: { pick.found = Backend.plmApps(); pick.currentIndex = -1; apps.open() } }
        FluentButton { text: "Add a command"; accent: true; onClicked: { cmd.text = ""; cmdName.text = ""; add.open() } }
    }
    FText {
        visible: !Backend.plmShortcutsLoading && !Backend.plmShortcutsAvailable
        text: "Plasma's shortcut service isn't running, so only the shortcuts inside apps are shown"
        color: Theme.textSecondary
    }

    // ---- search results
    Repeater {
        model: page.hits
        delegate: ShortcutCard {
            id: hit
            required property var modelData
            action: modelData.action
            description: modelData.owner
            onClicked: dlg.edit(hit.modelData.component, hit.modelData.action)
        }
    }
    FText { visible: page.filter.trim().length > 1 && page.hits.length === 0; text: "No shortcuts found"; color: Theme.textSecondary }

    // ---- owners
    Repeater {
        model: page.filter.trim().length > 1 ? [] : [
            { kind: "command", title: "Commands", icon: "fl:window_console_20_regular" },
            { kind: "system", title: "Plasma", icon: "fl:window_settings_20_regular" },
            { kind: "app", title: "Apps", icon: "fl:apps_20_regular" },
            { kind: "standard", title: "Inside every KDE app", icon: "fl:keyboard_20_regular" }
        ]
        delegate: ColumnLayout {
            id: grp
            required property var modelData
            readonly property var comps: Backend.plmShortcuts.filter(c => c.kind === modelData.kind)
            Layout.fillWidth: true
            visible: comps.length > 0
            spacing: 4
            SectionHeader { text: grp.modelData.title }
            Repeater {
                model: grp.comps
                delegate: SettingsCard {
                    id: cc
                    required property var modelData
                    icon: modelData.icon || grp.modelData.icon
                    title: modelData.name
                    description: page.count(modelData)
                    clickable: true
                    onClicked: Router.open(page.base + "ShortcutGroupPage.qml", { component: cc.modelData.id, componentName: cc.modelData.name })
                }
            }
        }
    }

    ShortcutDialog { id: dlg }
    AccDialog {
        id: add
        title: "Add a command"
        message: "Run a command or script with a keyboard shortcut."
        acceptText: "Add"
        acceptEnabled: cmd.text.trim().length > 0
        onShown: cmd.forceActiveFocus()
        onConfirmed: Backend.plmAddCommand(cmd.text, cmdName.text)
        SysTextBox { id: cmd; Layout.fillWidth: true; placeholderText: "Command, e.g. konsole --new-tab" }
        SysTextBox { id: cmdName; Layout.fillWidth: true; placeholderText: "Name (optional)" }
    }
    AccDialog {
        id: apps
        title: "Add an app"
        message: "Choose an app to open with a keyboard shortcut."
        acceptText: "Add"
        acceptEnabled: pick.currentIndex >= 0
        onConfirmed: { const a = pick.found[pick.currentIndex]; Backend.plmAddShortcutApp(a.id, a.name) }
        FluentCombo {
            id: pick
            property var found: []
            autoSelect: true
            currentIndex: -1
            Layout.fillWidth: true
            model: found.map(a => a.name)
        }
    }
}
