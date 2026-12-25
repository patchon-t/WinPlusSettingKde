import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."

// Hot corners and edges, for the mouse and for touch swipes
SettingsPage {
    id: page
    crumbs: ["System", "Multitasking", "Screen edges"]

    readonly property var actions: {
        const a = [
            { id: "", name: "Nothing" },
            { id: "ShowDesktop", name: "Show desktop" },
            { id: "LockScreen", name: "Lock screen" },
            { id: "KRunner", name: "Search (KRunner)" },
            { id: "ActivityManager", name: "Activity manager" },
            { id: "ApplicationLauncher", name: "Start menu" },
            { id: "overview", name: "Overview" },
            { id: "grid", name: "Desktop grid" },
            { id: "windowsAll", name: "All windows, all desktops" },
            { id: "windowsCurrent", name: "Windows on this desktop" },
            { id: "windowsClass", name: "Windows of this app" },
            { id: "tabbox", name: "Task switcher" },
            { id: "tabboxAlt", name: "Alternative task switcher" }
        ]
        for (const e of Backend.plmEffects)
            if (e.edge)
                a.push({ id: "effect:" + e.id, name: e.name })
        return a
    }

    Component.onCompleted: Backend.refreshPlmEffects()

    component EdgeCombo: FluentCombo {
        property int edge
        property bool touch: false
        property var actions: []
        minWidth: 200
        implicitWidth: 200
        model: actions.map(a => a.name)
        currentIndex: { Backend.sysCfgRev; return actions.findIndex(a => a.id === Backend.plmEdgeAction(edge, touch)) }
        onActivated: (i) => Backend.plmSetEdgeAction(edge, actions[i].id, touch)
    }

    SectionHeader { text: "Move the pointer into a corner or edge" }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 280
        radius: Theme.radius
        color: Theme.cardBg
        border.color: Theme.cardBorder

        Rectangle {     // the screen
            id: screen
            anchors.centerIn: parent
            width: Math.min(parent.width - 340, 360)
            height: 200
            radius: Theme.radiusLarge
            color: Theme.accent
            opacity: 0.18
        }
        Rectangle { anchors.fill: screen; radius: Theme.radiusLarge; color: "transparent"; border.color: Theme.strongStroke; border.width: 2 }

        EdgeCombo { edge: 7; actions: page.actions; anchors.horizontalCenter: screen.left; anchors.verticalCenter: screen.top }
        EdgeCombo { edge: 1; actions: page.actions; anchors.horizontalCenter: screen.right; anchors.verticalCenter: screen.top }
        EdgeCombo { edge: 5; actions: page.actions; anchors.horizontalCenter: screen.left; anchors.verticalCenter: screen.bottom }
        EdgeCombo { edge: 3; actions: page.actions; anchors.horizontalCenter: screen.right; anchors.verticalCenter: screen.bottom }
        FText { anchors.centerIn: screen; text: "Corners"; color: Theme.textSecondary }
    }
    Repeater {
        model: [{ n: "Top edge", e: 0 }, { n: "Bottom edge", e: 4 }, { n: "Left edge", e: 6 }, { n: "Right edge", e: 2 }]
        delegate: SettingsCard {
            id: ec
            required property var modelData
            icon: "fl:border_outside_20_regular"
            title: modelData.n
            EdgeCombo { edge: ec.modelData.e; actions: page.actions }
        }
    }

    SectionHeader { text: "Swipe in from an edge on a touchscreen" }
    Repeater {
        model: [{ n: "From the top", e: 0 }, { n: "From the bottom", e: 4 }, { n: "From the left", e: 6 }, { n: "From the right", e: 2 }]
        delegate: SettingsCard {
            id: tc
            required property var modelData
            icon: "fl:tap_single_20_regular"
            title: modelData.n
            EdgeCombo { edge: tc.modelData.e; touch: true; actions: page.actions }
        }
    }

    SectionHeader { text: "Options" }
    CfgRows {
        defaults: ({ file: "kwinrc", group: "Windows", after: "kwin" })
        rows: [
            { type: "combo", icon: "fl:arrow_move_20_regular", title: "Switch desktops at the screen edge", key: "ElectricBorders", def: "0",
              labels: ["Off", "Only while moving a window", "Always"], values: ["0", "1", "2"] },
            { type: "slider", icon: "fl:timer_20_regular", title: "Time at the edge before the action starts", key: "ElectricBorderDelay", def: "75", min: 0, max: 1000, step: 25, unit: " ms" },
            { type: "slider", icon: "fl:timer_20_regular", title: "Time before it can start again", key: "ElectricBorderCooldown", def: "350", min: 0, max: 1500, step: 25, unit: " ms" },
            { type: "slider", icon: "fl:layout_row_two_20_regular", title: "Size of the corner areas for tiling", key: "ElectricBorderCornerRatio", def: "0.25", min: 1, max: 49, step: 1, unit: "%", factor: 0.01 },
            { type: "toggle", icon: "fl:full_screen_maximize_20_regular", title: "Keep screen edges active over full-screen apps", group: "ScreenEdges", key: "RemainActiveOnFullscreen", def: "false" },
            { type: "toggle", icon: "fl:border_all_20_regular", title: "Make corners between displays harder to cross", group: "EdgeBarrier", key: "CornerBarrier", def: "true" },
            { type: "slider", icon: "fl:border_all_20_regular", title: "Resistance between displays", group: "EdgeBarrier", key: "EdgeBarrier", def: "100", min: 0, max: 1000, step: 25, unit: " px", zero: "None" }
        ]
    }
}
