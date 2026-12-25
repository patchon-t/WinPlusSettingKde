import QtQuick
import QtQuick.Layouts
import WinSettings
import "."
import "pages/system"

// The control of one row in data/plasma_specs.js: reads and writes its config key(s).
Loader {
    id: ctl
    property var row: ({})
    property var defaults: ({})      // { file, group, after } of the page

    readonly property string after: row.after !== undefined ? row.after : (defaults.after || "")

    function read(k) {
        Backend.sysCfgRev            // re-evaluate bindings when a value changes
        return Backend.sysCfg(k.file || row.file || defaults.file, k.group || row.group || defaults.group, k.key, k.def)
    }
    function target(k, value) {
        return [k.file || row.file || defaults.file, k.group || row.group || defaults.group, k.key, String(value)]
    }
    function write(value) {
        if (row.mirror) {            // same key kept in several files
            const all = [target(row, value)]
            for (const m of row.mirror)
                all.push([m.file, row.group || defaults.group, row.key, String(value)])
            Backend.plmSetMany(all, after)
        } else {
            const t = target(row, value)
            Backend.plmSet(t[0], t[1], t[2], t[3], after)
        }
    }

    sourceComponent: row.type === "toggle" ? toggleC : row.type === "combo" ? comboC
                   : row.type === "slider" ? sliderC : row.type === "text" ? textC : null

    Component {
        id: toggleC
        FluentToggle {
            readonly property string onValue: ctl.row.on || "true"
            readonly property string offValue: ctl.row.off || "false"
            readonly property string raw: ctl.read(ctl.row)
            checked: (onValue === "true" ? (raw === "true" || raw === "1") : raw !== offValue) !== !!ctl.row.invert
            onToggled: (c) => ctl.write(c !== !!ctl.row.invert ? onValue : offValue)
        }
    }
    Component {
        id: comboC
        FluentCombo {
            // choices found on this computer: [{ id, name }]
            readonly property var found: ctl.row.source === "switcher" ? Backend.plmSwitcherLayouts()
                                       : ctl.row.source === "lookAndFeel" ? (Backend.lookAndFeel.themes || []) : []
            readonly property var values: ctl.row.source ? found.map(x => x.id) : (ctl.row.values || [])
            minWidth: 200
            model: ctl.row.source ? found.map(x => x.name) : (ctl.row.labels || [])
            currentIndex: {
                const keys = ctl.row.keys
                if (!keys) {
                    const at = values.indexOf(ctl.read(ctl.row))
                    return at < 0 ? values.indexOf(ctl.row.def) : at    // KDE falls back to the default too
                }
                const now = keys.map(k => ctl.read(k))
                return values.findIndex(v => v.every((x, i) => x === now[i]))
            }
            Component.onCompleted: if (ctl.row.source === "lookAndFeel" && !found.length) Backend.refreshLookAndFeel()
            onActivated: (i) => {
                if (ctl.row.keys)
                    Backend.plmSetMany(ctl.row.keys.map((k, n) => ctl.target(k, values[i][n])), ctl.after)
                else
                    ctl.write(values[i])
            }
        }
    }
    Component {
        id: sliderC
        RowLayout {
            spacing: 12
            readonly property real factor: ctl.row.factor || 1
            readonly property real stored: Number(ctl.read(ctl.row)) / factor
            FText {
                text: sl.value === 0 && ctl.row.zero ? ctl.row.zero : Math.round(sl.value) + (ctl.row.unit || "")
                color: Theme.textSecondary
                horizontalAlignment: Text.AlignRight
                Layout.minimumWidth: 60
            }
            FluentSlider {
                id: sl
                from: ctl.row.min
                to: ctl.row.max
                stepSize: ctl.row.step || 1
                snapMode: FluentSlider.SnapAlways
                value: parent.stored
                onMoved: commit.restart()
                // write once the slider rests, not for every pixel
                Timer {
                    id: commit
                    interval: 200
                    onTriggered: {
                        if (sl.pressed) { restart(); return }
                        const v = Math.round(sl.value) * sl.parent.factor
                        ctl.write(sl.parent.factor < 1 ? v.toFixed(2) : v)
                        sl.value = Qt.binding(() => sl.parent.stored)
                    }
                }
            }
        }
    }
    Component {
        id: textC
        SysTextBox {
            implicitWidth: 240
            placeholderText: ctl.row.placeholder || ""
            readonly property string stored: ctl.read(ctl.row)
            text: stored
            onEditingFinished: if (text.trim() !== stored) ctl.write(text.trim())
        }
    }
}
