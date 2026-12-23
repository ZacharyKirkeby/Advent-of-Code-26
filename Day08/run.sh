#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

gcc -O2 -Wall -Wextra -fno-pie -no-pie \
    controller.c machine.s -o machine

INPUT="${1:-input/input.txt}"
PART="${2:-both}"

case "$PART" in
    both)
        printf 'Part 1: '
        ./machine "$INPUT" 1

        printf 'Part 2: '
        ./machine "$INPUT" 2
        ;;
    1|2)
        ./machine "$INPUT" "$PART"
        ;;
    *)
        echo "Usage: $0 [input] [1|2|both]" >&2
        exit 1
        ;;
esac