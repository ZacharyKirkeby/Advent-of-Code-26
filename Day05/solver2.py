#!/usr/bin/env python3

import logging
import re
import struct
import sys

from pathlib import Path
from collections import deque

# stfu angr
logging.getLogger("angr").setLevel(logging.CRITICAL)

import angr
from angr import claripy

NOP, APPEND, MULTIPLY, DIVIDE, REPLACE, OCTAL, BACKSPACE = range(7)
TABLE_ADDR = 0x70000000
RETURN_ADDR = 0x71000000


# translate the input into the microwave's instruction set
def parse_buttons(path):
    buttons = []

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


class Microwave:

    def __init__(self, buttons):
        self.buttons = buttons

        self.project = angr.Project(
            "./microwave2",
            auto_load_libs=False
        )

        self.target = self.project.loader.find_symbol(
            "microwave"
        ).rebased_addr

        self.base = self.project.factory.blank_state(
            add_options={
                angr.options.ZERO_FILL_UNCONSTRAINED_MEMORY,
                angr.options.ZERO_FILL_UNCONSTRAINED_REGISTERS,
            }
        )

        # initialize the button table once
        for i, button in enumerate(buttons):
            self.base.memory.store(
                TABLE_ADDR + i * 24,
                struct.pack("<QQQ", *button)
            )

    # ask angr what happens when we press an arbitrary button
    def successors(self, display):
        index = claripy.BVS("button", 64)

        state = self.project.factory.call_state(
            self.target,
            display,
            TABLE_ADDR,
            len(self.buttons),
            index,
            base_state=self.base,
            ret_addr=RETURN_ADDR
        )

        state.solver.add(
            claripy.ULT(index, len(self.buttons))
        )

        simgr = self.project.factory.simgr(
            state,
            save_unconstrained=True
        )

        values = set()

        while simgr.active:
            simgr.move(
                from_stash="active",
                to_stash="finished",
                filter_func=lambda s: s.addr == RETURN_ADDR
            )

            for finished in simgr.stashes.pop("finished", []):
                result = finished.regs.rax

                while finished.solver.satisfiable():
                    value = finished.solver.eval(result)

                    values.add(value)
                    finished.solver.add(result != value)

            if simgr.active:
                simgr.step()

            if simgr.errored:
                raise RuntimeError(simgr.errored[0].error)

            if simgr.unconstrained or simgr.deadended:
                raise RuntimeError("Unexpected execution path")

        return values


# operate the microwave until we run out of things to microwave
def solve(microwave):
    reached = {0}
    pending = deque([0])
    processed = 0

    while pending:
        value = pending.popleft()

        for result in microwave.successors(value):
            if result not in reached:
                reached.add(result)
                pending.append(result)

        processed += 1

        if processed % 100 == 0:
            print(
                f"Processed: {processed} | "
                f"Reachable: {len(reached)} | "
                f"Pending: {len(pending)}",
                flush=True
            )

    return reached


if __name__ == "__main__":
    path = Path(
        sys.argv[1] if len(sys.argv) > 1
        else "input/input.txt"
    )

    buttons = parse_buttons(path)
    microwave = Microwave(buttons)
    print(f"Buttons: {len(buttons)}", flush=True)
    values = solve(microwave)
    print(f"Distinct values: {len(values)}")
    print(f"Part 2: {sum(values)}")