import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

StyledPopup {
    id: root
    readonly property var lines: UpdatePending.list.length > 0 ? UpdatePending.list.split("\n") : []
    readonly property int maxShown: 12

    ColumnLayout {
        id: columnLayout
        anchors.centerIn: parent
        spacing: 4

        StyledPopupHeaderRow {
            icon: "system_update_alt"
            label: Translation.tr("%1 updates available").arg(UpdatePending.count)
        }

        Repeater {
            model: root.lines.slice(0, root.maxShown)

            delegate: RowLayout {
                Layout.fillWidth: true
                spacing: 16
                property var parts: modelData.split(" ")

                StyledText {
                    text: parts[0]
                    color: Appearance.colors.colOnSurfaceVariant
                }
                StyledText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    text: parts.slice(1).join(" ").replace("->", "→")
                    color: Appearance.colors.colOnSurfaceVariant
                    opacity: 0.7
                }
            }
        }

        StyledText {
            visible: root.lines.length > root.maxShown
            color: Appearance.colors.colOnSurfaceVariant
            text: Translation.tr("... and %1 more").arg(root.lines.length - root.maxShown)
        }

        StyledText {
            Layout.topMargin: 2
            color: Appearance.colors.colOnSurfaceVariant
            opacity: 0.7
            text: Translation.tr("Click to update")
        }
    }
}
