pragma Singleton
pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import qs.modules.common
import qs.modules.common.functions
/**
 * Pending package updates, written by ~/.local/bin/ii-update-check (user timer + end of ii-update).
 * count > 0 shows the bar pill; list holds "pkg old -> new" lines for the tooltip.
 */
Singleton {
    id: root
    property int count: 0
    property string list: ""

    function refresh(): void {
        countView.reload();
        listView.reload();
    }

    FileView {
        id: countView
        path: FileUtils.trimFileProtocol(`${Directories.state}/updates_pending`)
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.count = parseInt(text().trim()) || 0
        onLoadFailed: error => root.count = 0
    }

    FileView {
        id: listView
        path: FileUtils.trimFileProtocol(`${Directories.state}/updates_pending_list`)
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.list = text().trim()
        onLoadFailed: error => root.list = ""
    }

    Timer { // safety net in case a file change is missed
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
