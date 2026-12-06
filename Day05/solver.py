#!/usr/bin/env python3

import logging
import re
import struct
import sys
from pathlib import Path

# so that angr shuts the fuck up
logging.getLogger("angr.state_plugins.unicorn_engine").setLevel(logging.CRITICAL)

import angr
from angr import claripy

logging.getLogger("angr").setLevel(logging.ERROR)
NOP, APPEND, MULTIPLY, DIVIDE, REPLACE, OCTAL, BACKSPACE = range(7)
TABLE_ADDR = 0x70000000
RETURN_ADDR = 0x71000000
PRESSES = 3

# translate the input into the microwave's instruction set
def parse_buttons(path):
    buttons = [(NOP, 0, 0)]

    for token in re.findall(r"\[([^\]]+)\]", path.read_text()):
        if token == "oct":
            buttons.append((OCTAL, 0, 0))

        elif token == "bksp":
            buttons.append((BACKSPACE, 0, 0))

        elif token.startswith("*"):
            buttons.append((MULTIPLY, int(token[1:]), 0))

        elif token.startswith("/"):
            a = int(token[1:])
            if a == 0:
                raise ValueError("Division by zero")
            buttons.append((DIVIDE, a, 0))

        elif "->" in token:
            a, b = map(int, token.split("->"))
            if not (0 <= a <= 9 and 0 <= b <= 9):
                raise ValueError("Replacement must use digits")
            buttons.append((REPLACE, a, b))

        elif token.isdigit():
            buttons.append((APPEND, int(token), 0))

        else:
            raise ValueError(f"Invalid button: {token}")

    return buttons


def solve(buttons):
    project = angr.Project(
        "./microwave",
        auto_load_libs=False
    )

    target = project.loader.find_symbol("microwave").rebased_addr

    # three buttons that i have absolutely no intention of choosing
    presses = [
        claripy.BVS(f"button_{i}", 64)
        for i in range(PRESSES)
    ]

    state = project.factory.call_state(
        target,
        TABLE_ADDR,
        len(buttons),
        *presses,
        ret_addr=RETURN_ADDR,
        add_options={
            angr.options.ZERO_FILL_UNCONSTRAINED_MEMORY,
            angr.options.ZERO_FILL_UNCONSTRAINED_REGISTERS,
        }
    )

    # initialize the microwave's button table
    for i, button in enumerate(buttons):
        state.memory.store(
            TABLE_ADDR + i * 24,
            struct.pack("<QQQ", *button)
        )

    # every symbolic button must correspond to a real button or NOP
    for button in presses:
        state.solver.add(
            claripy.ULT(button, len(buttons))
        )

    simgr = project.factory.simgr(
        state,
        save_unconstrained=True
    )

    values = set()
    paths = 0
    steps = 0

    # angr explores the microwave so we dont have to
    while simgr.active:
        simgr.move(
            from_stash="active",
            to_stash="finished",
            filter_func=lambda s: s.addr == RETURN_ADDR
        )

        for finished in simgr.stashes.pop("finished", []):
            result = finished.regs.rax

            # enumerate every possible output associated with this path
            while finished.solver.satisfiable():
                value = finished.solver.eval(result)
                values.add(value)

                finished.solver.add(result != value)

            paths += 1

        if simgr.active:
            simgr.step()
            steps += 1
            if steps % 25 == 0:
                print(
                    f"Steps: {steps} | "
                    f"Active states: {len(simgr.active)} | "
                    f"Completed paths: {paths} | "
                    f"Distinct values: {len(values)}",
                    flush=True
                )

        if simgr.errored:
            raise RuntimeError(simgr.errored[0].error)

        if simgr.unconstrained or simgr.deadended:
            raise RuntimeError("Unexpected terminated execution path")

    return values, paths


if __name__ == "__main__":
    path = Path(sys.argv[1] if len(sys.argv) > 1 else "input/input.txt")

    buttons = parse_buttons(path)
    values, paths = solve(buttons)

    # stats bc theyre funny
    print(f"Buttons: {len(buttons) - 1}")
    print(f"Symbolic paths: {paths}")
    print(f"Distinct values: {len(values)}")
    print(f"Part 1: {sum(values)}")