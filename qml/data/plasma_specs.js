.pragma library

// Plasma settings that map 1:1 to config keys. CfgPage.qml draws a page from one
// of these specs, and search entries are made from them (see searchFor).
//
// Page:  { title, trail, desc?, file?, group?, after?, note?, groups: [{ title?, rows }] }
//        file / group / after are defaults for all rows
// Row:   type     "toggle" | "combo" | "slider" | "text" | "page"
//        key, def, file?, group?          config key and its default (as stored text)
//        after    what to tell afterwards (Backend.plmSet): "kwin", "effect:<id>", "style", "mouse", "toolbar", "smooth"
//        toggle:  invert, on / off (stored text, default "true" / "false")
//        combo:   labels, values  | keys + values as arrays when one choice sets several keys
//        slider:  min, max, step, unit, factor (stored = shown * factor), zero (label shown for 0)
//        kw       extra search words
//        when     { key, is, def } row is enabled only while another key has this value
//        rows     makes the row an expander with these sub rows
// Every key is listed in SITEMAP.md section 12.

function combo(o, labels, values) { o.type = "combo"; o.labels = labels; o.values = values; return o }

// colors are stored as "r,g,b"
var RGB = ["255,0,0", "255,128,0", "255,255,0", "0,255,0", "0,255,255", "0,0,255", "255,0,255", "255,255,255", "0,0,0"]
var RGB_L = ["Red", "Orange", "Yellow", "Green", "Cyan", "Blue", "Magenta", "White", "Black"]
function color(title, key, def) { return combo({ title: title, key: key, def: def }, RGB_L, RGB) }

var RAISE = ["Raise", "Lower", "Toggle raise and lower", "Minimize", "Close", "Operations menu", "Nothing"]
var RAISE_L = ["Raise", "Lower", "Toggle raise and lower", "Minimize", "Close", "Show window menu", "Do nothing"]
var INACT = ["Activate and raise", "Activate and lower", "Activate"].concat(RAISE)
var INACT_L = ["Activate and raise", "Activate and lower", "Activate"].concat(RAISE_L)
var DBL = ["Maximize", "Maximize (vertical only)", "Maximize (horizontal only)", "Minimize", "Lower", "Close", "OnAllDesktops", "Nothing"]
var DBL_L = ["Maximize", "Maximize vertically", "Maximize horizontally", "Minimize", "Lower", "Close", "Show on all desktops", "Do nothing"]
var WHEEL = ["Raise/Lower", "Maximize/Restore", "Above/Below", "Previous/Next Desktop", "Change Opacity", "Nothing"]
var WHEEL_L = ["Raise or lower", "Maximize or restore", "Keep above or below", "Move to previous or next desktop", "Change opacity", "Do nothing"]
var INNER = ["Activate, pass click and raise on release", "Activate, raise and pass click", "Activate and pass click", "Activate", "Activate and raise"]
var INNER_L = ["Activate, raise on release and pass click", "Activate, raise and pass click", "Activate and pass click", "Activate", "Activate and raise"]
var ALL = ["Move", "Activate, raise and move", "Toggle raise and lower", "Resize", "Raise", "Lower", "Minimize", "Decrease Opacity", "Increase Opacity", "Operations menu", "Nothing"]
var ALL_L = ["Move", "Activate, raise and move", "Toggle raise and lower", "Resize", "Raise", "Lower", "Minimize", "Decrease opacity", "Increase opacity", "Show window menu", "Do nothing"]
var EDGE_L = ["Top", "Right", "Bottom", "Left"]

function tabbox(title, group, key) {
    return {
        title: title, trail: ["System", "Multitasking"], file: "kwinrc", group: group, after: "kwin",
        desc: "Opens with " + key,
        groups: [
            { title: "Appearance", rows: [
                { type: "toggle", icon: "fl:eye_20_regular", title: "Show the switcher while switching", key: "ShowTabBox", def: "true", kw: "alt tab task switcher" },
                { type: "combo", icon: "fl:slide_layout_20_regular", title: "Switcher layout", key: "LayoutName", def: "thumbnail_grid", source: "switcher", kw: "thumbnail grid task switcher alt tab look" },
                { type: "toggle", icon: "fl:window_20_regular", title: "Show the selected window", desc: "Hide other windows while you move through the list", key: "HighlightWindows", def: "true" },
                { type: "slider", icon: "fl:timer_20_regular", title: "Delay before the switcher appears", key: "DelayTime", def: "90", min: 0, max: 1000, step: 10, unit: " ms" }
            ] },
            { title: "Windows in the list", rows: [
                combo({ icon: "fl:arrow_sort_20_regular", title: "Order", key: "SwitchingMode", def: "0" }, ["Recently used first", "Stacking order"], ["0", "1"]),
                combo({ icon: "fl:apps_list_20_regular", title: "Virtual desktops", key: "DesktopMode", def: "1" }, ["All desktops", "Current desktop", "Other desktops"], ["0", "1", "2"]),
                combo({ icon: "fl:squares_nested_20_regular", title: "Activities", key: "ActivitiesMode", def: "1" }, ["All activities", "Current activity", "Other activities"], ["0", "1", "2"]),
                combo({ icon: "fl:desktop_20_regular", title: "Displays", key: "MultiScreenMode", def: "0" }, ["All displays", "Current display", "Other displays"], ["0", "1", "2"]),
                combo({ icon: "fl:arrow_minimize_20_regular", title: "Minimized windows", key: "MinimizedMode", def: "0" }, ["Show with the others", "Hide", "Show only minimized"], ["0", "1", "2"]),
                combo({ icon: "fl:app_generic_20_regular", title: "Apps with several windows", key: "ApplicationsMode", def: "0" }, ["Show every window", "Show one window per app"], ["0", "1"]),
                { type: "toggle", icon: "fl:arrow_sort_down_20_regular", title: "Put minimized windows last", key: "OrderMinimizedMode", def: "0", on: "1", off: "0" },
                { type: "toggle", icon: "fl:desktop_20_regular", title: "Include Show desktop", key: "ShowDesktopMode", def: "0", on: "1", off: "0" }
            ] }
        ]
    }
}

var pages = {
    windowBehavior: {
        title: "Window behavior", trail: ["System", "Multitasking"], file: "kwinrc", group: "Windows", after: "kwin",
        groups: [
            { title: "Focus", rows: [
                { type: "combo", icon: "fl:cursor_click_20_regular", title: "Activate windows", desc: "How a window becomes active", kw: "focus follows mouse click to focus x-mouse",
                  labels: ["Click to focus", "Click to focus, prefer the window under the mouse", "Focus follows mouse", "Focus follows mouse, prefer the window under the mouse", "Focus under mouse", "Focus strictly under mouse"],
                  keys: [{ key: "FocusPolicy", def: "ClickToFocus" }, { key: "NextFocusPrefersMouse", def: "false" }],
                  values: [["ClickToFocus", "false"], ["ClickToFocus", "true"], ["FocusFollowsMouse", "false"], ["FocusFollowsMouse", "true"], ["FocusUnderMouse", "false"], ["FocusStrictlyUnderMouse", "false"]] },
                { type: "slider", icon: "fl:timer_20_regular", title: "Delay before focus follows the mouse", key: "DelayFocusInterval", def: "300", min: 0, max: 3000, step: 50, unit: " ms", when: { key: "FocusPolicy", def: "ClickToFocus", not: "ClickToFocus" } },
                combo({ icon: "fl:shield_20_regular", title: "Focus stealing prevention", desc: "Stop windows from taking focus while you work", key: "FocusStealingPreventionLevel", def: "1", kw: "popup steal" }, ["None", "Low", "Medium", "High", "Extreme"], ["0", "1", "2", "3", "4"]),
                { type: "toggle", icon: "fl:window_multiple_20_regular", title: "Click to bring a window to the front", key: "ClickRaise", def: "true", kw: "raise" },
                { type: "toggle", icon: "fl:window_arrow_up_20_regular", title: "Bring windows to the front on hover", key: "AutoRaise", def: "false", kw: "raise hover", when: { key: "FocusPolicy", def: "ClickToFocus", not: "ClickToFocus" } },
                { type: "slider", icon: "fl:timer_20_regular", title: "Hover time", key: "AutoRaiseInterval", def: "750", min: 0, max: 3000, step: 50, unit: " ms", when: { key: "AutoRaise", def: "false", is: "true" } },
                { type: "toggle", icon: "fl:desktop_20_regular", title: "Keep a separate active window on each display", key: "SeparateScreenFocus", def: "true", kw: "multiple monitors focus" }
            ] },
            { title: "Opening and moving", rows: [
                combo({ icon: "fl:window_new_20_regular", title: "Where new windows open", key: "Placement", def: "Centered", kw: "placement position" }, ["Least overlap", "Maximized", "Random", "Centered", "Top left corner", "Under the mouse"], ["Smart", "Maximizing", "Random", "Centered", "ZeroCornered", "UnderMouse"]),
                { type: "toggle", icon: "fl:save_20_regular", title: "Remember window positions", desc: "KDE apps open where you left them", file: "kdeglobals", group: "General", key: "AllowKDEAppsToRememberWindowPositions", def: "true" },
                combo({ icon: "fl:apps_list_20_regular", title: "When I activate a window on another desktop", key: "ActivationDesktopPolicy", def: "SwitchToOtherDesktop" }, ["Switch to that desktop", "Bring the window here"], ["SwitchToOtherDesktop", "BringToCurrentDesktop"]),
                { type: "slider", icon: "fl:table_simple_20_regular", title: "Snap to screen edges", desc: "Distance at which a moved window sticks to the edge", key: "BorderSnapZone", def: "10", min: 0, max: 100, step: 1, unit: " px", zero: "Off" },
                { type: "slider", icon: "fl:window_multiple_20_regular", title: "Snap to other windows", key: "WindowSnapZone", def: "10", min: 0, max: 100, step: 1, unit: " px", zero: "Off" },
                { type: "slider", icon: "fl:layout_row_two_20_regular", title: "Snap to the screen center", key: "CenterSnapZone", def: "0", min: 0, max: 100, step: 1, unit: " px", zero: "Off" },
                { type: "toggle", icon: "fl:layer_20_regular", title: "Snap only when windows overlap", key: "SnapOnlyWhenOverlapping", def: "false" }
            ] },
            { title: "Picture in picture", rows: [
                combo({ icon: "fl:picture_in_picture_20_regular", title: "Position", key: "PictureInPictureHomeCorner", def: "BottomRightCorner", kw: "pip floating video" }, ["Top left", "Top right", "Bottom left", "Bottom right"], ["TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner"]),
                { type: "slider", icon: "fl:resize_20_regular", title: "Distance from the screen edge", key: "PictureInPictureMargin", def: "20", min: 0, max: 100, step: 5, unit: " px" }
            ] }
        ]
    },
    windowActions: {
        title: "Title bar & window actions", trail: ["System", "Multitasking"], file: "kwinrc", group: "MouseBindings", after: "kwin",
        groups: [
            { title: "Title bar", rows: [
                combo({ icon: "fl:tap_double_20_regular", title: "Double-click", group: "Windows", key: "TitlebarDoubleClickCommand", def: "Maximize", kw: "titlebar double click" }, DBL_L, DBL),
                combo({ icon: "fl:arrow_bidirectional_up_down_20_regular", title: "Scroll wheel", key: "CommandTitlebarWheel", def: "Nothing", kw: "titlebar mouse wheel" }, WHEEL_L, WHEEL),
                { icon: "fl:window_20_regular", title: "Clicks on the active window's title bar", rows: [
                    combo({ title: "Left click", key: "CommandActiveTitlebar1", def: "Raise" }, RAISE_L, RAISE),
                    combo({ title: "Middle click", key: "CommandActiveTitlebar2", def: "Nothing" }, RAISE_L, RAISE),
                    combo({ title: "Right click", key: "CommandActiveTitlebar3", def: "Operations menu" }, RAISE_L, RAISE)
                ] },
                { icon: "fl:window_multiple_20_regular", title: "Clicks on other windows' title bars", rows: [
                    combo({ title: "Left click", key: "CommandInactiveTitlebar1", def: "Activate and raise" }, INACT_L, INACT),
                    combo({ title: "Middle click", key: "CommandInactiveTitlebar2", def: "Nothing" }, INACT_L, INACT),
                    combo({ title: "Right click", key: "CommandInactiveTitlebar3", def: "Operations menu" }, INACT_L, INACT)
                ] },
                { icon: "fl:maximize_20_regular", title: "Maximize button", rows: [
                    combo({ title: "Left click", group: "Windows", key: "MaximizeButtonLeftClickCommand", def: "Maximize" }, DBL_L.slice(0, 3), DBL.slice(0, 3)),
                    combo({ title: "Middle click", group: "Windows", key: "MaximizeButtonMiddleClickCommand", def: "Maximize (vertical only)" }, DBL_L.slice(0, 3), DBL.slice(0, 3)),
                    combo({ title: "Right click", group: "Windows", key: "MaximizeButtonRightClickCommand", def: "Maximize (horizontal only)" }, DBL_L.slice(0, 3), DBL.slice(0, 3))
                ] },
                { type: "toggle", icon: "fl:border_outside_20_regular", title: "Double-click a window border to maximize", key: "DoubleClickBorderToMaximize", def: "true" }
            ] },
            { title: "Inside windows", rows: [
                { icon: "fl:cursor_click_20_regular", title: "Clicks inside an inactive window", rows: [
                    combo({ title: "Left click", key: "CommandWindow1", def: "Activate, pass click and raise on release" }, INNER_L, INNER),
                    combo({ title: "Middle click", key: "CommandWindow2", def: "Activate and pass click" }, INNER_L.slice(1), INNER.slice(1)),
                    combo({ title: "Right click", key: "CommandWindow3", def: "Activate and pass click" }, INNER_L.slice(1), INNER.slice(1)),
                    combo({ title: "Scroll wheel", key: "CommandWindowWheel", def: "Scroll" }, ["Scroll", "Activate and scroll", "Activate, raise and scroll"], ["Scroll", "Activate and scroll", "Activate, raise and scroll"])
                ] },
                { icon: "fl:key_command_20_regular", title: "Clicks anywhere in a window while a key is held", desc: "Move and resize windows without aiming for the title bar", expanded: true, rows: [
                    combo({ title: "Key", key: "CommandAllKey", def: "Meta", kw: "super alt drag window" }, ["Windows key (Meta)", "Alt"], ["Meta", "Alt"]),
                    combo({ title: "Left click", key: "CommandAll1", def: "Move" }, ALL_L, ALL),
                    combo({ title: "Middle click", key: "CommandAll2", def: "Toggle raise and lower" }, ALL_L, ALL),
                    combo({ title: "Right click", key: "CommandAll3", def: "Resize" }, ALL_L, ALL),
                    combo({ title: "Scroll wheel", key: "CommandAllWheel", def: "Nothing" }, WHEEL_L, WHEEL)
                ] }
            ] }
        ]
    },
    tabbox: tabbox("Task switcher", "TabBox", "Alt + Tab"),
    tabboxAlt: tabbox("Alternative task switcher", "TabBoxAlternative", "the shortcuts you set for it in Keyboard shortcuts"),
    general: {
        title: "Clicks, scrolling & hints", trail: ["System"], file: "kdeglobals", group: "KDE",
        groups: [
            { title: "Files", rows: [
                combo({ icon: "fl:tap_double_20_regular", title: "Open files and folders with", key: "SingleClick", def: "false", after: "mouse", kw: "single click double click dolphin" }, ["Double-click", "Single click"], ["false", "true"]),
                combo({ icon: "fl:drag_20_regular", title: "When I drop files on another folder", key: "DndBehavior", def: "AlwaysAsk", kw: "drag and drop move copy" }, ["Always ask", "Move them if it's the same drive"], ["AlwaysAsk", "MoveIfSameDevice"])
            ] },
            { title: "Scrolling", rows: [
                { type: "toggle", icon: "fl:arrow_bidirectional_up_down_20_regular", title: "Smooth scrolling", key: "SmoothScroll", def: "true", after: "smooth" },
                combo({ icon: "fl:slide_layout_20_regular", title: "Clicking in a scroll bar's track", key: "ScrollbarLeftClickNavigatesByPage", def: "false", after: "style" }, ["Scrolls to that place", "Scrolls one page"], ["false", "true"])
            ] },
            { title: "Hints and messages", rows: [
                { type: "toggle", icon: "fl:comment_20_regular", title: "Show tooltips on hover", desc: "In the taskbar and widgets", file: "plasmarc", group: "PlasmaToolTips", key: "Delay", def: "0.7", on: "0.7", off: "-1" },
                { type: "toggle", icon: "fl:speaker_2_20_regular", title: "Show messages for volume, brightness and similar changes", file: "plasmarc", group: "OSD", key: "Enabled", def: "true", kw: "osd on screen display" },
                { type: "toggle", icon: "fl:keyboard_20_regular", title: "Show a message when the keyboard layout changes", file: "plasmarc", group: "OSD", key: "kbdLayoutChangedEnabled", def: "true" }
            ] },
            { title: "Input", rows: [
                combo({ icon: "fl:tablet_20_regular", title: "Touch mode", desc: "Bigger targets for tablets and convertible laptops", file: "kwinrc", group: "Input", key: "TabletMode", def: "auto", after: "kwin", kw: "tablet mode touch" }, ["Automatic", "Always on", "Always off"], ["auto", "on", "off"]),
                { type: "toggle", icon: "fl:clipboard_paste_20_regular", title: "Paste selected text with the middle mouse button", desc: "Takes effect the next time you sign in", file: "kwinrc", group: "Wayland", key: "EnablePrimarySelection", def: "true", kw: "middle click paste primary selection" }
            ] }
        ]
    },
    launchFeedback: {
        title: "Launch feedback", trail: ["Personalization"], file: "klaunchrc", desc: "What you see while an app is starting",
        groups: [ { rows: [
            { type: "combo", icon: "fl:cursor_20_regular", title: "Pointer animation", kw: "bouncing cursor busy app starting",
              labels: ["None", "Static", "Blinking", "Bouncing"],
              keys: [{ group: "FeedbackStyle", key: "BusyCursor", def: "true" }, { group: "BusyCursorSettings", key: "Blinking", def: "false" }, { group: "BusyCursorSettings", key: "Bouncing", def: "true" }],
              values: [["false", "false", "false"], ["true", "false", "false"], ["true", "true", "false"], ["true", "false", "true"]] },
            { type: "slider", icon: "fl:timer_20_regular", title: "Stop the pointer animation after", group: "BusyCursorSettings", key: "Timeout", def: "5", min: 1, max: 60, step: 1, unit: " s" },
            { type: "toggle", icon: "fl:panel_bottom_20_regular", title: "Taskbar animation", group: "FeedbackStyle", key: "TaskbarButton", def: "true" },
            { type: "slider", icon: "fl:timer_20_regular", title: "Stop the taskbar animation after", group: "TaskbarButtonSettings", key: "Timeout", def: "5", min: 1, max: 60, step: 1, unit: " s" }
        ] } ]
    },
    appDetails: {
        title: "Buttons, menus & toolbars", trail: ["Personalization"], file: "kdeglobals", after: "style",
        groups: [
            { title: "Icons", rows: [
                { type: "toggle", icon: "fl:button_20_regular", title: "Show icons on buttons", group: "KDE", key: "ShowIconsOnPushButtons", def: "true" },
                { type: "toggle", icon: "fl:navigation_20_regular", title: "Show icons in menus", group: "KDE", key: "ShowIconsInMenuItems", def: "true" }
            ] },
            { title: "Toolbars", rows: [
                combo({ icon: "fl:wrench_20_regular", title: "Main toolbar", group: "Toolbar style", key: "ToolButtonStyle", def: "TextBesideIcon", after: "toolbar", kw: "toolbar labels" }, ["Icons only", "Text only", "Text beside icons", "Text below icons"], ["NoText", "TextOnly", "TextBesideIcon", "TextUnderIcon"]),
                combo({ icon: "fl:wrench_20_regular", title: "Other toolbars", group: "Toolbar style", key: "ToolButtonStyleOtherToolbars", def: "TextBesideIcon", after: "toolbar" }, ["Icons only", "Text only", "Text beside icons", "Text below icons"], ["NoText", "TextOnly", "TextBesideIcon", "TextUnderIcon"])
            ] },
            { title: "Window title bars", rows: [
                { type: "toggle", icon: "fl:comment_20_regular", title: "Show tooltips on title bar buttons", file: "kwinrc", group: "org.kde.kdecoration2", key: "ShowToolTips", def: "true", after: "kwin" },
                { type: "toggle", icon: "fl:dismiss_20_regular", title: "Close a window by double-clicking its menu button", file: "kwinrc", group: "org.kde.kdecoration2", key: "CloseOnDoubleClickOnMenu", def: "false", after: "kwin" }
            ] }
        ]
    },
    themeSchedule: {
        title: "Light and dark theme", trail: ["Personalization", "Themes"], file: "kdeglobals", group: "KDE",
        desc: "Used when Plasma switches between light and dark by itself",
        groups: [ { rows: [
            { type: "combo", icon: "fl:weather_sunny_20_regular", title: "Theme for the day", key: "DefaultLightLookAndFeel", def: "org.kde.breeze.desktop", source: "lookAndFeel", kw: "automatic light theme" },
            { type: "combo", icon: "fl:weather_moon_20_regular", title: "Theme for the night", key: "DefaultDarkLookAndFeel", def: "org.kde.breezedark.desktop", source: "lookAndFeel", kw: "automatic dark theme" },
            { type: "toggle", icon: "fl:timer_20_regular", title: "Wait until I'm away before switching", key: "AutomaticLookAndFeelOnIdle", def: "true" },
            { type: "slider", icon: "fl:timer_20_regular", title: "Time away", key: "AutomaticLookAndFeelIdleInterval", def: "5", min: 1, max: 60, step: 1, unit: " s", when: { key: "AutomaticLookAndFeelOnIdle", def: "true", is: "true" } }
        ] } ]
    },
    renderer: {
        title: "App rendering", trail: ["System", "Display", "Graphics"], file: "kdeglobals", group: "QtQuickRendererSettings",
        note: "For graphics problems in Plasma and KDE apps. Changes take effect when an app is started again.",
        groups: [ { rows: [
            combo({ icon: "fl:developer_board_20_regular", title: "Rendering engine", key: "SceneGraphBackend", def: "automaticbackend", kw: "plasma renderer opengl vulkan software qt quick" }, ["Automatic", "OpenGL", "Software", "Vulkan (experimental)"], ["automaticbackend", "opengl", "software", "vulkan"]),
            combo({ icon: "fl:arrow_sync_20_regular", title: "Render loop", key: "RenderLoop", def: "automaticloop" }, ["Automatic", "Basic", "Threaded"], ["automaticloop", "basic", "threaded"]),
            { type: "toggle", icon: "fl:options_20_regular", title: "Force the OpenGL core profile", key: "ForceGlCoreProfile", def: "false" }
        ] } ]
    },
    legacyApps: {
        title: "Legacy X11 apps", trail: ["Privacy & security"], file: "kwinrc", group: "Xwayland", after: "kwin",
        desc: "Older apps can only react to keys pressed in other windows if you allow it",
        groups: [ { rows: [
            combo({ icon: "fl:keyboard_20_regular", title: "Let older apps read keys typed in other apps", key: "XwaylandEavesdrops", def: "Combinations", kw: "xwayland x11 keylogger global shortcuts eavesdrop discord push to talk" }, ["Never", "Only modifier keys", "Modifier and shortcut keys", "Every key"], ["None", "Modifiers", "Combinations", "All"]),
            { type: "toggle", icon: "fl:cursor_20_regular", title: "Also let them see mouse buttons", key: "XwaylandEavesdropsMouse", def: "false", when: { key: "XwaylandEavesdrops", def: "Combinations", not: "None" } },
            { type: "toggle", icon: "fl:cursor_click_20_regular", title: "Let older apps control the pointer and keyboard without asking", key: "XwaylandEisNoPrompt", def: "false", kw: "input emulation" }
        ] } ]
    },
    session: {
        title: "Sign out & restore", trail: ["Accounts"], file: "ksmserverrc", group: "General",
        groups: [ { rows: [
            { type: "toggle", icon: "fl:sign_out_20_regular", title: "Ask before I sign out, restart or shut down", key: "confirmLogout", def: "true", kw: "logout confirmation shutdown screen" },
            { type: "text", icon: "fl:apps_20_regular", title: "Apps that shouldn't be restored", desc: "Names separated by commas, for example firefox,steam", key: "excludeApps", def: "", placeholder: "None", kw: "session restore exclude" }
        ] } ]
    },
    connection: {
        title: "Connection preferences", trail: ["Network & internet"], file: "kio_ftprc", group: "<default>",
        desc: "For file transfers in KDE apps",
        groups: [ { rows: [
            { type: "toggle", icon: "fl:arrow_download_20_regular", title: "Keep files that were only partly transferred", desc: "The transfer can continue later", kw: "resume ftp partial",
              mirror: [{ file: "kioslaverc" }], key: "MarkPartial", def: "true" },
            { type: "toggle", icon: "fl:arrow_swap_20_regular", title: "Use passive mode for FTP", desc: "Needed behind most routers and firewalls", key: "DisablePassiveMode", def: "false", invert: true }
        ] } ]
    },
    touchKeyboard: {
        title: "Behavior", trail: ["Time & language", "Typing", "Touch keyboard"], file: "plasmakeyboardrc", group: "General",
        groups: [ { rows: [
            { type: "toggle", icon: "fl:speaker_2_20_regular", title: "Play key sounds as I type", key: "soundEnabled", def: "false", kw: "on screen keyboard" },
            { type: "toggle", icon: "fl:phone_vibrate_20_regular", title: "Vibrate when I press a key", key: "vibrationEnabled", def: "true" },
            { type: "slider", icon: "fl:phone_vibrate_20_regular", title: "Vibration length", key: "vibrationMs", def: "10", min: 5, max: 100, step: 5, unit: " ms", when: { key: "vibrationEnabled", def: "true", is: "true" } },
            { type: "toggle", icon: "fl:text_case_title_20_regular", title: "Capitalize the first letter of each sentence", key: "autoCapitalizationEnabled", def: "true" },
            { type: "toggle", icon: "fl:arrow_autofit_width_20_regular", title: "Fill the width of the screen", key: "panelFillScreenWidth", def: "true" },
            { type: "toggle", icon: "fl:keyboard_20_regular", title: "Move around the keyboard with arrow keys", key: "keyboardNavigationEnabled", def: "false" },
            { type: "toggle", icon: "fl:textbox_20_regular", title: "Hold a physical key to choose accents", key: "diacriticsPopupEnabled", def: "true", kw: "diacritics accents press and hold" },
            { type: "slider", icon: "fl:timer_20_regular", title: "Hold time", key: "diacriticsHoldThresholdMs", def: "600", min: 200, max: 1500, step: 50, unit: " ms", when: { key: "diacriticsPopupEnabled", def: "true", is: "true" } }
        ] } ]
    },
    videowall: {
        title: "Video wall", trail: ["System", "Multitasking", "Window scripts"], file: "kwinrc", group: "Script-videowall", after: "kwin",
        desc: "Stretches full-screen videos over all displays",
        groups: [ { rows: [
            { type: "toggle", icon: "fl:apps_20_regular", title: "Only for certain apps", key: "ApplyTo", def: "true" },
            { type: "text", icon: "fl:apps_list_20_regular", title: "Apps", desc: "Window classes separated by commas", key: "Whitelist", def: "vlc, xv, vdpau, smplayer, dragon, xine, ffplay, mplayer", when: { key: "ApplyTo", def: "true", is: "true" } },
            { type: "toggle", icon: "fl:prohibited_20_regular", title: "Leave out some apps", key: "Ignore", def: "false" },
            { type: "text", icon: "fl:apps_list_20_regular", title: "Apps to leave out", key: "Blacklist", def: "", when: { key: "Ignore", def: "false", is: "true" } }
        ] } ]
    }
}

// ---------------------------------------------------------------- desktop effect options (kwinrc [Effect-<id>])
function dur(title, key, def) { return { type: "slider", title: title, key: key, def: def || "0", min: 0, max: 1000, step: 25, unit: " ms", zero: "Default" } }
function tog(title, key, def) { return { type: "toggle", title: title, key: key, def: def ? "true" : "false" } }
function sl(title, key, def, min, max, step, unit, zero) { return { type: "slider", title: title, key: key, def: String(def), min: min, max: max, step: step, unit: unit || "", zero: zero || "" } }
function edge(title, key, def) { return combo({ title: title, key: key, def: def }, EDGE_L, ["0", "1", "2", "3"]) }

var effects = {
    blur: [ sl("Blur strength", "BlurStrength", 15, 1, 15, 1), sl("Noise", "NoiseStrength", 5, 0, 14, 1), sl("Saturation", "Saturation", 150, 100, 500, 25, "%") ],
    diminactive: [ sl("Strength", "Strength", 25, 10, 90, 5, "%"), tog("Dim panels", "DimPanels"), tog("Dim the desktop", "DimDesktop"), tog("Dim windows kept above others", "DimKeepAbove"), tog("Treat an app's windows as one", "DimByGroup", true), tog("Dim when a full-screen window is active", "DimFullScreen", true) ],
    fadedesktop: [ dur("Duration", "AnimationDuration", "250") ],
    glide: [ dur("Duration", "Duration"), edge("Opening: rotate around", "InRotationEdge", "0"), sl("Opening angle", "InRotationAngle", 3, -90, 90, 1, "°"), sl("Opening distance", "InDistance", 30, 0, 400, 10), edge("Closing: rotate around", "OutRotationEdge", "2"), sl("Closing angle", "OutRotationAngle", 3, -90, 90, 1, "°"), sl("Closing distance", "OutDistance", 30, 0, 400, 10) ],
    hidecursor: [ sl("Hide when the pointer hasn't moved for", "InactivityDuration", 0, 0, 60, 1, " s", "Never"), tog("Hide while typing", "HideOnTyping", true) ],
    login: [ tog("Fade to black", "FadeToBlack") ],
    magiclamp: [ dur("Duration", "AnimationDuration") ],
    mouseclick: [ color("Left button color", "Color1", "255,0,0"), color("Middle button color", "Color2", "0,255,0"), color("Right button color", "Color3", "0,0,255"),
        sl("Line width", "LineWidth", 1, 1, 10, 1, " px"), sl("Ring duration", "RingLife", 300, 100, 5000, 50, " ms"), sl("Ring size", "RingSize", 20, 1, 100, 1, " px"), sl("Number of rings", "RingCount", 2, 1, 10, 1), tog("Show text", "ShowText", true) ],
    mousemark: [ color("Color", "Color", "255,0,0"), sl("Line width", "LineWidth", 3, 1, 10, 1, " px"),
        tog("Draw with Shift", "Freedrawshift", true), tog("Draw with Meta", "Freedrawmeta", true), tog("Draw with Ctrl", "Freedrawcontrol"), tog("Draw with Alt", "Freedrawalt"),
        tog("Arrow with Shift", "Arrowdrawshift", true), tog("Arrow with Meta", "Arrowdrawmeta", true), tog("Arrow with Ctrl", "Arrowdrawcontrol", true), tog("Arrow with Alt", "Arrowdrawalt") ],
    overview: [ tog("Leave out minimized windows", "IgnoreMinimized"), tog("Include windows in search results", "FilterWindows", true), tog("Organize windows in the desktop grid", "OrganizedGrid", true) ],
    windowview: [ tog("Leave out minimized windows", "IgnoreMinimized") ],
    scale: [ dur("Duration", "Duration"), { type: "slider", title: "Opening size", key: "InScale", def: "0.8", min: 0, max: 200, step: 5, unit: "%", factor: 0.01 }, { type: "slider", title: "Closing size", key: "OutScale", def: "0.8", min: 0, max: 200, step: 5, unit: "%", factor: 0.01 } ],
    slide: [ sl("Horizontal gap between desktops", "HorizontalGap", 45, 0, 200, 5, " px"), sl("Vertical gap between desktops", "VerticalGap", 20, 0, 200, 5, " px"), tog("Slide the background too", "SlideBackground", true) ],
    thumbnailaside: [ sl("Maximum width", "MaxWidth", 200, 50, 500, 10, " px"), sl("Spacing", "Spacing", 10, 0, 100, 1, " px"), sl("Opacity", "Opacity", 50, 0, 100, 5, "%") ],
    trackmouse: [ tog("Use Meta", "Meta", true), tog("Use Ctrl", "Control", true), tog("Use Alt", "Alt"), tog("Use Shift", "Shift") ],
    translucency: [ sl("Windows being moved", "MoveResize", 80, 10, 100, 5, "%"), sl("Inactive windows", "Inactive", 100, 10, 100, 5, "%"), sl("Dialogs", "Dialogs", 100, 10, 100, 5, "%"), sl("Combo box lists", "ComboboxPopups", 100, 10, 100, 5, "%"), sl("Menus", "Menus", 100, 10, 100, 5, "%"),
        tog("Set each kind of menu separately", "IndividualMenuConfig"),
        when(sl("Drop-down menus", "DropdownMenus", 100, 10, 100, 5, "%"), "IndividualMenuConfig"), when(sl("Pop-up menus", "PopupMenus", 100, 10, 100, 5, "%"), "IndividualMenuConfig"), when(sl("Torn-off menus", "TornOffMenus", 100, 10, 100, 5, "%"), "IndividualMenuConfig"),
        tog("Leave out full-screen windows", "ExcludeFullScreen") ],
    wobblywindows: [ sl("Wobbliness", "WobblynessLevel", 0, 0, 4, 1), tog("Wobble when moving", "MoveWobble", true), tog("Wobble when resizing", "ResizeWobble", true), tog("Advanced", "AdvancedMode"),
        when(sl("Stiffness", "Stiffness", 15, 1, 50, 1), "AdvancedMode"), when(sl("Drag", "Drag", 80, 50, 100, 1), "AdvancedMode"), when(sl("Move factor", "MoveFactor", 10, 1, 25, 1), "AdvancedMode") ],
    fallapart: [ sl("Block size", "BlockSize", 40, 10, 200, 5, " px") ],
    sheet: [ dur("Duration", "AnimationTime") ],
    slidingpopups: [ dur("Opening duration", "SlideInTime"), dur("Closing duration", "SlideOutTime") ],
    shakecursor: [ sl("Pointer size", "Magnification", 3, 2, 10, 1, "×") ]
}
function when(row, key) { row.when = { key: key, def: "false", is: "true" }; return row }

function get(id) {
    if (id.indexOf("effect:") !== 0)
        return pages[id]
    var e = id.slice(7)
    return { title: "", trail: ["Personalization", "Desktop effects"], file: "kwinrc", group: "Effect-" + e, after: "effect:" + e,
             groups: [{ rows: effects[e] || [] }] }
}

// Nav entry that opens a spec page
function entry(id, icon, desc, title) {
    return { icon: icon, title: title || pages[id].title, desc: desc, page: "CfgPage.qml", props: { spec: id } }
}

// Search entries for every row of the given spec pages
function searchFor(ids) {
    var out = []
    function add(id, rows, icon, prefix) {
        rows.forEach(function (r) {
            if (r.rows)
                add(id, r.rows, r.icon, r.title + ": ")
            else
                out.push({ title: prefix + r.title, kw: (r.kw || "") + " " + pages[id].title.toLowerCase(),
                           icon: r.icon || icon, page: "CfgPage.qml", props: { spec: id } })
        })
    }
    ids.forEach(function (id) { pages[id].groups.forEach(function (g) { add(id, g.rows, "", "") }) })
    return out
}
