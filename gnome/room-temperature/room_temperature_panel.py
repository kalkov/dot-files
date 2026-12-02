#!/usr/bin/python3
"""GNOME panel indicator for Home Assistant room and outdoor temperatures."""
import argparse
import json
import math
from pathlib import Path
import threading
import urllib.parse
import urllib.request

DESK_LABEL = 'Apartment desk'
DESK_ENTITY = 'sensor.ha_warehouse_apartment_workstation_sensor_temperature'

ROOMS = [
    (DESK_LABEL, DESK_LABEL, DESK_ENTITY),
    ('Outside', 'Apartment Isperihovo outside', 'sensor.apartment_isperihovo_outside_temperature'),
    ('B3', 'Basement 3', 'sensor.ha_basement_basement_3_temperature'),
    ('B4', 'Basement 4 (dubia area)', 'sensor.ha_basement_basement_4_dubia_sensor_temperature'),
    ('Q', 'Quarantine room', 'sensor.ha_basement_quarantine_room_temperature'),
]


def read_temperatures(url):
    # Exclude a failed HA scrape rather than displaying its previous sample.
    query = ('hass_sensor_temperature_celsius{entity=~"' +
             '|'.join(entity.replace('.', '[.]') for _, _, entity in ROOMS) +
             '"} and on (job, instance) (up == 1)')
    with urllib.request.urlopen(url + '/api/v1/query?' +
                                urllib.parse.urlencode({'query': query}), timeout=5) as response:
        data = json.load(response)
    if data.get('status') != 'success':
        raise ValueError('Prometheus query failed')
    temperatures = {}
    for sample in data['data']['result']:
        value = float(sample['value'][1])
        if math.isfinite(value):
            temperatures[sample['metric']['entity']] = value
    return temperatures


def panel_label(temperatures):
    return '|'.join(f'{temperatures[entity]:.0f}' for _, _, entity in ROOMS
                    if entity in temperatures)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--url', default='http://127.0.0.1:19092')
    parser.add_argument('--once', action='store_true')
    args = parser.parse_args()
    if args.once:
        print(panel_label(read_temperatures(args.url)))
        return

    import gi
    gi.require_version('Gtk', '3.0')
    try:
        gi.require_version('AyatanaAppIndicator3', '0.1')
        from gi.repository import AyatanaAppIndicator3 as AppIndicator
    except ValueError:
        gi.require_version('AppIndicator3', '0.1')
        from gi.repository import AppIndicator3 as AppIndicator
    from gi.repository import GLib, Gtk

    indicator = AppIndicator.Indicator.new(
        'room-temperatures',
        str(Path.home() / '.local/share/icons/hicolor/64x64/status/room-frog.png'),
        AppIndicator.IndicatorCategory.HARDWARE)
    indicator.set_title('Room temperatures')
    indicator.set_status(AppIndicator.IndicatorStatus.ACTIVE)
    menu = Gtk.Menu()
    rows = []
    for _, name, _ in ROOMS:
        row = Gtk.MenuItem(label=f'{name}: unavailable')
        row.set_sensitive(False)
        menu.append(row)
        rows.append(row)
    note = Gtk.MenuItem(label='°C · refreshes every 30 seconds')
    note.set_sensitive(False)
    menu.append(note)
    menu.show_all()
    indicator.set_menu(menu)
    pending = False

    def display(temperatures):
        nonlocal pending
        pending = False
        indicator.set_label(panel_label(temperatures), '')
        for row, (_, name, entity) in zip(rows, ROOMS):
            value = f'{temperatures[entity]:.1f} °C' if entity in temperatures else 'unavailable'
            row.set_label(f'{name}: {value}')
        return GLib.SOURCE_REMOVE

    def fetch():
        try:
            temperatures = read_temperatures(args.url)
        except (OSError, ValueError, KeyError, TypeError):
            temperatures = {}
        GLib.idle_add(display, temperatures)

    def refresh():
        nonlocal pending
        if not pending:
            pending = True
            threading.Thread(target=fetch, daemon=True).start()
        return GLib.SOURCE_CONTINUE

    refresh()
    GLib.timeout_add_seconds(30, refresh)
    Gtk.main()


if __name__ == '__main__':
    main()
