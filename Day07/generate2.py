#!/usr/bin/env python3

from collections import defaultdict
from fractions import Fraction
from pathlib import Path

P = 1_000_000_007

INPUT = Path("input/input.txt")
SYMBOLS = Path("symbols.txt")
OUTPUT = Path("elimination.ld")

script = []
pivots = {}
dependencies = {}


# read whatever the previous linker passes figured out
known = {}

for line in SYMBOLS.read_text().splitlines():
    fields = line.split()

    if len(fields) >= 3:
        name, _, value = fields[:3]

        if name.endswith("_K") and value == "1":
            known[name[:-2]] = True


# import the known coordinates as linker constants
for line in SYMBOLS.read_text().splitlines():
    fields = line.split()

    if len(fields) >= 3:
        name, _, value = fields[:3]

        if name.endswith(("_X", "_Y")) and name[:-2] in known:
            script.append(f"{name} = 0x{value};")


# convert a rational coefficient into its modular representation
# why am i doing this
def modular(value):
    return (
        value.numerator *
        pow(value.denominator, -1, P)
    ) % P


# generate linker symbol
def emit(name, expression):
    script.append(f"{name} = ({expression}) % {P};")
    return name


# translate the input into linear equations
def equations():
    for line in INPUT.read_text().splitlines():
        if not line.strip():
            continue

        t = line.split()
        row = defaultdict(Fraction)

        name = t[0]
        x = y = "0"

        if t[2] == "at":
            row[name] += 1
            x, y = t[3].split(",")

        elif t[2] == "between":
            row[name] += 2
            row[t[3]] -= 1
            row[t[5]] -= 1

        elif t[3] == "from":
            row[name] += 1
            row[t[4]] -= 1
            x, y = t[2].split(",")

        else:
            raise ValueError(line)

        yield row, x, y


# gaussian elimination, but outsource the actual coordinates
# to the linker because apparently that's necessary now
for i, (row, x, y) in enumerate(equations()):

    rhs = [
        f"({x} + {P})",
        f"({y} + {P})"
    ]

    for name in list(row):
        if not row[name]:
            del row[name]
            continue

        if name in known:
            coefficient = modular(row.pop(name))

            for j, axis in enumerate("XY"):
                rhs[j] += (
                    f" + {P} - "
                    f"(({coefficient} * {name}_{axis}) % {P})"
                )

    if not row:
        continue

    rhs = [
        emit(f"R{i}_{axis}", expression)
        for axis, expression in zip("XY", rhs)
    ]

    step = 0

    while row:
        name = min(row)
        coefficient = row[name]

        if not coefficient:
            del row[name]
            continue

        # new pivot
        if name not in pivots:
            inverse = modular(1 / coefficient)

            row = {
                n: c / coefficient
                for n, c in row.items()
            }

            rhs = [
                emit(
                    f"P_{name}_{axis}",
                    f"{symbol} * {inverse}"
                )
                for axis, symbol in zip("XY", rhs)
            ]

            pivots[name] = (row, rhs)
            break

        # eliminate an existing pivot
        pivot, pivot_rhs = pivots[name]
        factor = modular(coefficient)

        for n, c in pivot.items():
            row[n] = row.get(n, Fraction(0)) - coefficient * c

            if not row[n]:
                del row[n]

        rhs = [
            emit(
                f"R{i}_{step}_{axis}",
                f"{symbol} + {P} - "
                f"(({factor} * {p_symbol}) % {P})"
            )
            for axis, symbol, p_symbol
            in zip("XY", rhs, pivot_rhs)
        ]

        step += 1


# identify variables that have no pivot
variables = set(pivots)

for row, _ in pivots.values():
    variables.update(row)

free = variables - pivots.keys()

# track symbolic dependence on free variables
for name in free:
    dependencies[name] = {name: Fraction(1)}

    for axis in "XY":
        script.append(f"S_{name}_{axis} = 0;")


# back substitution
for name in sorted(pivots, reverse=True):
    row, rhs = pivots[name]

    dep = defaultdict(Fraction)
    expressions = rhs.copy()

    for other, coefficient in row.items():
        if other == name:
            continue

        for variable, value in dependencies[other].items():
            dep[variable] -= coefficient * value

        factor = modular(coefficient)

        for i, axis in enumerate("XY"):
            expressions[i] += (
                f" + {P} - "
                f"(({factor} * S_{other}_{axis}) % {P})"
            )

    dependencies[name] = {
        n: c for n, c in dep.items() if c
    }

    for axis, expression in zip("XY", expressions):
        emit(f"S_{name}_{axis}", expression)


if "X" not in dependencies:
    raise RuntimeError("X was not present in the unresolved system")

if dependencies["X"]:
    raise RuntimeError(
        f"X depends on free variables: {dependencies['X']}"
    )


# the only symbols we actually care about
script.append("ANSWER_X = S_X_X;")
script.append("ANSWER_Y = S_X_Y;")

script.append(
    "SECTIONS { .text : { *(.text) } }"
)

OUTPUT.write_text("\n".join(script) + "\n")

print(f"Pivots: {len(pivots)}")
print(f"Free variables: {len(free)}")
print(f"Generated linker expressions: {len(script)}")
