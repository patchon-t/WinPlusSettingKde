import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."

// What Plasma's search (Start menu and the search bar) looks through
SettingsPage {
    id: page
    crumbs: ["Privacy & security", "Plasma search"]

    Component.onCompleted: Backend.refreshPlmRunners()

    CfgRows {
        defaults: ({ file: "krunnerrc", group: "General" })
        rows: [
            { type: "combo", icon: "fl:search_20_regular", title: "Search bar position", key: "FreeFloating", def: "false", labels: ["Top of the screen", "Center of the screen"], values: ["false", "true"] },
            { type: "toggle", icon: "fl:history_20_regular", title: "Keep my last search when I reopen the search bar", key: "RetainPriorSearch", def: "true" }
        ]
    }
    SettingsCard {
        icon: "fl:search_info_20_regular"
        title: "Search history"
        clickable: true
        onClicked: Router.open("pages/privacy/SearchPermissionsPage.qml", {})
    }

    SectionHeader { text: "Search results" }
    FText { text: "Results from pinned sources come first."; color: Theme.textSecondary; Layout.bottomMargin: 4 }
    Repeater {
        model: Backend.plmRunners.map(r => r.id)
        delegate: SettingsCard {
            id: card
            required property string modelData
            readonly property var run: Backend.plmRunners.find(r => r.id === modelData) || ({ name: "", desc: "", icon: "", enabled: false, favorite: false })
            icon: run.icon || "fl:search_20_regular"
            title: run.name
            description: run.desc
            IconButton {
                icon: card.run.favorite ? "fl:pin_20_filled" : "fl:pin_20_regular"
                enabled: card.run.enabled
                onClicked: Backend.plmSetRunnerFavorite(card.modelData, !card.run.favorite)
            }
            FluentToggle { checked: card.run.enabled; onToggled: (c) => Backend.plmSetRunner(card.modelData, c) }
        }
    }
}
