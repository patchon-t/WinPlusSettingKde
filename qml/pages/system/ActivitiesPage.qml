import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."
import "../accounts"

// Plasma activities: separate sets of windows, wallpapers and recent files
SettingsPage {
    id: page
    crumbs: ["System", "Multitasking", "Activities"]
    property string removing: ""

    Component.onCompleted: { Backend.refreshPlmActivities(); if (!Backend.plmShortcuts.length) Backend.refreshPlmShortcuts() }

    SettingsCard {
        icon: "fl:add_20_regular"
        title: "Add an activity"
        description: "Use one for school and another for gaming, each with its own windows and wallpaper"
        FluentButton { text: "Add"; accent: true; enabled: Backend.plmActivities.length > 0; onClicked: add.open() }
    }
    InputDialog { id: add; title: "New activity"; placeholder: "Name"; acceptText: "Create"; onSubmitted: (v) => Backend.plmAddActivity(v) }

    SectionHeader { text: "Your activities" }
    FText { visible: Backend.plmActivities.length === 0; text: "Plasma's activity service isn't running"; color: Theme.textSecondary }
    Repeater {
        model: Backend.plmActivities.map(a => a.id)
        delegate: ExpanderCard {
            id: ac
            required property string modelData
            readonly property var act: Backend.plmActivities.find(a => a.id === modelData) || ({ name: "", desc: "", icon: "", private: false })
            readonly property var shortcut: {
                const c = Backend.plmShortcuts.find(x => x.id === "ActivityManager")
                return c ? c.actions.find(a => a.id === "switch-to-activity-" + modelData) || null : null
            }
            icon: act.icon || "fl:squares_nested_20_regular"
            title: act.name
            description: modelData === Backend.plmActivity ? "In use now" : act.desc
            headerControls: [
                FluentButton { text: "Switch"; enabled: ac.modelData !== Backend.plmActivity; onClicked: Backend.plmSwitchActivity(ac.modelData) }
            ]
            ExpanderRow {
                title: "Name"
                divider: false
                SysTextBox { implicitWidth: 260; text: ac.act.name; onEditingFinished: if (text && text !== ac.act.name) Backend.plmSetActivity(ac.modelData, "name", text) }
            }
            ExpanderRow {
                title: "Description"
                SysTextBox { implicitWidth: 260; text: ac.act.desc; onEditingFinished: if (text !== ac.act.desc) Backend.plmSetActivity(ac.modelData, "desc", text) }
            }
            ExpanderRow {
                title: "Icon"
                description: "Name of an icon from your icon theme"
                SysTextBox { implicitWidth: 260; text: ac.act.icon; placeholderText: "applications-games"; onEditingFinished: if (text !== ac.act.icon) Backend.plmSetActivity(ac.modelData, "icon", text) }
            }
            ExpanderRow {
                title: "Private"
                description: "Don't remember the files and apps used in this activity"
                FluentToggle { checked: ac.act.private; onToggled: (c) => Backend.plmSetActivityPrivate(ac.modelData, c) }
            }
            ExpanderRow {
                title: "Keep the screen on"
                SysCfgToggle { cfgFile: "powerdevilrc"; cfgGroup: "Activities/" + ac.modelData; cfgKey: "InhibitScreenManagement" }
            }
            ExpanderRow {
                title: "Keep the computer awake"
                SysCfgToggle { cfgFile: "powerdevilrc"; cfgGroup: "Activities/" + ac.modelData; cfgKey: "InhibitSuspend" }
            }
            ExpanderRow {
                title: "Shortcut"
                visible: ac.shortcut !== null
                FText { text: ac.shortcut && ac.shortcut.keys.length ? ac.shortcut.keys.map(k => k.text).join(", ") : "None"; color: Theme.textSecondary }
                FluentButton { text: "Change"; onClicked: Router.open("pages/time_language/ShortcutGroupPage.qml", { component: "ActivityManager", componentName: "Activity manager" }) }
            }
            ExpanderRow {
                title: "Delete this activity"
                FluentButton {
                    text: "Delete"
                    enabled: Backend.plmActivities.length > 1
                    onClicked: { page.removing = ac.modelData; del.title = "Delete " + ac.act.name + "?"; del.open() }
                }
            }
        }
    }
    AccDialog {
        id: del
        message: "Its windows stay open. Its wallpaper and widgets are removed."
        acceptText: "Delete"
        onConfirmed: Backend.plmRemoveActivity(page.removing)
    }
}
