import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."

// Automatic sign-in and login screen theme (Plasma Login Manager or SDDM). Saving asks for the password.
SettingsPage {
    id: page
    crumbs: ["Accounts", "Login screen"]
    readonly property var cfg: Backend.plmLogin
    property bool auto: false
    property string session: ""
    property bool relogin: false
    property string theme: ""
    property bool clock: true
    readonly property bool dirty: auto !== !!cfg.user || (auto && (session !== (cfg.session || "") || relogin !== !!cfg.relogin))
                                  || theme !== (cfg.theme || "") || clock !== (cfg.clock !== false)

    function load() {
        auto = !!cfg.user
        session = cfg.session || (cfg.sessions && cfg.sessions.length ? cfg.sessions[0].id : "")
        relogin = !!cfg.relogin
        theme = cfg.theme || ""
        clock = cfg.clock !== false
    }
    function save() {
        const v = {}
        if (auto !== !!cfg.user || auto) {
            v.user = auto ? (cfg.user || Backend.plmUserName()) : ""
            v.session = auto ? session : ""
            v.relogin = auto && relogin
        }
        if (theme !== (cfg.theme || ""))
            v.theme = theme
        if (clock !== (cfg.clock !== false))
            v.clock = clock
        Backend.plmSetLogin(v)
    }
    onCfgChanged: load()
    Component.onCompleted: { Backend.refreshPlmLogin(); load() }

    ResultBar {}
    FText {
        visible: !page.cfg.kind
        text: "This computer uses a login screen this app can't change. Plasma Login Manager and SDDM are supported."
        color: Theme.textSecondary
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
    ColumnLayout {
        Layout.fillWidth: true
        enabled: !!page.cfg.kind && !Backend.plmLoginBusy
        spacing: 4
        ExpanderCard {
            icon: "fl:person_key_20_regular"
            title: "Sign in automatically"
            description: page.auto ? "Anyone who turns on this computer can use your account" : "Ask for a password when the computer starts"
            expanded: page.auto
            headerControls: [ FluentToggle { checked: page.auto; onToggled: (c) => page.auto = c } ]
            ExpanderRow {
                title: "Desktop"
                divider: false
                enabled: page.auto
                FluentCombo {
                    minWidth: 200
                    model: (page.cfg.sessions || []).map(s => s.name)
                    currentIndex: (page.cfg.sessions || []).findIndex(s => s.id === page.session)
                    onActivated: (i) => page.session = page.cfg.sessions[i].id
                }
            }
            ExpanderRow {
                title: "Sign in again right after signing out"
                enabled: page.auto
                FluentToggle { checked: page.relogin; onToggled: (c) => page.relogin = c }
            }
        }
        SettingsCard {
            visible: page.cfg.kind === "sddm"
            icon: "fl:paint_brush_20_regular"
            title: "Login screen theme"
            FluentCombo {
                minWidth: 200
                model: (page.cfg.themes || []).map(t => t.name)
                currentIndex: (page.cfg.themes || []).findIndex(t => t.id === page.theme)
                onActivated: (i) => page.theme = page.cfg.themes[i].id
            }
        }
        SettingsCard {
            visible: page.cfg.kind === "plasma"
            icon: "fl:clock_20_regular"
            title: "Show the clock on the login screen"
            FluentToggle { checked: page.clock; onToggled: (c) => page.clock = c }
        }
        RowLayout {
            Layout.topMargin: 12
            spacing: 8
            FluentButton { text: Backend.plmLoginBusy ? "Saving…" : "Save"; accent: true; enabled: page.dirty; onClicked: page.save() }
            FluentButton { text: "Cancel"; enabled: page.dirty; onClicked: page.load() }
        }
    }
}
