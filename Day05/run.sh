#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"
INPUT="${1:-input/input.txt}"

for part in "" 2; do
    gcc -O0 -g \
        -fno-pie -no-pie \
        -fno-jump-tables \
        -fno-stack-protector \
        "microwave${part}.c" -o "microwave${part}"

    python3 "solver${part}.py" "$INPUT"
    echo
done