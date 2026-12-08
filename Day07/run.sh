#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"
printf '.text\n.byte 0\n' | as --64 -o empty.o

cp initial.ld previous.ld
round=0
part1=0
part2=0

# extract coordinates directly from the symbol table
coordinates() {
    local x y

    read -r x y < <(
        awk -v target="$1" '
            $1 == target "_X" { x = $3 }
            $1 == target "_Y" { y = $3 }
            END { print x, y }
        ' symbols.txt
    )

    printf '%d,%d\n' "0x$x" "0x$y"
}

# check if the linker has resolved a location
resolved() {
    awk -v target="$1" '
        $1 == target "_K" && $3 == "1" { found = 1 }
        END { exit !found }
    ' symbols.txt
}

# apparently the linker has more digging to do
while true; do
    round=$((round + 1))

    cat previous.ld carry.ld rules.ld > round.ld

    printf 'SECTIONS { .text : { *(.text) } }\n' >> round.ld

    # make the linker evaluate another round of instructions
    ld -T round.ld -o shovel.elf empty.o

    nm -P shovel.elf > symbols.txt

    known=$(awk '
        $1 ~ /^[A-Z]+_K$/ && $3 == "1" { n++ }
        END { print n + 0 }
    ' symbols.txt)
    printf 'Round %d: %d resolved locations\n' "$round" "$known"

    # find the shovel
    if (( !part1 )) && resolved SHOVEL; then
        printf 'Part 1: %s\n' "$(coordinates SHOVEL)"
        part1=1
    fi

    # find the barrel
    if (( !part2 )) && resolved X; then
        printf 'Part 2: %s\n' "$(coordinates X)"
        part2=1
    fi

    # nothing else to dig up
    if (( part1 && part2 )); then
        break
    fi

    # carry the symbol table into the next linking pass
    awk '
        $1 ~ /^[A-Z]+_[KXY]$/ {
            print "old_" $1 " = 0x" $3 ";"
        }
    ' symbols.txt > next.ld
    if cmp -s previous.ld next.ld; then
        echo "Unable to resolve all required locations" >&2
        exit 1
    fi
    mv next.ld previous.ld
done