#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")" && pwd)
version=$(gnome-shell --version | awk '{print $NF}')
major=${version%%.*}
shell_version=$major
if [[ $major == 3 ]]; then
    shell_version=${version%.*}
fi
uuid=system-stats@local
dir=${XDG_DATA_HOME:-$HOME/.local/share}/gnome-shell/extensions/$uuid
mkdir -p "$dir"
tmp=$(mktemp -d "$dir/.install.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

if ((major >= 45)); then
    cat > "$tmp/extension.js" <<'JS'
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';
import Clutter from 'gi://Clutter';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
const decoder = new TextDecoder();
const decode = bytes => decoder.decode(bytes);
export default class SystemStats extends Extension {
    enable() { enable(); }
    disable() { disable(); }
}
JS
else
    cat > "$tmp/extension.js" <<'JS'
const {Gio, GLib, St, Clutter} = imports.gi;
const Main = imports.ui.main;
const PanelMenu = imports.ui.panelMenu;
const decode = imports.byteArray.toString;
function init() {}
JS
fi
cat "$root/gnome/system-stats/panel.js" >> "$tmp/extension.js"
printf '{"uuid":"%s","name":"System Stats","description":"CPU usage, memory usage and CPU temperature","shell-version":["%s"],"version":2}\n' "$uuid" "$shell_version" > "$tmp/metadata.json"
mv "$tmp/extension.js" "$tmp/metadata.json" "$dir/"
install -m644 "$root/gnome/system-stats/stylesheet.css" "$dir/stylesheet.css"
# A running Shell discovers newly installed extensions at the next login.
/usr/bin/python3 - "$uuid" <<'PY'
import sys
from gi.repository import Gio
settings = Gio.Settings.new('org.gnome.shell')
uuid = sys.argv[1]
for key in ('disabled-extensions', 'enabled-extensions'):
    entries = settings.get_strv(key)
    if key == 'disabled-extensions' and uuid in entries:
        settings.set_strv(key, [item for item in entries if item != uuid])
    if key == 'enabled-extensions' and uuid not in entries:
        settings.set_strv(key, entries + [uuid])
Gio.Settings.sync()
PY

room="$root/gnome/room-temperature"
install -Dm755 "$room/room_temperature_panel.py" "$HOME/.local/libexec/room_temperature_panel.py"
install -Dm644 "$room/room-frog.png" "$HOME/.local/share/icons/hicolor/64x64/status/room-frog.png"
for unit in room-temperature-prometheus.service room-temperature-panel.service; do
    install -Dm644 "$room/$unit" "$HOME/.config/systemd/user/$unit"
done
systemctl --user daemon-reload
if gnome-extensions info ubuntu-appindicators@ubuntu.com >/dev/null 2>&1; then
    gnome-extensions enable ubuntu-appindicators@ubuntu.com
fi
systemctl --user enable room-temperature-panel.service
systemctl --user restart room-temperature-panel.service
