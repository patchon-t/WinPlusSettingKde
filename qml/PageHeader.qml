import QtQuick
import QtQuick.Layouts
import "."

// "System  >  Display" breadcrumb title. When it doesn't fit, the first parts
// collapse into "…" (opens the last hidden one) and a long page name is elided.
RowLayout {
    id: h
    property var crumbs: []
    property real available: 100000
    spacing: 12
    width: Math.min(implicitWidth, available)

    FontMetrics { id: fm; font.family: ref.font.family; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold }
    FText { id: ref; visible: false }
    readonly property int hidden: {
        let total = 0
        for (let i = 0; i < crumbs.length; ++i)
            total += fm.advanceWidth(crumbs[i]) + (i ? 40 : 0)
        let n = 0
        while (total > available && n < crumbs.length - 2) {
            total -= fm.advanceWidth(crumbs[n]) + 40
            if (n === 0)
                total += fm.advanceWidth("…") + 40
            ++n
        }
        return n
    }

    Repeater {
        model: h.crumbs
        delegate: RowLayout {
            id: crumb
            required property var modelData
            required property int index
            readonly property bool last: index === h.crumbs.length - 1
            visible: index >= h.hidden - 1
            spacing: 12
            Layout.fillWidth: last
            FText {
                text: crumb.index < h.hidden ? "…" : crumb.modelData
                font.pixelSize: Theme.fontTitle
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                Layout.fillWidth: crumb.last
                color: crumb.last || cma.containsMouse ? Theme.text : Theme.textSecondary
                Behavior on color { ColorAnimation { duration: Theme.durFaster } }
                MouseArea {
                    id: cma
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !crumb.last
                    onClicked: Router.navigateToCrumb(crumb.index)
                }
            }
            Glyph {
                visible: !crumb.last
                lines: Theme.gChevronRight
                width: 16
                height: 16
                stroke: 1.5
                color: Theme.textSecondary
            }
        }
    }
}
