import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."
import "../apps"
import "../../data/plasma_specs.js" as Specs

// Every KWin effect with its switch; effects with options get a settings button
SettingsPage {
    id: page
    crumbs: ["Personalization", "Desktop effects"]
    property string filter: ""
    property bool showInternal: false

    readonly property var groups: {
        const q = filter.toLowerCase(), out = [], at = {}
        for (const e of Backend.plmEffects) {
            if (e.internal && !showInternal)
                continue
            if (q && (e.name + " " + e.desc).toLowerCase().indexOf(q) < 0)
                continue
            if (!(e.category in at)) {
                at[e.category] = out.length
                out.push({ title: e.category, ids: [] })
            }
            out[at[e.category]].ids.push(e.id)
        }
        return out
    }
    readonly property var byId: {
        const m = {}
        for (const e of Backend.plmEffects) m[e.id] = e
        return m
    }
    // names only change when the list does, so toggles keep their animation
    readonly property string groupsKey: JSON.stringify(groups)
    property var shownGroups: []
    onGroupsKeyChanged: shownGroups = JSON.parse(groupsKey)

    Component.onCompleted: Backend.refreshPlmEffects()

    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        spacing: 12
        AppsSearch { Layout.preferredWidth: 300; placeholderText: "Search effects"; onTextChanged: page.filter = text }
        Item { Layout.fillWidth: true }
        FText { text: "Show built-in system effects"; color: Theme.textSecondary }
        FluentToggle { showLabel: false; checked: page.showInternal; onToggled: (c) => page.showInternal = c }
    }
    FText {
        visible: page.shownGroups.length === 0
        text: page.filter ? "No effects found" : "Desktop effects need KWin, Plasma's window manager"
        color: Theme.textSecondary
    }

    Repeater {
        model: page.shownGroups
        delegate: ColumnLayout {
            id: grp
            required property var modelData
            Layout.fillWidth: true
            spacing: 4
            SectionHeader { text: grp.modelData.title }
            Repeater {
                model: grp.modelData.ids
                delegate: SettingsCard {
                    id: card
                    required property string modelData
                    readonly property var fx: page.byId[modelData] || ({ name: "", desc: "", enabled: false, exclusive: "" })
                    icon: "fl:sparkle_20_regular"
                    title: fx.name
                    description: fx.desc
                    IconButton {
                        visible: !!Specs.effects[card.modelData]
                        icon: "fl:settings_20_regular"
                        onClicked: Router.open("CfgPage.qml", { spec: "effect:" + card.modelData, pageTitle: card.fx.name })
                    }
                    FluentToggle {
                        checked: card.fx.enabled
                        onToggled: (c) => Backend.plmSetEffect(card.modelData, c)
                    }
                }
            }
        }
    }
}
