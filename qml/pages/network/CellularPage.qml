import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."
import "../accounts"
import "../system"

// Mobile broadband: modem status, data on/off and access points (ModemManager + NetworkManager)
SettingsPage {
    id: page
    crumbs: ["Network & internet", "Cellular"]
    property string removing: ""

    Component.onCompleted: Backend.refreshPlmModems()

    ResultBar { showSuccess: false }
    FText { visible: Backend.plmModems.length === 0; text: "No cellular modem found"; color: Theme.textSecondary }
    SettingsCard {
        icon: "fl:cellular_data_1_20_regular"
        title: "Cellular data"
        enabled: Backend.plmModems.length > 0
        FluentToggle { checked: Backend.plmWwan; onToggled: (c) => Backend.plmSetWwan(c) }
    }
    Repeater {
        model: Backend.plmModems
        delegate: ExpanderCard {
            id: mo
            required property var modelData
            icon: "fl:sim_20_regular"
            title: modelData.operator || modelData.name
            description: modelData.state
            expanded: true
            Repeater {
                model: [["Modem", mo.modelData.name], ["Signal", mo.modelData.signal ? mo.modelData.signal + "%" : ""], ["Network type", mo.modelData.tech], ["IMEI", mo.modelData.imei]].filter(r => r[1])
                delegate: ExpanderRow {
                    id: inf
                    required property var modelData
                    required property int index
                    divider: index > 0
                    title: modelData[0]
                    FText { text: inf.modelData[1]; color: Theme.textSecondary }
                }
            }
        }
    }

    SectionHeader { text: "Access points (APN)" }
    SettingsCard {
        icon: "fl:add_20_regular"
        title: "Add an APN"
        description: "Your mobile operator can tell you its name"
        FluentButton { text: "Add APN"; onClicked: { nm.text = ""; apn.text = ""; add.open() } }
    }
    Repeater {
        model: Backend.plmMobileProfiles
        delegate: ExpanderCard {
            id: pr
            required property var modelData
            icon: "fl:cellular_data_1_20_regular"
            title: modelData.name
            description: modelData.active ? "Connected" : modelData.apn
            headerControls: [ FluentButton { text: pr.modelData.active ? "Disconnect" : "Connect"; onClicked: Backend.plmConnectMobile(pr.modelData.uuid, !pr.modelData.active) } ]
            ExpanderRow {
                title: "Data roaming"
                description: "Use data when you're outside your operator's network. This can cost extra"
                divider: false
                FluentToggle { checked: pr.modelData.roaming; onToggled: (c) => Backend.plmSetRoaming(pr.modelData.uuid, c) }
            }
            ExpanderRow {
                title: "Remove this APN"
                FluentButton { text: "Remove"; onClicked: { page.removing = pr.modelData.uuid; del.title = "Remove " + pr.modelData.name + "?"; del.open() } }
            }
        }
    }
    AccDialog {
        id: add
        title: "Add an APN"
        acceptText: "Add"
        acceptEnabled: nm.text.trim().length > 0 && apn.text.trim().length > 0
        onShown: nm.forceActiveFocus()
        onConfirmed: Backend.plmAddMobile(nm.text.trim(), apn.text.trim())
        SysTextBox { id: nm; Layout.fillWidth: true; placeholderText: "Name" }
        SysTextBox { id: apn; Layout.fillWidth: true; placeholderText: "APN, e.g. internet" }
    }
    AccDialog { id: del; message: "You need its name to add it again."; acceptText: "Remove"; onConfirmed: Backend.plmRemoveMobile(page.removing) }
}
