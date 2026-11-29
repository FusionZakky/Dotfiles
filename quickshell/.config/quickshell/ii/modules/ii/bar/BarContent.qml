import qs.modules.ii.bar.weather
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Bar content region
    id: root

    property var screen: root.QsWindow.window?.screen
    property var brightnessMonitor: Brightness.getMonitorForScreen(screen)
    property real useShortenedForm: (Appearance.sizes.barHellaShortenScreenWidthThreshold >= screen?.width) ? 2 : (Appearance.sizes.barShortenScreenWidthThreshold >= screen?.width) ? 1 : 0
    readonly property int centerSideModuleWidth: (useShortenedForm == 2) ? Appearance.sizes.barCenterSideModuleWidthHellaShortened : (useShortenedForm == 1) ? Appearance.sizes.barCenterSideModuleWidthShortened : Appearance.sizes.barCenterSideModuleWidth

    component VerticalBarSeparator: Rectangle {
        Layout.topMargin: Appearance.sizes.baseBarHeight / 3
        Layout.bottomMargin: Appearance.sizes.baseBarHeight / 3
        Layout.fillHeight: true
        implicitWidth: 1
        color: Appearance.colors.colOutlineVariant
    }

    // Background shadow
    Loader {
        active: Config.options.bar.showBackground && Config.options.bar.cornerStyle === 1 && Config.options.bar.floatStyleShadow && !Config.options.bar.islands.enable
        anchors.fill: barBackground
        sourceComponent: StyledRectangularShadow {
            anchors.fill: undefined
            target: barBackground
        }
    }
    // Background
    Rectangle {
        id: barBackground
        anchors {
            fill: parent
            margins: Config.options.bar.cornerStyle === 1 ? (Appearance.sizes.hyprlandGapsOut) : 0
        }
        color: (Config.options.bar.showBackground && !Config.options.bar.islands.enable) ? Appearance.colors.colLayer0 : "transparent"
        radius: Config.options.bar.cornerStyle === 1 ? Appearance.rounding.windowRounding : 0
        border.width: Config.options.bar.cornerStyle === 1 ? 1 : 0
        border.color: Appearance.colors.colLayer0Border
    }

    FocusedScrollMouseArea { // Left side | scroll to change brightness
        id: barLeftSideMouseArea

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
            right: middleSection.left
        }
        implicitWidth: leftSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Brightness.decreaseBrightness()
        onScrollUp: Brightness.increaseBrightness()
        onMovedAway: GlobalStates.osdBrightnessOpen = false
        onPressed: event => {
            if (event.button === Qt.LeftButton)
                GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
        }

        ScrollHint {
            reveal: barLeftSideMouseArea.hovered
            icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
            tooltipText: Translation.tr("Scroll to change brightness")
            side: "left"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: leftSectionRowLayout
            anchors.fill: parent
            spacing: Config.options.bar.islands.gap

            Row { // Icon + workspace pills, kept as two separate BarGroups but tightly spaced as a pair
                id: leftIconWorkspacesRow
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Appearance.rounding.screenRounding
                Layout.rightMargin: Appearance.rounding.screenRounding
                spacing: Config.options.bar.islands.gap

                BarGroup { // Icon
                    id: leftIconGroup
                    anchors.verticalCenter: parent.verticalCenter
                    padding: Config.options.bar.islands.padding

                    LeftSidebarButton {
                        id: leftSidebarButton
                        colBackground: barLeftSideMouseArea.hovered ? Appearance.colors.colLayer1Hover : ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
                    }
                }

                BarGroup { // Workspace dots
                    id: leftWorkspacesGroup
                    anchors.verticalCenter: parent.verticalCenter
                    padding: Config.options.bar.islands.padding

                    Workspaces {
                        id: workspacesWidget
                        Layout.fillHeight: true
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.RightButton
                            onPressed: event => {
                                if (event.button === Qt.RightButton) {
                                    GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Row { // Middle section - Clock only, truly centered
        id: middleSection
        anchors {
            top: parent.top
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }

        BarGroup {
            id: middleCenterGroup
            anchors.verticalCenter: parent.verticalCenter
            padding: Config.options.bar.islands.padding

            ClockWidget {
                showDate: Config.options.bar.verbose
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }

    FocusedScrollMouseArea { // Right side | scroll to change volume
        id: barRightSideMouseArea

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: middleSection.right
            right: parent.right
        }
        implicitWidth: rightSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Audio.decrementVolume();
        onScrollUp: Audio.incrementVolume();
        onMovedAway: GlobalStates.osdVolumeOpen = false;
        onPressed: event => {
            if (event.button === Qt.LeftButton) {
                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }
        }

        ScrollHint {
            reveal: barRightSideMouseArea.hovered
            icon: "volume_up"
            tooltipText: Translation.tr("Scroll to change volume")
            side: "right"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: rightSectionRowLayout
            anchors.fill: parent
            spacing: Config.options.bar.islands.gap
            layoutDirection: Qt.RightToLeft

            BarGroup {
                id: batteryGroup
                visible: (root.useShortenedForm < 2 && Battery.available)
                Layout.alignment: Qt.AlignVCenter
                Layout.rightMargin: Appearance.rounding.screenRounding
                padding: Config.options.bar.islands.padding

                BatteryIndicator {}
            }

            BarGroup { // Pending package updates: only shown when something needs updating
                id: updateGroup
                visible: UpdatePending.count > 0 && root.useShortenedForm < 2
                Layout.alignment: Qt.AlignVCenter
                padding: Config.options.bar.islands.padding

                MouseArea { // hover target for the popup (clicks go to the button inside)
                    id: updateHover
                    implicitWidth: updateButton.implicitWidth
                    implicitHeight: updateButton.implicitHeight
                    hoverEnabled: !Config.options.bar.tooltips.clickToShow
                    acceptedButtons: Qt.NoButton

                    RippleButton {
                        id: updateButton

                        implicitWidth: updateRow.implicitWidth + 10 * 2
                        implicitHeight: updateRow.implicitHeight + 5 * 2

                        buttonRadius: Appearance.rounding.full
                        colBackground: ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
                        colBackgroundHover: Appearance.colors.colLayer1Hover
                        colRipple: Appearance.colors.colLayer1Active

                        onPressed: {
                            // same terminal as the Super popup's Update button (pkg-installer-term, same size), running ii-update
                            const w = Math.round((root.screen?.width ?? 1920) * 0.7 * 0.95);
                            const h = Math.round((root.screen?.height ?? 1200) * 0.75 * 0.95);
                            Quickshell.execDetached(["foot", "-a", "pkg-installer-term", "-w", w + "x" + h, "-e", "bash", "-c", "~/.local/bin/ii-update; echo; read -p 'Press enter to close...'"]);
                        }

                        RowLayout {
                            id: updateRow
                            anchors.centerIn: parent
                            spacing: 4

                            MaterialSymbol {
                                text: "system_update_alt"
                                iconSize: Appearance.font.pixelSize.larger
                                color: Appearance.m3colors.m3primary
                            }
                            StyledText {
                                text: UpdatePending.count
                                font.pixelSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colOnLayer0
                                Layout.alignment: Qt.AlignVCenter
                            }
                        }
                    }

                    UpdatesPopup {
                        hoverTarget: updateHover
                    }
                }
            }

            BarGroup { // Status icons + system tray, merged into one island
                id: rightIndicatorsGroup
                Layout.alignment: Qt.AlignVCenter
                padding: Config.options.bar.islands.padding

                RippleButton { // status icons (volume/mic/notifications/network/bluetooth)
                    id: rightSidebarButton

                    implicitWidth: indicatorsRowLayout.implicitWidth + 10 * 2
                    implicitHeight: indicatorsRowLayout.implicitHeight + 5 * 2

                    buttonRadius: Appearance.rounding.full
                    colBackground: barRightSideMouseArea.hovered ? Appearance.colors.colLayer1Hover : ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
                    colBackgroundHover: Appearance.colors.colLayer1Hover
                    colRipple: Appearance.colors.colLayer1Active
                    colBackgroundToggled: Appearance.colors.colSecondaryContainer
                    colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                    colRippleToggled: Appearance.colors.colSecondaryContainerActive
                    toggled: GlobalStates.sidebarRightOpen
                    property color colText: toggled ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colOnLayer0

                    Behavior on colText {
                        animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                    }

                    onPressed: {
                        GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
                    }

                    RowLayout {
                        id: indicatorsRowLayout
                        anchors.centerIn: parent
                        property real realSpacing: 15
                        spacing: 0

                        Revealer {
                            reveal: Audio.sink?.audio?.muted ?? false
                            Layout.fillHeight: true
                            Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                            Behavior on Layout.rightMargin {
                                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                            }
                            MaterialSymbol {
                                text: "volume_off"
                                iconSize: Appearance.font.pixelSize.larger
                                color: rightSidebarButton.colText
                            }
                        }
                        Revealer {
                            reveal: Audio.source?.audio?.muted ?? false
                            Layout.fillHeight: true
                            Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                            Behavior on Layout.rightMargin {
                                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                            }
                            MaterialSymbol {
                                text: "mic_off"
                                iconSize: Appearance.font.pixelSize.larger
                                color: rightSidebarButton.colText
                            }
                        }
                        Revealer {
                            reveal: Notifications.silent || Notifications.unread > 0
                            Layout.fillHeight: true
                            Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                            implicitHeight: reveal ? notificationUnreadCount.implicitHeight : 0
                            implicitWidth: reveal ? notificationUnreadCount.implicitWidth : 0
                            Behavior on Layout.rightMargin {
                                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                            }
                            NotificationUnreadCount {
                                id: notificationUnreadCount
                            }
                        }
                        MaterialSymbol {
                            Layout.rightMargin: indicatorsRowLayout.realSpacing
                            text: Network.materialSymbol
                            iconSize: Appearance.font.pixelSize.larger
                            color: rightSidebarButton.colText
                        }
                        MaterialSymbol {
                            visible: BluetoothStatus.available
                            text: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                            iconSize: Appearance.font.pixelSize.larger
                            color: rightSidebarButton.colText
                        }
                    }
                }

                SysTray {
                    id: sysTrayWidget
                    visible: root.useShortenedForm === 0 && (sysTrayWidget.pinnedItems.length > 0 || sysTrayWidget.unpinnedItems.length > 0)
                    Layout.fillHeight: true
                    invertSide: Config?.options.bar.bottom
                }
            }

            MouseArea { // Resources + Media, merged back into one pill
                id: rightCenterGroup
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: root.centerSideModuleWidth
                implicitHeight: rightCenterGroupContent.implicitHeight

                onPressed: {
                    GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
                }

                BarGroup {
                    id: rightCenterGroupContent
                    anchors.fill: parent
                    padding: Config.options.bar.islands.padding

                    Resources {
                        alwaysShowAllResources: root.useShortenedForm === 2
                        Layout.fillWidth: root.useShortenedForm === 2
                    }

                    Media {
                        visible: root.useShortenedForm < 2
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                    }

                    UtilButtons {
                        visible: (Config.options.bar.verbose && root.useShortenedForm === 0)
                        Layout.alignment: Qt.AlignVCenter
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            Loader {
                active: Config.options.bar.weather.enable

                sourceComponent: BarGroup {
                    padding: Config.options.bar.islands.padding
                    WeatherBar {}
                }
            }
        }
    }
}
