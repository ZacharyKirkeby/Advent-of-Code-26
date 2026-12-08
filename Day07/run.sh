#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

as --64 locations.s -o locations.o
ld --gc-sections \
    -e loc_SHOVEL \
    -o reachable.elf \
    locations.o

nm -P reachable.elf > reachable.sym
awk '
NR == FNR {
    live[$1] = 1
    next
}

$1 in live {
    sub(/^[^ ]+ /, "")
    print
}
' reachable.sym coordinates.txt > coordinates.ld

printf '.text\n.byte 0\n' | as --64 -o empty.o
printf 'SECTIONS { .text : { *(.text) } }\n' >> coordinates.ld

# make the linker do arithmetic
ld -T coordinates.ld -o shovel.elf empty.o
read -r X Y < <(
    nm -P shovel.elf | awk '
        $1 == "SHOVEL_X" { x = $3 }
        $1 == "SHOVEL_Y" { y = $3 }
        END { print x, y }
    '
)

printf 'Part 1: %d,%d\n' "0x$X" "0x$Y"