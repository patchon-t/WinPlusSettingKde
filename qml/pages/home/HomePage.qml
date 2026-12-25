import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WinSettings
import "../.."

SettingsPage {
    id: page
    crumbs: ["Home"]
    maxContentWidth: 1200

    component StatusTile: Item {
        id: tile
        property string icon
        property string title
        property string subtitle
        signal clicked()
        implicitWidth: tr.implicitWidth + 16
        implicitHeight: tr.implicitHeight + 12
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: tma.containsMouse ? Theme.subtleHover : "transparent"
        }
        RowLayout {
            id: tr
            anchors.centerIn: parent
            spacing: 10
            Icon { name: tile.icon; size: 20 }
            ColumnLayout {
                spacing: 0
                FText { text: tile.title; font.pixelSize: 13; font.weight: Font.DemiBold }
                FText { text: tile.subtitle; font.pixelSize: Theme.fontCaption; color: Theme.textSecondary; visible: text.length > 0 }
            }
        }
        MouseArea { id: tma; anchors.fill: parent; hoverEnabled: true; onClicked: tile.clicked() }
    }

    // ---------------------------------------------------------- device header
    RowLayout {
        Layout.fillWidth: true
        Layout.bottomMargin: 20
        spacing: 16

        Rectangle {  // screen preview with bezel
            implicitWidth: 96
            implicitHeight: 62
            radius: 6
            color: Backend.wallpaperUrl.length ? "#1a1a1a" : Theme.accent   // no wallpaper found: accent tile
            Image {
                anchors.fill: parent
                anchors.margins: 3
                source: Backend.wallpaperUrl
                sourceSize.width: 200
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                clip: true
            }
        }
        ColumnLayout {
            spacing: 1
            FText { text: Backend.hostname; font.pixelSize: Theme.fontSubtitle; font.weight: Font.DemiBold }
            FText {
                text: Backend.deviceModel
                visible: text.length > 0
                font.pixelSize: Theme.fontCaption
                color: Theme.textSecondary
            }
            LinkText { text: "Rename"; onClicked: renameDialog.open() }
        }
        Item { Layout.fillWidth: true }
        StatusTile {
            icon: Backend.networkType === "wifi" ? "fl:wifi_1_20_regular" : "fl:desktop_20_regular"
            title: Backend.networkName.length ? Backend.networkName : "Not connected"
            subtitle: Backend.networkName.length ? "Connected" : ""
            onClicked: Router.open("pages/network/WifiPage.qml", {})
        }
        StatusTile {
            icon: "fl:arrow_sync_20_color"
            title: "System updates"
            subtitle: "Check for updates"
            onClicked: Router.openNav(11)   // System updates
        }
    }

    // ---------------------------------------------------------- two columns
    GridLayout {
        Layout.fillWidth: true
        columns: page.width > 860 ? 2 : 1
        columnSpacing: 8
        rowSpacing: 8

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 100
            Layout.alignment: Qt.AlignTop
            spacing: 8

            HomeCard {
                title: "Recommended settings"
                subtitle: "Recent and commonly used settings"
                HomeRow { icon: "fl:storage_20_regular"; title: "Storage"; onClicked: Router.open("pages/system/StoragePage.qml", {}) }
                HomeRow { icon: "fl:paint_brush_20_regular"; title: "Themes"; onClicked: Router.open("pages/personalization/ThemesPage.qml", {}) }
                HomeRow { icon: "fl:desktop_20_regular"; title: "Display"; onClicked: Router.open("pages/system/DisplayPage.qml", {}) }
            }

            HomeCard {
                title: "Personalize your device"
                GridLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 18
                    Layout.rightMargin: 18
                    Layout.bottomMargin: 18
                    columns: 3
                    columnSpacing: 8
                    rowSpacing: 8
                    Repeater {
                        model: Backend.wallpapers.slice(0, 6)
                        delegate: Rectangle {
                            id: wp
                            required property var modelData
                            readonly property bool selected: modelData.path === Backend.wallpaper
                            Layout.fillWidth: true
                            Layout.preferredHeight: 70
                            radius: 6
                            color: "transparent"
                            border.width: selected ? 2 : (wma.containsMouse ? 1 : 0)
                            border.color: selected ? Theme.accent : Theme.strongStroke
                            Image {
                                anchors.fill: parent
                                anchors.margins: wp.selected ? 4 : 0
                                source: wp.modelData.thumb
                                sourceSize.width: 260
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                clip: true
                            }
                            MouseArea {
                                id: wma
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Backend.setWallpaper(wp.modelData.path)
                            }
                        }
                    }
                }
                HomeRow {
                    icon: "fl:dark_theme_20_regular"
                    title: "Color mode"
                    clickable: false
                    FluentCombo {
                        model: ["Light", "Dark"]
                        currentIndex: Backend.dark ? 1 : 0
                        onActivated: (i) => Backend.setDark(i === 1)
                    }
                }
                HomeRow {
                    icon: "fl:color_20_regular"
                    title: "Colors"
                    subtitle: "Accent color, transparency effects"
                    onClicked: Router.open("pages/personalization/ColorsPage.qml", {})
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 100
            Layout.alignment: Qt.AlignTop
            spacing: 8

            HomeCard {
                title: "Bluetooth devices"
                subtitle: "Manage, add, and remove devices"
                HomeRow {
                    icon: "fl:bluetooth_20_regular"
                    title: "Bluetooth"
                    subtitle: Backend.bluetoothAvailable ? "Discoverable as \"" + Backend.hostname + "\"" : "No Bluetooth adapter found"
                    clickable: false
                    FluentToggle {
                        enabled: Backend.bluetoothAvailable
                        checked: Backend.bluetoothOn
                        onToggled: (c) => Backend.setBluetooth(c)
                    }
                }
                HomeRow {
                    title: "View all devices"
                    onClicked: Router.open("pages/bluetooth/DevicesPage.qml", {})
                    FluentButton { text: "Add device"; onClicked: Router.openNav(2) }
                }
            }

            HomeCard {
                icon: "fl:hard_drive_20_regular"
                title: "Storage"
                subtitle: Backend.storageText
                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 18
                    Layout.rightMargin: 18
                    implicitHeight: 4
                    radius: 2
                    color: Theme.divider
                    Rectangle {
                        width: parent.width * Backend.storageRatio
                        height: parent.height
                        radius: 2
                        color: Backend.storageRatio > 0.9 ? "#c42b1c" : Theme.accent
                    }
                }
                FluentButton {
                    text: "See what's using space"
                    Layout.leftMargin: 18
                    Layout.topMargin: 16
                    Layout.bottomMargin: 18
                    onClicked: Router.open("pages/system/StoragePage.qml", {})
                }
            }

            HomeCard {
                icon: "start-here-kde|distributor-logo|fl:info_20_regular"
                title: Backend.osName
                subtitle: (Backend.plasmaVersion.length ? "KDE Plasma " + Backend.plasmaVersion + "  ·  " : "")
                          + "Kernel " + Backend.kernel
                FluentButton {
                    text: "About this PC"
                    Layout.leftMargin: 18
                    Layout.bottomMargin: 18
                    onClicked: Router.open("pages/system/AboutPage.qml", {})
                }
            }
        }
    }

    // ---------------------------------------------------------- rename dialog
    Popup {
        id: renameDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        width: 420
        padding: 0
        onOpened: { nameField.text = Backend.hostname; nameField.selectAll(); nameField.forceActiveFocus() }
        Overlay.modal: Rectangle {      // smoke layer, fades with the dialog
        color: Qt.rgba(0, 0, 0, 0.3)
        Behavior on opacity { NumberAnimation { duration: Theme.durFast } }
    }
        background: FlyoutBackground {}
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.durFast
                easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.decelerate }
            NumberAnimation { property: "scale"; from: 1.05; to: 1; duration: Theme.durNormal
                easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.decelerate }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1; to: 0; duration: Theme.durFaster }
            NumberAnimation { property: "scale"; from: 1; to: 1.05; duration: Theme.durFast
                easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.accelerate }
        }

        contentItem: ColumnLayout {
            spacing: 0
            ColumnLayout {
                Layout.margins: 24
                spacing: 12
                FText { text: "Rename your PC"; font.pixelSize: Theme.fontSubtitle; font.weight: Font.DemiBold }
                FText {
                    text: "Letters, numbers and hyphens only. You'll be asked for your password."
                    font.pixelSize: Theme.fontCaption
                    color: Theme.textSecondary
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
                TextField {
                    id: nameField
                    Layout.fillWidth: true
                    implicitHeight: 32
                    color: Theme.text
                    font.pixelSize: Theme.fontBody
                    leftPadding: 11
                    validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9][A-Za-z0-9-]{0,62}/ }
                    background: Rectangle {
                        radius: Theme.radius
                        color: Theme.controlBgFocus
                        border.color: Theme.controlBorder
                        Rectangle {
                            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                            height: nameField.activeFocus ? 2 : 1
                            color: nameField.activeFocus ? Theme.accent : Theme.controlBorderBottom
                        }
                    }
                    onAccepted: okBtn.clicked()
                }
            }
            Rectangle {  // dialog footer
                Layout.fillWidth: true
                implicitHeight: 80
                color: Theme.dark ? "#202020" : "#f3f3f3"
                radius: Theme.radiusLarge
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 24
                    spacing: 8
                    FluentButton {
                        id: okBtn
                        text: "Rename"
                        accent: true
                        Layout.fillWidth: true
                        enabled: nameField.acceptableInput
                        onClicked: { Backend.renameHost(nameField.text); renameDialog.close() }
                    }
                    FluentButton { text: "Cancel"; Layout.fillWidth: true; onClicked: renameDialog.close() }
                }
            }
        }
    }
}
