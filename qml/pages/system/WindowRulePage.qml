import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."
import "../accounts"
import "RuleDefs.js" as Defs

// One window rule: which windows it matches and what it changes (kwinrulesrc)
SettingsPage {
    id: page
    property string ruleId
    readonly property var rule: Backend.plmRules.find(r => r.id === ruleId) || null
    readonly property var data_: rule ? rule.data : ({})
    crumbs: ["System", "Multitasking", "Window rules", rule ? rule.name : "Rule"]

    Component.onCompleted: { if (!Backend.plmRules.length) Backend.refreshPlmRules() }

    function set(values) { Backend.plmSetRule(ruleId, values) }
    function names(list) { return list.map(x => x.name) }
    // properties the rule sets already
    readonly property string activeKey: Defs.props.filter(p => data_[p.key + "rule"] !== undefined).map(p => p.key).join(",")
    readonly property var active: activeKey ? activeKey.split(",").map(k => Defs.props.find(p => p.key === k)) : []
    readonly property var available: Defs.props.filter(p => activeKey.split(",").indexOf(p.key) < 0)

    SettingsCard {
        icon: "fl:rename_20_regular"
        title: "Name"
        SysTextBox { implicitWidth: 300; text: page.data_.Description || ""; onEditingFinished: if (text && text !== page.data_.Description) page.set({ Description: text }) }
    }
    SettingsCard {
        icon: "fl:power_20_regular"
        title: "Use this rule"
        FluentToggle { checked: !!page.rule && page.rule.enabled; onToggled: (c) => page.set({ Enabled: c ? "true" : "false" }) }
    }

    SectionHeader { text: "Windows this rule is for" }
    Repeater {
        model: Defs.matches
        delegate: SettingsCard {
            id: mc
            required property var modelData
            readonly property int how: Number(page.data_[modelData.key + "match"] || 0)
            icon: modelData.icon
            title: modelData.name
            FluentCombo {
                minWidth: 130
                model: ["Any", "Is exactly", "Contains", "Matches regex"]
                currentIndex: mc.how
                onActivated: (i) => page.set({ [mc.modelData.key + "match"]: i || "" })
            }
            SysTextBox {
                implicitWidth: 220
                enabled: mc.how > 0
                text: page.data_[mc.modelData.key] || ""
                onEditingFinished: if (text !== (page.data_[mc.modelData.key] || "")) page.set({ [mc.modelData.key]: text })
            }
        }
    }
    SettingsCard {
        icon: "fl:app_generic_20_regular"
        title: "Match the whole window class"
        description: "Compare the app name and class together, for example “konsole org.kde.konsole”"
        FluentToggle { checked: page.data_.wmclasscomplete === "true"; onToggled: (c) => page.set({ wmclasscomplete: c ? "true" : "" }) }
    }
    ExpanderCard {
        id: types
        icon: "fl:window_multiple_20_regular"
        title: "Window types"
        readonly property bool all: page.data_.types === undefined || Number(page.data_.types) === Defs.allTypes
        readonly property int mask: all ? Defs.shownTypes : Number(page.data_.types)
        description: all ? "All types" : Defs.types.filter(t => mask & t.bit).map(t => t.name).join(", ")
        Repeater {
            model: Defs.types
            delegate: ExpanderRow {
                id: ty
                required property var modelData
                required property int index
                divider: index > 0
                title: modelData.name
                FluentToggle {
                    checked: (types.mask & ty.modelData.bit) !== 0
                    onToggled: (c) => {
                        const m = c ? types.mask | ty.modelData.bit : types.mask & ~ty.modelData.bit
                        page.set({ types: (m & Defs.shownTypes) === Defs.shownTypes || m === 0 ? "" : m })
                    }
                }
            }
        }
    }

    SectionHeader { text: "What it changes" }
    SettingsCard {
        icon: "fl:add_20_regular"
        title: "Add a property"
        FluentCombo {
            id: add
            minWidth: 260
            currentIndex: -1
            displayText: "Choose a property"
            model: page.names(page.available)
            onActivated: (i) => {
                const p = page.available[i], v = {}
                v[p.key] = p.def
                v[p.key + "rule"] = p.force ? 2 : 3      // Force / Apply initially, as in KDE's editor
                page.set(v)
            }
        }
    }
    Repeater {
        model: page.active
        delegate: SettingsCard {
            id: pc
            required property var modelData
            readonly property string stored: page.data_[modelData.key] === undefined ? String(modelData.def) : page.data_[modelData.key]
            readonly property var policies: modelData.force ? Defs.forcePolicies : Defs.setPolicies
            icon: "fl:options_20_regular"
            title: modelData.name
            description: modelData.desc || ""

            FluentCombo {
                minWidth: 140
                model: page.names(pc.policies)
                currentIndex: pc.policies.findIndex(p => p.id === Number(page.data_[pc.modelData.key + "rule"]))
                onActivated: (i) => page.set({ [pc.modelData.key + "rule"]: pc.policies[i].id })
            }
            FluentToggle {
                visible: pc.modelData.type === "bool"
                checked: pc.stored === "true"
                onToggled: (c) => page.set({ [pc.modelData.key]: c ? "true" : "false" })
            }
            FluentCombo {
                visible: pc.modelData.type === "combo"
                minWidth: 170
                readonly property var options: pc.modelData.options
                    || (pc.modelData.type !== "combo" ? [] : pc.modelData.key === "decocolor" ? Backend.plmColorSchemes() : pc.modelData.key === "desktops"
                        ? [{ id: "", name: "All desktops" }].concat(Backend.sysDesktops.map((d, i) => ({ id: d.id, name: d.name || "Desktop " + (i + 1) })))
                        : [{ id: "00000000-0000-0000-0000-000000000000", name: "All activities" }].concat(Backend.plmActivities.map(a => ({ id: a.id, name: a.name }))))
                model: page.names(options)
                currentIndex: options.findIndex(o => o.id === pc.stored)
                onActivated: (i) => page.set({ [pc.modelData.key]: options[i].id })
                Component.onCompleted: {
                    if (pc.modelData.key === "desktops") Backend.sysRefreshDesktops()
                    if (pc.modelData.key === "activity") Backend.refreshPlmActivities()
                }
            }
            SysTextBox {
                visible: pc.modelData.type === "text" || pc.modelData.type === "point"
                implicitWidth: pc.modelData.type === "point" ? 120 : 180
                placeholderText: pc.modelData.hint || ""
                text: pc.stored
                onEditingFinished: {
                    const v = text.replace(/\s/g, pc.modelData.type === "point" ? "" : " ").replace("x", pc.modelData.type === "point" ? "," : "x")
                    if (v !== pc.stored && (pc.modelData.type !== "point" || /^-?\d+,-?\d+$/.test(v)))
                        page.set({ [pc.modelData.key]: v })
                    else
                        text = Qt.binding(() => pc.stored)
                }
            }
            RowLayout {
                visible: pc.modelData.type === "number"
                FText { text: Math.round(num.value) + (pc.modelData.unit || ""); color: Theme.textSecondary; Layout.minimumWidth: 40; horizontalAlignment: Text.AlignRight }
                FluentSlider {
                    id: num
                    implicitWidth: 140
                    from: pc.modelData.min || 0
                    to: pc.modelData.max || 1
                    stepSize: 1
                    value: Number(pc.stored) || 0
                    onPressedChanged: if (!pressed) page.set({ [pc.modelData.key]: Math.round(value) })
                }
            }
            IconButton {
                icon: "fl:dismiss_20_regular"
                onClicked: page.set({ [pc.modelData.key]: "", [pc.modelData.key + "rule"]: "" })
            }
        }
    }

    FluentButton { text: "Delete this rule"; Layout.topMargin: 16; onClicked: del.open() }
    AccDialog {
        id: del
        title: "Delete this rule?"
        message: "Windows go back to their normal behavior."
        acceptText: "Delete"
        onConfirmed: { Backend.plmRemoveRule(page.ruleId); Router.back() }
    }
}
