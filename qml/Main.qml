import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import WinSettings
import "."
import "Data.js" as Data

ApplicationWindow {
    id: win
    width: 1120
    height: 780
    minimumWidth: 760
    minimumHeight: 520
    visible: true
    title: "Settings"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    property int navIndex: 0
    readonly property bool maximized: visibility === Window.Maximized || visibility === Window.FullScreen
    readonly property int cornerRadius: maximized ? 0 : 8

    // Nav section switch: a new root page. The section's own item is highlighted
    // even when a page was opened from Home or search.
    function goTo(i) {
        if (i < 0 || i >= Data.nav.length || (i === navIndex && host.depth === 1 && sectionOf(host.currentItem) === i))
            return
        const n = Data.nav[i]
        if (host.reset(Qt.resolvedUrl(n.page), n.props))
            navIndex = i
    }
    function sectionOf(page) {
        return page && page.crumbs && page.crumbs.length ? Data.navIndexOf(page.crumbs[0]) : navIndex
    }
    function openPage(url, props) {
        if (host.push(Qt.resolvedUrl(url), props))
            navIndex = sectionOf(host.currentItem)
    }
    function back(index) {
        host.popTo(index)
        navIndex = sectionOf(host.currentItem)
    }

    Component.onCompleted: goTo(0)
    Timer {     // compile the section pages while idle
        property int next: 1
        interval: 150
        repeat: true
        running: next < Data.nav.length
        onTriggered: host.preload(Qt.resolvedUrl(Data.nav[next++].page))
    }

    Connections {
        target: Router
        function onOpen(page, props) { win.openPage(page, props) }
        function onBack() { win.back(host.depth - 2) }
        function onOpenNav(index) { win.goTo(index) }
        function onNavigateToCrumb(index) { win.navigateToCrumb(index) }
    }

    // Breadcrumb click: go back to the open page with that trail, else open the section
    function navigateToCrumb(index) {
        const crumbs = host.currentItem.crumbs
        const trail = crumbs.slice(0, index + 1).join("\n")
        for (let i = host.depth - 2; i >= 0; --i) {
            if (host.pages[i].crumbs.join("\n") === trail) {
                back(i)
                return
            }
        }
        goTo(Data.navIndexOf(crumbs[0]))
    }

    Shortcut { sequences: [StandardKey.Back, "Alt+Left"]; onActivated: Router.back() }
    Shortcut { sequence: "Ctrl+F"; onActivated: nav.focusSearch() }

    // Window surface: rounded 8px like Win11, square when maximized
    Rectangle {
        id: surface
        anchors.fill: parent
        radius: win.cornerRadius
        color: Theme.windowBg
        // Fake Mica: warm tint fading in from the right
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Theme.micaTint }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        TitleBar {
            Layout.fillWidth: true
            window: win
            canGoBack: host.depth > 1
            onBackClicked: Router.back()
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            NavPane {
                id: nav
                Layout.preferredWidth: win.width < 960 ? 260 : 300
                Layout.fillHeight: true
                currentIndex: win.navIndex
                onNavigate: (i) => win.goTo(i)
            }

            PageHost {
                id: host
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }

    // 1px window outline (follows the rounded corners)
    Rectangle {
        anchors.fill: parent
        radius: win.cornerRadius
        color: "transparent"
        border.color: Theme.windowBorder
        visible: !win.maximized
        z: 100
    }

    // Resize handles (frameless window)
    Item {
        anchors.fill: parent
        visible: !win.maximized
        z: 101
        readonly property int m: 6
        MouseArea { x: 0; y: parent.m; width: parent.m; height: parent.height - 2 * parent.m
            cursorShape: Qt.SizeHorCursor; onPressed: win.startSystemResize(Qt.LeftEdge) }
        MouseArea { x: parent.width - parent.m; y: parent.m; width: parent.m; height: parent.height - 2 * parent.m
            cursorShape: Qt.SizeHorCursor; onPressed: win.startSystemResize(Qt.RightEdge) }
        MouseArea { x: parent.m; y: 0; width: parent.width - 2 * parent.m; height: 4
            cursorShape: Qt.SizeVerCursor; onPressed: win.startSystemResize(Qt.TopEdge) }
        MouseArea { x: parent.m; y: parent.height - parent.m; width: parent.width - 2 * parent.m; height: parent.m
            cursorShape: Qt.SizeVerCursor; onPressed: win.startSystemResize(Qt.BottomEdge) }
        MouseArea { x: 0; y: 0; width: parent.m; height: parent.m
            cursorShape: Qt.SizeFDiagCursor; onPressed: win.startSystemResize(Qt.LeftEdge | Qt.TopEdge) }
        MouseArea { x: parent.width - parent.m; y: 0; width: parent.m; height: parent.m
            cursorShape: Qt.SizeBDiagCursor; onPressed: win.startSystemResize(Qt.RightEdge | Qt.TopEdge) }
        MouseArea { x: 0; y: parent.height - parent.m; width: parent.m; height: parent.m
            cursorShape: Qt.SizeBDiagCursor; onPressed: win.startSystemResize(Qt.LeftEdge | Qt.BottomEdge) }
        MouseArea { x: parent.width - parent.m; y: parent.height - parent.m; width: parent.m; height: parent.m
            cursorShape: Qt.SizeFDiagCursor; onPressed: win.startSystemResize(Qt.RightEdge | Qt.BottomEdge) }
    }
}
