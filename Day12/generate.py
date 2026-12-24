import re
import sys
from pathlib import Path

text = Path(sys.argv[1] if len(sys.argv) > 1 else "input/input.txt").read_text()
parts = re.split(r'(?m)^Room "([^"\n])":\s*', text)

if parts[0].strip() or len(parts) < 3:
    raise SystemExit("Invalid room schematic")
rooms = {}

for name, body in zip(parts[1::2], parts[2::2]):
    if name in rooms:
        raise SystemExit("Duplicate room")
    grids = re.split(r"\n\s*\n", body.strip())
    if len(grids) != 2:
        raise SystemExit(f"Invalid room {name}")
    rooms[name] = tuple(g.splitlines() for g in grids)

if "T" not in rooms:
    raise SystemExit("Missing room T")
ids = {name: i for i, name in enumerate(rooms)}

r, m = map(len, rooms["T"])
if min(r, m) < 2:
    raise SystemExit("Room dimensions must be at least two")

for rec, mund in rooms.values():
    if len(rec) != r or any(len(row) != r or set(row) - ids.keys() for row in rec):
        raise SystemExit("Invalid recursive grid")
    if len(mund) != m or any(len(row) != m or set(row) - set(".#") for row in mund):
        raise SystemExit("Invalid mundane grid")

    
def emit(key, value):
    print(f"define([{key}],[{value}])dnl")

print("changequote([,])dnl")
emit("ROOMS", len(rooms))
emit("RSIZE", r)
emit("MSIZE", m)
emit("ROOT", ids["T"])

for name, (rec, mund) in rooms.items():
    i = ids[name]
    for y, row in enumerate(rec):
        for x, child in enumerate(row):
            emit(f"child_{i}_{x}_{y}", ids[child])
    for y, row in enumerate(mund):
        emit(f"mundane_{i}_{y}", row)
