pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
id: root
property var entries: []
property bool loadFailed: false
property string lastJson: ""

function refresh() { if (!scanProc.running) scanProc.running = true }

Component.onCompleted: refresh()

// localsendd writes received files straight into ~/Downloads/LocalSend, so list that folder
readonly property string scanScript: `
import json, os
d = os.path.expanduser("~/Downloads/LocalSend")
exts = (".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp")
out = []
senders = {}
try:
    for line in open(os.path.expanduser("~/.local/share/localsend-notify/senders.tsv"), encoding="utf-8"):
        k, _, v = line.rstrip().partition(chr(9))
        if v:
            senders[k] = v
except OSError:
    pass
try:
    for n in os.listdir(d):
        if n.startswith(".") or n.endswith(".part"):
            continue
        p = os.path.join(d, n)
        if not os.path.isfile(p):
            continue
        st = os.stat(p)
        out.append({"id": n, "fileName": n, "path": p, "fileSize": st.st_size,
                    "fileType": "image" if n.lower().endswith(exts) else "file",
                    "senderAlias": senders.get(n, "Received"), "timestamp": st.st_mtime * 1000})
except OSError:
    pass
out.sort(key=lambda e: e["timestamp"], reverse=True)
print(json.dumps(out[:60]))
`

Process {
    id: scanProc
    command: ["python3", "-c", root.scanScript]
    stdout: StdioCollector {
        onStreamFinished: {
            // only swap the model when something changed, so open menus / images don't reset every tick
            if (text === root.lastJson) return;
            try {
                root.entries = JSON.parse(text);
                root.lastJson = text;
                root.loadFailed = false;
            } catch (e) {
                root.entries = [];
                root.loadFailed = true;
            }
        }
    }
}

// TransfersTab already removes the file itself; the folder scan drops the entry on the next refresh
function deleteEntry(id) { refresh(); }

function copyContent(path, fileType) {
    if (fileType === "image") {
        Quickshell.execDetached(["bash", "-c", `wl-copy --type image/png < "${path}"`]);
    } else {
        Quickshell.execDetached(["bash", "-c", `cat "${path}" | wl-copy`]);
    }
}

function formatSize(bytes) {
    if (bytes < 1024) return bytes + " B";
    if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + " KB";
    return (bytes / (1024 * 1024)).toFixed(1) + " MB";
}

function openFile(path) { Quickshell.execDetached(["xdg-open", path]); }
function openContainingFolder(path) { Quickshell.execDetached(["xdg-open", path.substring(0, path.lastIndexOf("/"))]); }
}
