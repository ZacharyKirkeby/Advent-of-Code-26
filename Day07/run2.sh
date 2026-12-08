#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

python3 generate2.py
printf '.text\n.byte 0\n' | as --64 -o empty.o
ld -T elimination.ld -o barrel.elf empty.o
read -r X Y < <(
    nm -P barrel.elf | awk '
        $1 == "ANSWER_X" { x = $3 }
        $1 == "ANSWER_Y" { y = $3 }
        END { print x, y }
    '
)

printf 'Part 2: %d,%d\n' "0x$X" "0x$Y"
