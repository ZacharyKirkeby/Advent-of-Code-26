import argparse, array, hashlib, json, re, shutil, subprocess, tempfile, time
from pathlib import Path

D = ((0, -1), (1, 0), (0, 1), (-1, 0))
S = {"|": (1,0,1,0), "-": (0,1,0,1), "F": (0,1,1,0),
     "7": (0,0,1,1), "L": (1,1,0,0), "J": (1,0,0,1)}
FUNCS = """
    .func bit(x) {x > 0.9 ? 1 : 0}
    .func two(a,b,c) {bit(a)+bit(b)+bit(c) >= 2 ? 1 : 0}
    .func missing(a,b,c,q) {two(a,b,c)*(1-bit(q))}
    .func shape(a,b,c,d) {bit(a)*bit(b)*bit(c)*bit(d)}
"""

def build(path):
    board = Path(path).read_text().split()
    if not board or any(len(r) != len(board[0]) or set(r) - set("#." + "".join(S)) for r in board):
        raise ValueError("Expected a rectangle")
    tiles = {(x, y): c for y, r in enumerate(board) for x, c in enumerate(r) if c != "#"}
    rails, cells, unknown = {}, [], []
    for (x, y), tile in tiles.items():
        pins = []
        for d, (dx, dy) in enumerate(D):
            n = (x+dx, y+dy)
            e = tuple(sorted(((x, y), n)))
            if e not in rails:
                other = tiles.get(n, "#")
                fixed = [S[tile][d]] if tile in S else []
                if other == "#":
                    fixed.append(0)
                elif other in S:
                    fixed.append(S[other][(d+2) % 4])
                if len(set(fixed)) > 1:
                    raise ValueError(f"Conflicting input clues at {e}")
                if fixed:
                    rails[e] = ("one", "zero") if fixed[0] else ("zero", "one")
                else:
                    i = len(unknown)
                    rails[e] = (f"e{i}a", f"e{i}b")
                    unknown.append(rails[e])
            pins.extend(rails[e])
        cells.append((1 + y + 1000*x, pins))
    return cells, unknown

def ngspice(text, folder, progress=False):
    (folder/"c.cir").write_text(text)
    start, out = time.time(), []
    cmd = (["stdbuf", "-oL"] if shutil.which("stdbuf") else []) + ["ngspice", "-b", "c.cir"]
    with subprocess.Popen(cmd, cwd=folder, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT) as p:
        for line in p.stdout:
            out.append(line)
            if progress and line.startswith("PROGRESS"):
                print(f"{line.strip()} ({time.time()-start:.0f} s)", flush=True)
    if p.returncode:
        raise RuntimeError("".join(out)[-3000:])
    return "".join(out)

def transient(cells, unknown, us, folder, start):
    lines = ["edges", "Vone one 0 1", "Vzero zero 0 0"]
    for on, off in unknown:
        for n in (on, off):
            lines += [f"C{n} {n} 0 1n IC={start.get(n, 0)!r}", f"R{n} {n} 0 1G"]
    i = 0
    for _, p in cells:
        for d in range(4):
            for side in (0, 1):
                q = p[2*d+side]
                if q in ("one", "zero"):
                    continue
                a, b, c = (p[2*k+1-side] for k in range(4) if k != d)
                lines.append(f"B{i} 0 {q} I={{1m*max(0,pwl(V({a})+V({b})+V({c}),"
                             f"0,0,1.5,0,1.75,1,4,1)-V({q}))}}")
                i += 1
    lines += [".options method=gear reltol=1e-3 abstol=1e-12 klu", ".control",
              "set filetype=binary", "stop when time > 1u", f"tran 1u {us}u 0 1u uic"]
    for k in range(1, us):
        lines += [f"echo PROGRESS {k} of {us} us", "delete all"]
        if k + 1 < us:
            lines.append(f"stop when time > {k+1}u")
        lines.append("resume")
    lines += ["write v.raw all", "quit", ".endc", ".end"]
    ngspice("\n".join(lines), folder, progress=True)
    print("solve done, loading voltages", flush=True)
    return last_point(folder/"v.raw")

def last_point(path):
    """Read only the final time point of a binary rawfile."""
    with open(path, "rb") as f:
        names = []
        for line in iter(f.readline, b"Binary:\n"):
            if not line:
                raise RuntimeError("ngspice wrote an incomplete result file")
            if line.startswith(b"\t"):
                names.append(line.split()[1].decode())
        f.seek(-8 * len(names), 2)
        last = array.array("d", f.read())
    return {n[2:-1]: v for n, v in zip(names, last) if n.startswith("v(")}

def readout(cells, unknown, volts, subckt, folder, chunk=500):
    total = dict.fromkeys(("score", "pending", "bad", "unknown"), 0.0)
    for start in range(0, len(cells), chunk):
        part = cells[start:start+chunk]
        used = sorted({n for _, p in part for n in p} - {"one", "zero"})
        lines = ["readout", FUNCS, subckt, "Vone one 0 1", "Vzero zero 0 0"]
        lines += [f"V{n} {n} 0 {volts[n]!r}" for n in used]
        lines += ["Vs total 0 0", "Vp pending 0 0", "Vb bad 0 0"]
        lines += [f"X{k} {' '.join(p)} total pending bad trace_cell pos={pos}"
                  for k, (pos, p) in enumerate(part)]
        lines += [".control", "set numdgt=17", "op", "let score=i(vs)*1e6",
                  "let pending=i(vp)*1e6", "let bad=i(vb)*1e6",
                  "print score pending bad", "quit", ".endc", ".end"]
        out = ngspice("\n".join(lines), folder)
        for key in ("score", "pending", "bad"):
            total[key] += float(re.search(rf"^{key} = (\S+)", out, re.M)[1])
    total["unknown"] = sum(volts[a] <= 0.9 and volts[b] <= 0.9 for a, b in unknown)
    return total

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("input", nargs="?", default="input/input.txt")
    ap.add_argument("--settle", type=int, default=32)
    args = ap.parse_args()
    text = Path(__file__).with_name("trace_cell.cir").read_text()
    body = text[text.index(".subckt trace_cell"):text.index(".ends trace_cell")]
    # keep only the readout sources (Bcost, Bpending, Bbad)
    keep = re.findall(r"^B(?:cost|pending|bad)\b.*(?:\n\+.*)*", body, re.M)
    subckt = "\n".join([body.splitlines()[0], *keep, ".ends trace_cell"])
    cells, unknown = build(args.input)
    print(f"{len(cells)} cells, {len(unknown)} unknown edges", flush=True)
    us = args.settle
    volts = {}  # edge voltages carried into the next retry
    with tempfile.TemporaryDirectory() as tmp:
        while True:
            t = time.time()
            key = hashlib.sha256(
                (Path(args.input).read_text() + f"|{us}").encode()).hexdigest()[:12]
            saved = Path(f"volts-{key}.json")
            if saved.exists():
                print(f"reusing {saved}", flush=True)
                volts = json.loads(saved.read_text())
            else:
                volts = transient(cells, unknown, us, Path(tmp), volts) if unknown else {}
                saved.write_text(json.dumps(volts))
            volts.update(one=1.0, zero=0.0)
            print(f"transient {us} us: {time.time()-t:.1f} s", flush=True)
            t = time.time()
            print("running readout", flush=True)
            r = readout(cells, unknown, volts, subckt, Path(tmp))
            print(f"readout: {time.time()-t:.1f} s", flush=True)
            if r["bad"] > 0.5:
                raise SystemExit("Contradictory trace constraints")
            if r["pending"] < 0.5:
                break
            print(f"{r['pending']:.0f} deductions pending; continuing", flush=True)
            us *= 2
            if us > 4096:
                raise SystemExit("Did not settle")
    if r["unknown"]:
        print(f"Warning: {r['unknown']:.0f} edges undetermined; score may be partial")
    print(f"Part 1: {r['score']:.0f}")

if __name__ == "__main__":
    main()