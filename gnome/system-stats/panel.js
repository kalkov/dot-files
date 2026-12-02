let indicator, label, timer, previous, temperaturePath;
function read(path) {
    const [ok, bytes] = GLib.file_get_contents(path);
    if (!ok) throw new Error(`Cannot read ${path}`);
    return decode(bytes);
}
function findTemperature() {
    const directory = Gio.File.new_for_path('/sys/class/thermal').enumerate_children(
        'standard::name', Gio.FileQueryInfoFlags.NONE, null);
    try {
        let entry;
        while ((entry = directory.next_file(null)) !== null) {
            const name = entry.get_name();
            if (!name.startsWith('thermal_zone')) continue;
            const path = `/sys/class/thermal/${name}`;
            if (/^(x86_pkg_temp|cpu-thermal|cpu_thermal)$/.test(read(`${path}/type`).trim()))
                return `${path}/temp`;
        }
    } finally {
        directory.close(null);
    }
    const monitors = Gio.File.new_for_path('/sys/class/hwmon').enumerate_children(
        'standard::name', Gio.FileQueryInfoFlags.NONE, null);
    try {
        let entry;
        while ((entry = monitors.next_file(null)) !== null) {
            const path = '/sys/class/hwmon/' + entry.get_name();
            if (read(path + '/name').trim() === 'k10temp' &&
                GLib.file_test(path + '/temp1_input', GLib.FileTest.EXISTS))
                return path + '/temp1_input';
        }
    } finally {
        monitors.close(null);
    }
    return null;
}
function update() {
    try {
        // Guest time is already included in user/nice; count only the first eight fields.
        const ticks = read('/proc/stat').split('\n')[0].trim().split(/\s+/).slice(1, 9).map(Number);
        const total = ticks.reduce((a, b) => a + b, 0);
        const idle = ticks[3] + ticks[4];
        let cpu = '…';
        if (previous && total > previous.total)
            cpu = `${Math.round(100 * (1 - (idle - previous.idle) / (total - previous.total)))}%`;
        previous = {total, idle};
        const memory = read('/proc/meminfo');
        const totalMemory = Number(memory.match(/^MemTotal:\s+(\d+)/m)[1]);
        const available = Number(memory.match(/^MemAvailable:\s+(\d+)/m)[1]);
        const used = Math.round(100 * (1 - available / totalMemory));
        let temperature = '—';
        if (temperaturePath) {
            try { temperature = `${Math.round(Number(read(temperaturePath)) / 1000)}°C`; }
            catch (_) { temperaturePath = findTemperature(); }
        }
        label.text = `🖥️ ${cpu}   🧠 ${used}%   🌡️ ${temperature}`;
    } catch (error) {
        label.text = 'System stats unavailable';
        logError(error, 'System Stats');
    }
    return GLib.SOURCE_CONTINUE;
}
function enable() {
    previous = null;
    temperaturePath = findTemperature();
    indicator = new PanelMenu.Button(0.0, 'System Stats', true);
    label = new St.Label({y_align: Clutter.ActorAlign.CENTER});
    indicator.add_child(label);
    Main.panel.addToStatusArea('system-stats', indicator, 0, 'right');
    update();
    timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 2, update);
}
function disable() {
    if (timer) GLib.source_remove(timer);
    timer = 0;
    if (indicator) indicator.destroy();
    indicator = label = previous = null;
}
