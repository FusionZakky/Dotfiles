import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

ContentPage {
    id: page
    forceWidth: true

    property string tool: Quickshell.env("HOME") + "/.local/bin/hyprii"
    property var values: ({})
    property var pending: ({})
    property bool loaded: false

    function val(key, fallback) {
        const v = page.values[key];
        return v === undefined ? fallback : v;
    }

    function setOpt(key, v) {
        if (!page.loaded || page.values[key] === v)
            return;
        const cur = Object.assign({}, page.values);
        cur[key] = v;
        page.values = cur;
        const q = Object.assign({}, page.pending);
        q[key] = v;
        page.pending = q;
        flushTimer.restart();
    }

    Process {
        id: getProc
        command: [page.tool, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    page.values = JSON.parse(text);
                } catch (e) {
                    console.log("hyprii get failed: " + e);
                }
                page.loaded = true;
            }
        }
    }

    Timer {
        id: flushTimer
        interval: 250
        onTriggered: {
            const q = page.pending;
            page.pending = ({});
            for (const k in q)
                Quickshell.execDetached([page.tool, "set", k, String(q[k])]);
        }
    }

    Component.onCompleted: getProc.running = true

    ContentSection {
        icon: "tune"
        title: Translation.tr("Full Hyprland settings")

        RippleButtonWithIcon {
            materialIcon: "open_in_new"
            mainText: Translation.tr("Open HyprMod")
            onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hyprmod"])
        }
    }

    ContentSection {
        icon: "space_dashboard"
        title: Translation.tr("Gaps")

        ConfigRow {
            uniform: true
            ConfigSpinBox {
                icon: "grid_view"
                text: Translation.tr("Inner gaps")
                value: page.val("general:gaps_in", 5)
                from: 0
                to: 100
                stepSize: 1
                onValueChanged: {
                    page.setOpt("general:gaps_in", value);
                }
            }
            ConfigSpinBox {
                icon: "fullscreen"
                text: Translation.tr("Outer gaps")
                value: page.val("general:gaps_out", 5)
                from: 0
                to: 100
                stepSize: 1
                onValueChanged: {
                    page.setOpt("general:gaps_out", value);
                }
            }
        }
    }

    ContentSection {
        icon: "border_outer"
        title: Translation.tr("Borders")

        ConfigRow {
            uniform: true
            ConfigSpinBox {
                icon: "border_outer"
                text: Translation.tr("Border size")
                value: page.val("general:border_size", 2)
                from: 0
                to: 20
                stepSize: 1
                onValueChanged: {
                    page.setOpt("general:border_size", value);
                }
            }
            ConfigSpinBox {
                icon: "rounded_corner"
                text: Translation.tr("Rounding")
                value: page.val("decoration:rounding", 10)
                from: 0
                to: 50
                stepSize: 1
                onValueChanged: {
                    page.setOpt("decoration:rounding", value);
                }
            }
        }
        ConfigSwitch {
            buttonIcon: "open_in_full"
            text: Translation.tr("Resize on border")
            checked: page.val("general:resize_on_border", false)
            onCheckedChanged: {
                page.setOpt("general:resize_on_border", checked);
            }
            StyledToolTip {
                text: Translation.tr("Drag window borders to resize them")
            }
        }
    }
}
