import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

export default class HomeWeather extends Extension {
    enable() {
        this.card = new St.BoxLayout({vertical: true, style_class: 'home-weather-card'});
        this.forecast = new St.Label({style_class: 'home-weather-title'});
        this.rooms = new St.Label({text: 'Reading temperatures…'});
        this.card.add_child(this.forecast);
        this.card.add_child(this.rooms);
        Main.layoutManager._backgroundGroup.add_child(this.card);
        const position = () => {
            const index = Main.layoutManager.primaryIndex;
            if (index < 0) return;
            const area = Main.layoutManager.getWorkAreaForMonitor(index);
            this.card.set_position(area.x + area.width - this.card.width - 24, area.y + 24);
        };
        this.card.connect('notify::width', position);
        this.monitorId = global.display.connect('workareas-changed', position);
        position();

        this.weather = Main.panel.statusArea.dateMenu._weatherItem._weatherClient;
        const updateWeather = () => {
            const info = this.weather.info;
            this.forecast.text = this.weather.hasLocation && info?.is_valid()
                ? [info.location.get_name(), info.get_temp_summary(), info.get_sky()].join(' · ')
                : 'Weather unavailable';
        };
        this.weatherId = this.weather.connect('changed', updateWeather);
        updateWeather();
        this.cancel = new Gio.Cancellable();
        this.refreshRooms();
        this.timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 30, () => {
            this.refreshRooms();
            return GLib.SOURCE_CONTINUE;
        });
    }

    async refreshRooms() {
        const cancel = this.cancel;
        try {
            const process = Gio.Subprocess.new(['/usr/bin/python3', '-B', this.path + '/readings.py'],
                Gio.SubprocessFlags.STDOUT_PIPE);
            const [, output] = await process.communicate_utf8_async(null, cancel);
            if (!cancel.is_cancelled())
                this.rooms.text = output.trim() || 'Home sensors unavailable';
        } catch (error) {
            if (!cancel.is_cancelled()) this.rooms.text = 'Home sensors unavailable';
        }
    }

    disable() {
        this.cancel.cancel();
        GLib.Source.remove(this.timer);
        this.weather.disconnect(this.weatherId);
        global.display.disconnect(this.monitorId);
        this.card.destroy();
    }
}
