import QtQuick
import "."

// Page stack with the Windows 11 page motion. Used instead of StackView, which
// can show two pages at once and leaves a popped-to page at opacity 0.
//   1. the old page's title goes away at once, its content fades out (durFaster)
//   2. only then does the new content enter (SettingsPage.playEntrance)
// Old and new content are never visible together. Any navigation during a
// transition finishes the running one first, so fast clicks respond at once.
Item {
    id: host
    clip: true
    property Item currentItem: null
    property int depth: 0
    property var pages: []          // open pages, root first
    property Item leaving: null     // page playing its exit
    property bool dropLeaving: false

    // Replace everything with a new root page (nav section switch)
    function reset(url, props) {
        const page = create(url, props)
        if (!page)
            return false
        const old = pages
        pages = [page]
        swap(page, "nav", old)
        return true
    }

    // Open a sub page
    function push(url, props) {
        const page = create(url, props)
        if (!page)
            return false
        pages = pages.concat([page])
        swap(page, "push", [])
        return true
    }

    // Go back to pages[index]
    function popTo(index) {
        if (index < 0 || index >= pages.length - 1)
            return
        const gone = pages.slice(index + 1)
        pages = pages.slice(0, index + 1)
        swap(pages[index], "pop", gone)
    }

    // Compile a page ahead of time so its first opening doesn't stutter
    function preload(url) {
        Qt.createComponent(url, Component.Asynchronous, host)
    }

    function create(url, props) {
        const c = Qt.createComponent(url)
        if (c.status !== Component.Ready) {
            console.warn("Can't open page:", c.errorString())
            return null
        }
        const page = c.createObject(host, Object.assign({}, props || {}, { visible: false }))
        if (page) {
            page.width = Qt.binding(() => host.width)
            page.height = Qt.binding(() => host.height)
        }
        return page
    }

    function settle() {             // jump to the end of a running transition
        exit.stop()
        if (!leaving)
            return
        const page = leaving
        leaving = null
        page.visible = false
        page.opacity = 1
        page.x = 0
        page.y = 0
        if (dropLeaving)
            page.destroy()
    }

    function swap(page, motion, gone) {
        settle()
        const old = currentItem
        for (const g of gone)
            if (g !== old)
                g.destroy()
        currentItem = page
        depth = pages.length
        if (old) {
            old.headerVisible = false
            leaving = old
            dropLeaving = gone.indexOf(old) >= 0
            exitX.to = motion === "push" ? -Theme.drillOffset : motion === "pop" ? Theme.drillOffset : 0
            exitY.to = motion === "nav" ? -Theme.entranceOffset / 6 : 0
            exit.start()
        }
        page.visible = true
        page.playEntrance(motion, old ? Theme.durFaster : 0)
        page.forceActiveFocus()
    }

    ParallelAnimation {
        id: exit
        NumberAnimation { target: host.leaving; property: "opacity"; to: 0; duration: Theme.durFaster }
        NumberAnimation { id: exitX; target: host.leaving; property: "x"; duration: Theme.durFaster; easing.type: Easing.InQuad }
        NumberAnimation { id: exitY; target: host.leaving; property: "y"; duration: Theme.durFaster; easing.type: Easing.InQuad }
        onFinished: host.settle()
    }
}
