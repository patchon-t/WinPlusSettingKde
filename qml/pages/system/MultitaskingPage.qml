import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."

SettingsPage {
    id: page
    crumbs: ["System", "Multitasking"]

    readonly property bool snapOn: {
        Backend.sysCfgRev
        return Backend.sysCfg("kwinrc", "Windows", "ElectricBorderMaximize", "true") === "true"
            || Backend.sysCfg("kwinrc", "Windows", "ElectricBorderTiling", "true") === "true"
    }

    Component.onCompleted: { Backend.sysCfgReload(); Backend.sysRefreshTaskbar(); Backend.sysRefreshDesktops() }

    // ---------------------------------------------------------- snap
    ExpanderCard {
        icon: "fl:window_multiple_20_regular"
        title: "Snap windows"
        description: "Drag a window to a screen edge or corner to maximize it or tile it"
        expanded: page.snapOn
        headerControls: [
            FluentToggle {
                checked: page.snapOn
                onToggled: (c) => {
                    Backend.sysCfgSet("kwinrc", "Windows", "ElectricBorderMaximize", c ? "true" : "false", "bool", true)
                    Backend.sysCfgSet("kwinrc", "Windows", "ElectricBorderTiling", c ? "true" : "false", "bool", true)
                }
            }
        ]
        ExpanderRow {
            title: "Maximize by dragging to the top edge"
            divider: false
            SysCfgToggle { cfgFile: "kwinrc"; cfgGroup: "Windows"; cfgKey: "ElectricBorderMaximize"; cfgDefault: true; reconfigure: true; showLabel: false }
        }
        ExpanderRow {
            title: "Tile by dragging to the left or right edge"
            SysCfgToggle { cfgFile: "kwinrc"; cfgGroup: "Windows"; cfgKey: "ElectricBorderTiling"; cfgDefault: true; reconfigure: true; showLabel: false }
        }
        ExpanderRow {
            title: "Show snap layouts when I hover over a window's maximize button"
            description: "Not available on Linux"
            enabled: false
            FluentToggle { checked: false; showLabel: false }
        }
    }

    // ---------------------------------------------------------- desktops
    SectionHeader { text: "Desktops" }
    SettingsCard {
        icon: "fl:window_20_regular"
        title: "On the taskbar, show all open windows"
        description: Backend.sysTaskbarAllDesktops < 0 ? "No task manager found in your panels" : ""
        enabled: Backend.sysTaskbarAllDesktops >= 0
        FluentCombo {
            minWidth: 230
            model: ["On all desktops", "Only on the desktop I'm using"]
            currentIndex: Math.max(0, Backend.sysTaskbarAllDesktops === 1 ? 0 : 1)
            onActivated: (i) => Backend.sysSetTaskbarAllDesktops(i === 0)
        }
    }
    SettingsCard {
        icon: "fl:keyboard_20_regular"
        title: "Show all open windows when I press Alt + Tab"
        SysCfgCombo {
            cfgFile: "kwinrc"; cfgGroup: "TabBox"; cfgKey: "DesktopMode"; cfgDefault: "1"; reconfigure: true
            minWidth: 230
            model: ["On all desktops", "Only on the desktop I'm using"]
            values: ["0", "1"]
        }
    }

    ExpanderCard {
        icon: "fl:apps_list_20_regular"
        title: "Virtual desktops"
        description: Backend.sysDesktops.length + (Backend.sysDesktops.length === 1 ? " desktop" : " desktops")
        enabled: Backend.sysDesktops.length > 0
        headerControls: [
            FluentButton { text: "Add desktop"; onClicked: Backend.sysAddDesktop() }
        ]
        Repeater {
            model: Backend.sysDesktops
            delegate: ExpanderRow {
                id: dr
                required property var modelData
                required property int index
                divider: index > 0
                title: "Desktop " + (index + 1)
                SysTextBox {
                    implicitWidth: 200
                    text: dr.modelData.name
                    onEditingFinished: if (text !== dr.modelData.name) Backend.sysRenameDesktop(dr.modelData.id, text)
                }
                IconButton {
                    icon: "fl:delete_20_regular"
                    enabled: Backend.sysDesktops.length > 1
                    onClicked: Backend.sysRemoveDesktop(dr.modelData.id)
                }
            }
        }
    }
    CfgRows {
        defaults: ({ file: "kwinrc", group: "Windows", after: "kwin" })
        rows: [
            { type: "toggle", icon: "fl:arrow_repeat_all_20_regular", title: "Go back to the first desktop after the last one", key: "RollOverDesktops", def: "false" },
            { type: "toggle", icon: "fl:desktop_20_regular", title: "Switch desktops separately on each display", key: "PerOutputVirtualDesktops", def: "false" },
            { icon: "fl:comment_20_regular", title: "Message when I switch desktops", rows: [
                { type: "toggle", title: "Show the message", group: "Plugins", key: "desktopchangeosdEnabled", def: "false" },
                { type: "slider", title: "Hide it after", group: "Script-desktopchangeosd", key: "PopupHideDelay", def: "1000", min: 100, max: 5000, step: 100, unit: " ms" },
                { type: "toggle", title: "Show where the desktop is in the layout", group: "Script-desktopchangeosd", key: "TextOnly", def: "false", invert: true }
            ] }
        ]
    }
    SettingsCard {
        icon: "fl:squares_nested_20_regular"
        title: "Activities"
        description: "Separate sets of windows, wallpapers and recent files"
        clickable: true
        onClicked: Router.open("pages/system/ActivitiesPage.qml", {})
    }

    // ---------------------------------------------------------- windows
    SectionHeader { text: "Windows" }
    SettingsCard {
        icon: "fl:window_settings_20_regular"
        title: "Window behavior"
        description: "Focus, placement, snapping distance, picture in picture"
        clickable: true
        onClicked: Router.open("CfgPage.qml", { spec: "windowBehavior" })
    }
    SettingsCard {
        icon: "fl:cursor_click_20_regular"
        title: "Title bar & window actions"
        description: "What clicks and the scroll wheel do on windows"
        clickable: true
        onClicked: Router.open("CfgPage.qml", { spec: "windowActions" })
    }
    SettingsCard {
        icon: "fl:window_multiple_20_regular"
        title: "Task switcher"
        description: "Look and contents of Alt + Tab"
        clickable: true
        onClicked: Router.open("CfgPage.qml", { spec: "tabbox" })
    }
    SettingsCard {
        icon: "fl:window_multiple_20_regular"
        title: "Alternative task switcher"
        description: "A second switcher with its own shortcuts"
        clickable: true
        onClicked: Router.open("CfgPage.qml", { spec: "tabboxAlt" })
    }
    SettingsCard {
        icon: "fl:border_outside_20_regular"
        title: "Screen edges"
        description: "Actions for corners, edges and touch swipes"
        clickable: true
        onClicked: Router.open("pages/system/ScreenEdgesPage.qml", {})
    }
    SettingsCard {
        icon: "fl:window_wrench_20_regular"
        title: "Window rules"
        description: "Set the size, position and behavior of certain windows"
        clickable: true
        onClicked: Router.open("pages/system/WindowRulesPage.qml", {})
    }
    SettingsCard {
        icon: "fl:script_20_regular"
        title: "Window scripts"
        description: "Add-ons that change how windows behave"
        clickable: true
        onClicked: Router.open("pages/system/KwinScriptsPage.qml", {})
    }
}
