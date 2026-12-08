#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"
printf '.text\n.byte 0\n' | as --64 -o empty.o

cp initial.ld previous.ld
round=0

# link until we find the shovel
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

    # has the linker found the shovel yet?
    if grep -q '^SHOVEL_K A 1 ' symbols.txt; then
        read -r X Y < <(
            awk '
                $1 == "SHOVEL_X" { x = $3 }
                $1 == "SHOVEL_Y" { y = $3 }
                END { print x, y }
            ' symbols.txt
        )

        printf 'Part 1: %d,%d\n' "0x$X" "0x$Y"
        break
    fi

    # feed the resulting symbols into the next linking pass
    awk '
        $1 ~ /^[A-Z]+_[KXY]$/ {
            print "old_" $1 " = 0x" $3 ";"
        }
    ' symbols.txt > next.ld
    if cmp -s previous.ld next.ld; then
        echo "Unable to resolve SHOVEL" >&2
        exit 1
    fi
    mv next.ld previous.ld
done