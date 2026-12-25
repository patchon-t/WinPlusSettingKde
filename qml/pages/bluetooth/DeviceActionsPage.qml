import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."
import "../accounts"
import "../system"

// Actions offered when a drive, phone or camera is connected
SettingsPage {
    id: page
    crumbs: ["Bluetooth & devices", "AutoPlay", "Device actions"]
    property string removing: ""
    readonly property var kinds: [
        { name: "Drives and memory cards", rule: "[ IS StorageVolume AND StorageVolume.ignored == false ]" },
        { name: "Cameras", rule: "[ IS Camera ]" },
        { name: "Phones and media players", rule: "[ IS PortableMediaPlayer ]" },
        { name: "CDs and DVDs", rule: "[ IS OpticalDisc ]" }
    ]
    function kindOf(a) {
        const k = kinds.find(k => k.rule === a.predicate)
        return k ? "For " + k.name.toLowerCase() : a.exec
    }

    Component.onCompleted: Backend.refreshPlmDeviceActions()

    ResultBar {}
    SettingsCard {
        icon: "fl:add_20_regular"
        title: "Add an action"
        description: "Run a program when you choose it for a connected device"
        FluentButton { text: "Add"; accent: true; onClicked: { nameBox.text = ""; cmdBox.text = ""; add.open() } }
    }
    SectionHeader { text: "Actions" }
    FText { visible: Backend.plmDeviceActions.length === 0; text: "No actions found"; color: Theme.textSecondary }
    Repeater {
        model: Backend.plmDeviceActions
        delegate: SettingsCard {
            id: card
            required property var modelData
            icon: modelData.icon || "fl:play_circle_20_regular"
            title: modelData.name
            description: page.kindOf(modelData)
            IconButton {
                visible: card.modelData.custom
                icon: "fl:delete_20_regular"
                onClicked: { page.removing = card.modelData.id; del.title = "Delete " + card.modelData.name + "?"; del.open() }
            }
        }
    }
    AccDialog {
        id: add
        title: "Add an action"
        acceptText: "Add"
        acceptEnabled: nameBox.text.trim().length > 0 && cmdBox.text.trim().length > 0
        onShown: nameBox.forceActiveFocus()
        onConfirmed: Backend.plmAddDeviceAction(nameBox.text, cmdBox.text, page.kinds[kind.currentIndex].rule)
        SysTextBox { id: nameBox; Layout.fillWidth: true; placeholderText: "Name, e.g. Back up photos" }
        SysTextBox { id: cmdBox; Layout.fillWidth: true; placeholderText: "Command (%f is replaced by the folder)" }
        FluentCombo { id: kind; autoSelect: true; Layout.fillWidth: true; model: page.kinds.map(k => k.name) }
    }
    AccDialog { id: del; message: "The action is removed for your account."; acceptText: "Delete"; onConfirmed: Backend.plmRemoveDeviceAction(page.removing) }
}
