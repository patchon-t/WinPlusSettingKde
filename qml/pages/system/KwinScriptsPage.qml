import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import WinSettings
import "../.."
import "../accounts"

// KWin scripts: small add-ons that change how windows behave
SettingsPage {
    id: page
    crumbs: ["System", "Multitasking", "Window scripts"]
    property string removing: ""

    Component.onCompleted: Backend.refreshPlmScripts()

    ResultBar {}
    SettingsCard {
        icon: "fl:script_20_regular"
        title: "Install a script"
        description: "Choose a .kwinscript file. Only install scripts you trust: they can control every window"
        FluentButton { text: "Browse files"; onClicked: file.open() }
    }
    FileDialog {
        id: file
        title: "Install a KWin script"
        nameFilters: ["KWin scripts (*.kwinscript *.zip)"]
        onAccepted: Backend.plmInstallScript(selectedFile)
    }

    SectionHeader { text: "Installed scripts" }
    FText { visible: Backend.plmScripts.length === 0; text: "No scripts installed"; color: Theme.textSecondary }
    Repeater {
        model: Backend.plmScripts.map(s => s.id)
        delegate: SettingsCard {
            id: card
            required property string modelData
            readonly property var script: Backend.plmScripts.find(s => s.id === modelData) || ({ name: "", desc: "", enabled: false, user: false })
            icon: "fl:window_settings_20_regular"
            title: script.name
            description: script.desc
            IconButton {
                visible: card.modelData === "videowall"
                icon: "fl:settings_20_regular"
                onClicked: Router.open("CfgPage.qml", { spec: "videowall" })
            }
            IconButton {
                visible: card.script.user
                icon: "fl:delete_20_regular"
                onClicked: { page.removing = card.modelData; ask.title = "Remove " + card.script.name + "?"; ask.open() }
            }
            FluentToggle { checked: card.script.enabled; onToggled: (c) => Backend.plmSetScript(card.modelData, c) }
        }
    }
    AccDialog {
        id: ask
        message: "The script is deleted from this computer."
        acceptText: "Remove"
        onConfirmed: Backend.plmRemoveScript(page.removing)
    }
}
