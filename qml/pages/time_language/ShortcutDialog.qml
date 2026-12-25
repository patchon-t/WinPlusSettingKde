import QtQuick
import QtQuick.Layouts
import WinSettings
import "../.."
import "../accounts"

// Records the keys of one shortcut. While it is open KDE's global shortcuts are paused,
// so pressing e.g. Meta+D is recorded instead of showing the desktop.
AccDialog {
    id: dlg
    property string component
    property var action: ({ id: "", name: "", keys: [], defaults: [] })
    property var keys: []            // [{ combo, text }]
    property string hint: ""         // modifiers held so far
    property var owner: ({})         // action that already uses the last keys

    function edit(comp, act) {
        component = comp
        action = act
        keys = act.keys.slice()
        hint = ""
        owner = ({})
        open()
    }

    title: action.name
    message: "Press the keys you want to use. Remove a shortcut to turn it off."
    acceptText: owner.action !== undefined ? "Reassign" : "Save"
    onShown: { Backend.plmBlockShortcuts(true); rec.forceActiveFocus() }
    onClosed: Backend.plmBlockShortcuts(false)
    Component.onDestruction: Backend.plmBlockShortcuts(false)
    onConfirmed: Backend.plmSetShortcut(component, action.id, keys.map(k => k.combo))

    Flow {
        Layout.fillWidth: true
        spacing: 8
        visible: dlg.keys.length > 0
        Repeater {
            model: dlg.keys
            delegate: Rectangle {
                id: chip
                required property var modelData
                required property int index
                height: 32
                width: chipRow.implicitWidth + 16
                radius: Theme.radius
                color: Theme.controlBg
                border.color: Theme.controlBorder
                RowLayout {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 4
                    FText { text: chip.modelData.text }
                    IconButton {
                        implicitWidth: 24
                        implicitHeight: 24
                        icon: "fl:dismiss_20_regular"
                        onClicked: {
                            dlg.keys = dlg.keys.filter((k, i) => i !== chip.index)
                            dlg.owner = ({})
                            rec.forceActiveFocus()
                        }
                    }
                }
            }
        }
    }
    Rectangle {
        id: rec
        Layout.fillWidth: true
        implicitHeight: 72
        radius: Theme.radius
        color: Theme.controlBgFocus
        border.color: activeFocus ? Theme.accent : Theme.controlBorder
        border.width: activeFocus ? 2 : 1
        activeFocusOnTab: false

        function press(e) {
            e.accepted = true
            if (e.isAutoRepeat)
                return
            const r = Backend.plmKeyCombo(e.key, e.modifiers)
            if (!r.done) {
                dlg.hint = r.text
                return
            }
            dlg.hint = ""
            if (!dlg.keys.some(k => k.combo === r.combo))
                dlg.keys = dlg.keys.concat([{ combo: r.combo, text: r.text }])
            dlg.owner = Backend.plmShortcutOwner(dlg.component, dlg.action.id, r.combo)
        }
        Keys.onShortcutOverride: (e) => e.accepted = true
        Keys.onPressed: (e) => press(e)
        Keys.onReleased: (e) => { e.accepted = true; dlg.hint = "" }

        FText {
            anchors.centerIn: parent
            text: dlg.hint || (rec.activeFocus ? "Waiting for keys…" : "Click here, then press the keys")
            color: dlg.hint ? Theme.text : Theme.textSecondary
            font.pixelSize: dlg.hint ? Theme.fontSubtitle : Theme.fontBody
        }
        MouseArea { anchors.fill: parent; onClicked: rec.forceActiveFocus() }
    }
    FText {
        visible: dlg.owner.action !== undefined
        text: "Already used by “" + dlg.owner.name + "” (" + dlg.owner.componentName + "). Saving takes it away from there."
        color: Theme.textSecondary
        font.pixelSize: Theme.fontCaption
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
    LinkText {
        visible: dlg.action.defaults.length > 0 && JSON.stringify(dlg.keys) !== JSON.stringify(dlg.action.defaults)
        text: "Use the default (" + dlg.action.defaults.map(k => k.text).join(", ") + ")"
        onClicked: { dlg.keys = dlg.action.defaults.slice(); dlg.owner = ({}); rec.forceActiveFocus() }
    }
}
