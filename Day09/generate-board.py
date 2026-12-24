import argparse
import re
import subprocess
import tempfile
import time
from pathlib import Path

D = ((0, -1), (1, 0), (0, 1), (-1, 0))
S = {
    "|": (1, 0, 1, 0), "-": (0, 1, 0, 1), "F": (0, 1, 1, 0),
    "7": (0, 0, 1, 1), "L": (1, 1, 0, 0), "J": (1, 0, 0, 1),
}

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
            n = (x + dx, y + dy)
            e = tuple(sorted(((x, y), n)))
            if e not in rails:
                other = tiles.get(n, "#")
                fixed = [S[tile][d]] if tile in S else []
                if other == "#":
                    fixed.append(0)
                elif other in S:
                    fixed.append(S[other][(d + 2) % 4])
                if len(set(fixed)) > 1:
                    raise ValueError(f"Conflicting input clues at {e}")
                if fixed:
                    rails[e] = ("one", "zero") if fixed[0] else ("zero", "one")
                else:
                    i = len(unknown)
                    rails[e] = (f"e{i}a", f"e{i}b")
                    unknown.append(rails[e])
            pins.extend(rails[e])
        cells.append((1 + y + 1000 * x, pins))
    return cells, unknown


def run_ngspice(text, folder, log_path=None):
    (folder / "c.cir").write_text(text)
    if log_path is not None:
        with open(log_path, "w") as log:
            r = subprocess.run(["ngspice", "-b", "c.cir"], cwd=folder, stdout=log, stderr=subprocess.STDOUT)
        out = Path(log_path).read_text()
        if r.returncode:
            raise RuntimeError(out[-2000:])
        return out
    r = subprocess.run(["ngspice", "-b", "c.cir"], cwd=folder, capture_output=True, text=True)
    if r.returncode:
        raise RuntimeError(r.stdout[-2000:] + r.stderr[-2000:])
    return r.stdout


def transient(cells, unknown, us, folder, log_path):
    (folder / "src.txt").write_text(
        f"0.0 1s 0s 0s 0s\n"
        f"1e-8 1s 0s 1s 0s\n"
        f"{(us - 2) * 1e-6:.9g} 1s 0s 1s 1s\n"
    )

    lines = [
        "edges_xspice",
        '.model m_src d_source(input_file="src.txt")',
        ".model m_and d_and(rise_delay=1n fall_delay=1n)",
        ".model m_or  d_or(rise_delay=1n fall_delay=1n)",
        ".model m_dac dac_bridge(out_low=0.0 out_high=1.0 out_undef=0.5 t_rise=1e-8 t_fall=1e-8)",
        "Asrc [one zero en en_out] m_src",
    ]

    # Group all cell drivers by target unknown rail
    drivers = {n: [] for pair in unknown for n in pair}
    for _, p in cells:
        for d in range(4):
            for side in (0, 1):
                q = p[2 * d + side]
                if q in drivers:
                    a, b, c = (p[2 * k + 1 - side] for k in range(4) if k != d)
                    drivers[q].append((a, b, c))

    # Build 2-of-3 majority logic per rail using pure XSPICE gates
    g = 0
    for q, terms in drivers.items():
        prods = []
        for a, b, c in terms:
            for u, v in ((a, b), (b, c), (a, c)):
                pnode = f"p{g}"
                lines.append(f"A{g} [{u} {v}] {pnode} m_and")
                prods.append(pnode)
                g += 1
        lines.append(f"A{g} [{' '.join(prods)}] raw_{q} m_or"); g += 1
        lines.append(f"A{g} [en raw_{q}] {q} m_and"); g += 1
        lines.append(f"A{g} [en_out {q}] out_{q} m_and"); g += 1

    # Convert settled digital rails to analog voltages at t = (us - 2) us
    for k, (on, off) in enumerate(unknown):
        lines.append(f"Adac{k} [out_{on} out_{off}] [a_{on} a_{off}] m_dac")

    lines += [
        ".options rshunt=1e9 acct",
        ".control",
        "set filetype=ascii",
        f"tran 1u {us}u {us - 1}u 1u uic",
        "write v.raw all",
        "quit",
        ".endc",
        ".end",
    ]

    run_ngspice("\n".join(lines), folder, log_path=log_path)

    head, body = (folder / "v.raw").read_text().split("Values:")
    everything = re.findall(r"^\s+\d+\s+(\S+)\s", head.split("Variables:")[-1], re.M)
    values = [float(t) for t in body.split()]
    last = values[-len(everything):]
    return {
        name[4:-1]: v  # strip "v(a_" prefix and ")" suffix -> "e0a"
        for name, v in zip(everything, last)
        if name.startswith("v(a_")
    }


def readout(cells, unknown, volts, subckt, folder, chunk=5000):
    total = dict.fromkeys(("score", "pending", "bad", "unknown"), 0.0)
    for start in range(0, len(cells), chunk):
        part = cells[start:start + chunk]
        used = sorted({n for _, p in part for n in p} - {"one", "zero"})
        lines = ["readout", FUNCS, subckt, "Vone one 0 1", "Vzero zero 0 0"]
        lines += [f"V{n} {n} 0 {volts[n]!r}" for n in used]
        lines += ["Vs total 0 0", "Vp pending 0 0", "Vb bad 0 0"]
        lines += [
            f"X{k} {' '.join(p)} total pending bad trace_cell pos={pos}"
            for k, (pos, p) in enumerate(part)
        ]
        lines += [
            ".control", "set numdgt=17", "op",
            "let score=i(vs)*1e6", "let pending=i(vp)*1e6", "let bad=i(vb)*1e6",
            "print score pending bad", "quit", ".endc", ".end",
        ]
        out = run_ngspice("\n".join(lines), folder)
        for key in ("score", "pending", "bad"):
            total[key] += float(re.search(rf"^{key} = (\S+)", out, re.M)[1])
    total["unknown"] = sum(volts[a] <= 0.9 and volts[b] <= 0.9 for a, b in unknown)
    return total


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("input", nargs="?", default="input/input.txt")
    ap.add_argument("--settle", type=int, default=100)
    args = ap.parse_args()

    text = Path(__file__).with_name("trace_cell.cir").read_text()
    body = text[text.index(".subckt trace_cell"):text.index(".ends trace_cell")]
    keep = re.findall(r"^B(?:cost|pending|bad)\b.*(?:\n\+.*)*", body, re.M)
    subckt = "\n".join([body.splitlines()[0], *keep, ".ends trace_cell"])

    cells, unknown = build(args.input)
    print(f"{len(cells)} cells, {len(unknown)} unknown edges", flush=True)

    us = args.settle
    log_path = Path("transient.log").resolve()
    with tempfile.TemporaryDirectory() as tmp:
        while True:
            t = time.time()
            volts = transient(cells, unknown, us, Path(tmp), log_path) if unknown else {}
            volts.update(one=1.0, zero=0.0)
            print(f"transient {us} us: {time.time() - t:.1f} s", flush=True)

            t = time.time()
            r = readout(cells, unknown, volts, subckt, Path(tmp))
            print(f"readout: {time.time() - t:.1f} s", flush=True)

            if r["bad"] > 0.5:
                raise SystemExit("Contradictory trace constraints")
            if r["pending"] < 0.5:
                break
            us *= 2
            if us > 4096:
                raise SystemExit("Did not settle")

    if r["unknown"]:
        print(f"Warning: {r['unknown']:.0f} edges undetermined")
    print(f"Part 1: {r['score']:.0f}")


if __name__ == "__main__":
    main()
