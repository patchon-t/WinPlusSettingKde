import QtQuick
import QtQuick.Layouts
import WinSettings
import "."
import "data/plasma_specs.js" as Specs

// A settings page drawn from data/plasma_specs.js. props: { spec: "<id>", pageTitle? }
SettingsPage {
    id: page
    property string spec
    property string pageTitle
    readonly property var def: Specs.get(spec) || { title: "", trail: [], groups: [] }
    crumbs: def.trail.concat([pageTitle || def.title])

    Component.onCompleted: Backend.sysCfgReload()

    FText {
        visible: text.length > 0
        text: page.def.desc || page.def.note || ""
        color: Theme.textSecondary
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        Layout.bottomMargin: 8
    }
    Repeater {
        model: page.def.groups
        delegate: ColumnLayout {
            id: grp
            required property var modelData
            Layout.fillWidth: true
            spacing: 4
            SectionHeader { text: grp.modelData.title || ""; visible: text.length > 0 }
            CfgRows { rows: grp.modelData.rows; defaults: page.def }
        }
    }
}
