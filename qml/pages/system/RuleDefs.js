.pragma library
// Window rule properties (kwin src/kcms/rules/rulesmodel.cpp, src/rulesettings.kcfg)

var setPolicies = [{ id: 3, name: "Apply initially" }, { id: 5, name: "Apply now" }, { id: 4, name: "Remember" },
                   { id: 2, name: "Force" }, { id: 6, name: "Force until closed" }, { id: 1, name: "Don't change" }]
var forcePolicies = [{ id: 2, name: "Force" }, { id: 6, name: "Force until closed" }, { id: 1, name: "Don't change" }]

var matches = [
    { key: "wmclass", name: "Window class (app)", icon: "fl:app_generic_20_regular" },
    { key: "title", name: "Window title", icon: "fl:text_font_20_regular" },
    { key: "windowrole", name: "Window role", icon: "fl:window_20_regular" },
    { key: "tag", name: "Window tag", icon: "fl:tag_20_regular" },
    { key: "clientmachine", name: "Computer (hostname)", icon: "fl:desktop_20_regular" }
]

// Bits of the "types" mask (NET::WindowType)
var types = [["Normal window", 0], ["Dialog", 5], ["Utility window", 8], ["Panel", 2], ["Toolbar", 3], ["Torn-off menu", 4],
             ["Splash screen", 9], ["Desktop", 1], ["Standalone menu bar", 7], ["On-screen display", 16]]
    .map(function (t) { return { name: t[0], bit: 1 << t[1] } })
var allTypes = 4294967295          // NET::AllTypesMask, what KDE writes for "all"
var shownTypes = types.reduce(function (m, t) { return m | t.bit }, 0)

function set(key, name, type, def, o) { return prop(key, name, type, def, false, o) }
function force(key, name, type, def, o) { return prop(key, name, type, def, true, o) }
function prop(key, name, type, def, isForce, o) {
    var p = { key: key, name: name, type: type, def: def, force: isForce }
    for (var k in o || {}) p[k] = o[k]
    return p
}
function list(ids, names) { return ids.map(function (id, i) { return { id: id, name: names[i] } }) }
var LEVELS = list(["0", "1", "2", "3", "4"], ["None", "Low", "Medium", "High", "Extreme"])

// type: bool | text | point ("x,y") | number | combo (options, or filled by the page)
// def: value a newly added property starts with
var props = [
    set("position", "Position", "point", "0,0", { hint: "x, y", desc: "Pixels from the top left corner" }),
    set("size", "Size", "point", "800,600", { hint: "width, height" }),
    set("maximizehoriz", "Maximized horizontally", "bool", "true"),
    set("maximizevert", "Maximized vertically", "bool", "true"),
    set("desktops", "Virtual desktop", "combo", ""),
    set("activity", "Activity", "combo", "00000000-0000-0000-0000-000000000000"),
    set("screen", "Display", "number", "0", { min: 0, max: 7, desc: "0 is the first display" }),
    set("fullscreen", "Full screen", "bool", "true"),
    set("minimize", "Minimized", "bool", "true"),
    force("placement", "Where it opens", "combo", "5", { options: list(["1", "0", "4", "9", "5", "3", "6", "7", "8"],
          ["Default", "Let the app choose", "Least overlap", "Maximized", "Centered", "Random", "Top left corner", "Under the mouse", "On the app's main window"]) }),
    set("ignoregeometry", "Ignore the size and position the app asks for", "bool", "true"),
    force("minsize", "Smallest size", "point", "1,1", { hint: "width, height" }),
    force("maxsize", "Largest size", "point", "32767,32767", { hint: "width, height" }),
    force("strictgeometry", "Obey the app's size limits", "bool", "false"),
    set("above", "Keep above other windows", "bool", "true"),
    set("below", "Keep below other windows", "bool", "true"),
    set("skiptaskbar", "Hide from the taskbar", "bool", "true"),
    set("skippager", "Hide from the desktop pager", "bool", "true"),
    set("skipswitcher", "Hide from Alt + Tab", "bool", "true"),
    set("shortcut", "Keyboard shortcut", "text", "", { hint: "Meta+Alt+K", desc: "Activates this window" }),
    set("noborder", "No title bar or frame", "bool", "true"),
    force("decocolor", "Title bar colors", "combo", "BreezeDark"),
    force("opacityactive", "Opacity while active", "number", "100", { min: 10, max: 100, unit: "%" }),
    force("opacityinactive", "Opacity while inactive", "number", "90", { min: 10, max: 100, unit: "%" }),
    force("fsplevel", "Focus stealing prevention", "combo", "1", { options: LEVELS }),
    force("fpplevel", "Focus protection", "combo", "0", { options: LEVELS }),
    force("acceptfocus", "Accept focus", "bool", "false"),
    force("disableglobalshortcuts", "Ignore global shortcuts", "bool", "true", { desc: "Keys go to this window instead of Plasma" }),
    force("closeable", "Can be closed", "bool", "false"),
    set("desktopfile", "Desktop file name", "text", "", { hint: "org.kde.konsole", desc: "Changes the icon and the taskbar group" }),
    force("blockcompositing", "Block compositing", "bool", "true"),
    force("layer", "Layer", "combo", "normal", { options: list(["desktop", "below", "normal", "above", "notification", "fullscreen", "popup", "critical-notification", "osd", "overlay"],
          ["Desktop", "Below", "Normal", "Above", "Notification", "Full screen", "Pop-up", "Critical notification", "On-screen display", "Overlay"]) }),
    force("adaptivesync", "Variable refresh rate", "bool", "false"),
    force("tearing", "Allow tearing", "bool", "true"),
    set("excludefromcapture", "Hide from screenshots and recordings", "bool", "true")
]
