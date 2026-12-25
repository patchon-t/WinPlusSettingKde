import QtQuick
import QtQuick.Layouts
import WinSettings
import "."

// Cards (or expanders) for a list of rows from data/plasma_specs.js
ColumnLayout {
    id: list
    property var rows: []
    property var defaults: ({})
    Layout.fillWidth: true
    spacing: 4

    // `when` rows are only usable while another key has a certain value
    function rowEnabled(r) {
        const w = r.when
        if (!w)
            return true
        Backend.sysCfgRev
        const v = Backend.sysCfg(w.file || r.file || defaults.file, w.group || r.group || defaults.group, w.key, w.def)
        return w.is !== undefined ? v === w.is : v !== w.not
    }

    Repeater {
        model: list.rows
        delegate: Loader {
            id: cell
            required property var modelData
            Layout.fillWidth: true
            sourceComponent: modelData.rows ? expander : card

            Component {
                id: card
                SettingsCard {
                    icon: cell.modelData.icon || ""
                    title: cell.modelData.title
                    description: cell.modelData.desc || ""
                    enabled: list.rowEnabled(cell.modelData)
                    CfgControl { row: cell.modelData; defaults: list.defaults }
                }
            }
            Component {
                id: expander
                ExpanderCard {
                    icon: cell.modelData.icon || ""
                    title: cell.modelData.title
                    description: cell.modelData.desc || ""
                    expanded: !!cell.modelData.expanded
                    Repeater {
                        model: cell.modelData.rows
                        delegate: ExpanderRow {
                            id: sub
                            required property var modelData
                            required property int index
                            divider: index > 0
                            title: modelData.title
                            description: modelData.desc || ""
                            enabled: list.rowEnabled(modelData)
                            CfgControl { row: sub.modelData; defaults: list.defaults }
                        }
                    }
                }
            }
        }
    }
}
