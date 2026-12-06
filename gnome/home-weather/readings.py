import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'room-temperature'))
from room_temperature_panel import ROOMS, read_temperatures

try:
    readings = read_temperatures('http://127.0.0.1:19092')
except (OSError, ValueError, KeyError, TypeError):
    readings = {}
for _, name, entity in ROOMS:
    value = f'{readings[entity]:.1f} °C' if entity in readings else '—'
    print(f'{name}   {value}')
