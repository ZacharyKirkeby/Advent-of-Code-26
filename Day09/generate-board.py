import argparse
from pathlib import Path

DIRECTIONS = ((0, -1), (1, 0), (0, 1), (-1, 0))  # N E S W
SHAPES = {
    "|": (1, 0, 1, 0),
    "-": (0, 1, 0, 1),
    "F": (0, 1, 1, 0),
    "7": (0, 0, 1, 1),
    "L": (1, 1, 0, 0),
    "J": (1, 0, 0, 1),
}

def generate(path, settle):
    board = Path(path).read_text().splitlines()
    if not board or not board[0] or any(
        len(row) != len(board[0]) or set(row) - set("#." + "".join(SHAPES))
        for row in board
    ):
        raise ValueError("Expected a rectangle")

    height, width = len(board), len(board[0])
    tiles = {(x, y): c for y, row in enumerate(board)
             for x, c in enumerate(row) if c != "#"}
    rails = {}
    edges = []
    cells = []

    for (x, y), tile in tiles.items():
        pins = []
        for d, (dx, dy) in enumerate(DIRECTIONS):
            neighbor = (x + dx, y + dy)
            edge = tuple(sorted(((x, y), neighbor)))
            if edge not in rails:
                other = tiles.get(neighbor, "#")
                fixed = []
                if tile in SHAPES:
                    fixed.append(SHAPES[tile][d])
                if other == "#":
                    fixed.append(0)
                elif other in SHAPES:
                    fixed.append(SHAPES[other][(d + 2) % 4])
                if fixed:
                    if len(set(fixed)) != 1:
                        raise ValueError(f"Conflicting input clues at {edge}")
                    rails[edge] = ("one", "zero") if fixed[0] else ("zero", "one")
                else:
                    i = len(edges)
                    rails[edge] = (f"edge{i}_on", f"edge{i}_off")
                    edges.append(f"Xe{i} {' '.join(rails[edge])} trace_edge")
            pins.extend(rails[edge])
        cells.append(
            f"Xc{x}_{y} {' '.join(pins)} total pending bad "
            f"trace_cell pos={1 + y + 1000*x}"
        )

    print("Day 9 - PCB with SPICE")
    print(Path(__file__).with_name("trace_cell.cir").read_text())
    print("Vone one 0 1\nVzero zero 0 0")
    print("Vsum total 0 0\nVpending pending 0 0\nVbad bad 0 0")
    print("\n".join(edges + cells))
    print(f"""
        .options method=gear reltol=1e-5 abstol=1e-12
        .save i(vsum) i(vpending) i(vbad)
        .control
        set numdgt=17
        tran 0.25u {settle}u 0 0.25u uic
        let last=length(time)-1
        let score=i(vsum)[last]*1e6
        let unresolved=i(vpending)[last]*1e6
        let conflicts=i(vbad)[last]*1e6
        let reached=time[last]
        print score unresolved conflicts reached
        quit
        .endc
    .end""")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("input", nargs="?", default="input/input.txt")
    parser.add_argument("--settle", type=int, default=32, help="simulation time in us")
    args = parser.parse_args()
    if args.settle <= 0:
        parser.error("--settle must be positive")
    generate(args.input, args.settle)
