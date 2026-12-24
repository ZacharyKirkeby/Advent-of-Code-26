import contextlib, glob, io, json, random, re, runpy, sys, tempfile
from pathlib import Path

g = runpy.run_path("generate-board.py")
cells, unknown = g["build"](sys.argv[1] if len(sys.argv) > 1 else "input/input.txt")
N = len(cells)
WEIGHT = {(0, 2): 2, (1, 3): 3, (1, 2): 5, (2, 3): 7, (0, 1): 11, (0, 3): 13}

text = Path("trace_cell.cir").read_text()
body = text[text.index(".subckt trace_cell"):text.index(".ends trace_cell")]
keep = re.findall(r"^B(?:cost|pending|bad)\b.*(?:\n\+.*)*", body, re.M)
subckt = "\n".join([body.splitlines()[0], *keep, ".ends trace_cell"])

index = {pos: c for c, (pos, _) in enumerate(cells)}
links = {}  # (cell, cell) -> the edge's "on" node
for c, (pos, pins) in enumerate(cells):
    for d, step in ((1, 1000), (2, 1)):  # east, south
        if pins[2*d] != "zero":
            links[c, index[pos + step]] = pins[2*d]

random.seed(1)
ids = [[random.uniform(0, 1000) for _ in range(N)] for _ in range(2)]

def components(volts, folder):
    lines = ["loops"]
    for t in (0, 1):
        lines += [f"R{t}_{c} n{t}_{c} 0 1e9\nI{t}_{c} 0 n{t}_{c} {ids[t][c]/1e9!r}" for c in range(N)]
        lines += [f"Rl{t}_{k} n{t}_{a} n{t}_{b} 0.01"
                  for k, ((a, b), n) in enumerate(links.items()) if volts[n] > 0.9]
    lines += [".control", "set filetype=binary", "op", "write v.raw all", "quit", ".endc", ".end"]
    g["ngspice"]("\n".join(lines), folder)
    v = g["last_point"](folder/"v.raw")
    label, groups = [0]*N, [list(range(N))]
    for t in (0, 1):  # split cells wherever their voltages differ
        split = []
        for group in groups:
            group.sort(key=lambda c: v[f"n{t}_{c}"])
            split.append([group[0]])
            for a, b in zip(group, group[1:]):
                if v[f"n{t}_{b}"] - v[f"n{t}_{a}"] > 1e-3:
                    split.append([])
                split[-1].append(b)
        groups = split
    for i, group in enumerate(groups):
        for c in group:
            label[c] = i
    return label, groups

def propagate(volts, folder):
    while True:
        with contextlib.redirect_stdout(io.StringIO()):
            r = g["readout"](cells, unknown, volts, subckt, folder)
        if r["bad"] > 0.5:
            return None
        if r["pending"] < 0.5:
            return volts
        with contextlib.redirect_stdout(io.StringIO()):
            volts = g["transient"](cells, unknown, 4, folder, volts)
        volts.update(one=1.0, zero=0.0)

def deduce(volts, folder):
    while True:
        volts = propagate(volts, folder)
        if volts is None:
            return None
        label, groups = components(volts, folder)
        degree = [sum(p[2*d] != "zero" and volts[p[2*d]] > 0.9 for d in range(4)) for _, p in cells]
        if any(len(x) < N and all(degree[c] == 2 for c in x) for x in groups):
            return None  # a closed loop that misses some traces
        off = dict(unknown)  # on node -> off node
        new = [off[n] for (a, b), n in links.items()
               if n in off and volts[n] <= 0.9 and volts[off[n]] <= 0.9
               and label[a] == label[b] and len(groups[label[a]]) < N]
        left = sum(volts[a] <= 0.9 and volts[b] <= 0.9 for a, b in unknown)
        print(f"  {left} undetermined, {len(new)} closes loop early", flush=True)
        if not new:
            return volts
        for n in new:
            volts[n] = 1.0

def search(volts, folder):
    stack = [volts]
    tries = 0
    while stack:
        volts = deduce(stack.pop(), folder)
        if volts is None:
            print("contradiction: backing up", flush=True)
            continue
        open_edges = [(a, b) for a, b in unknown if volts[a] <= 0.9 and volts[b] <= 0.9]
        if not open_edges:
            if len(components(volts, folder)[1]) == 1:
                return volts
            continue
        a, b = open_edges[0]
        tries += 1
        print(f"guess {tries} (stack depth {len(stack)})", flush=True)
        stack += [{**volts, b: 1.0}, {**volts, a: 1.0}]  # "on" is tried first
    sys.exit("No single-loop solution")

# start from Part 1's saved voltages if there are any
start = {n: 0.0 for pair in unknown for n in pair}
saved = [json.loads(Path(f).read_text()) for f in glob.glob("volts-*.json")]
saved = [s for s in saved if set(s) >= set(start)]
if saved:
    start = max(saved, key=lambda s: sum(x > 0.9 for x in s.values()))
start.update(one=1.0, zero=0.0)

with tempfile.TemporaryDirectory() as tmp:
    volts = search(start, Path(tmp))

score = 0
for pos, p in cells:
    score += WEIGHT[tuple(d for d in range(4) if p[2*d] != "zero" and volts[p[2*d]] > 0.9)] * pos
print("Part 2:", score)
