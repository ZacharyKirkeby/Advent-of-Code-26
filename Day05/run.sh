#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"
INPUT="${1:-input/input.txt}"

gcc -O0 -g \
    -fno-pie -no-pie \
    -fno-jump-tables \
    -fno-stack-protector \
    microwave.c -o microwave

python3 solver.py "$INPUT"