#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"
INPUT="${1:-input/input.txt}"

{
    printf 'R"AOC('
    cat "$INPUT"
    printf ')AOC"\n'
} > input/input.inc

g++ -std=c++20 \
    -fconstexpr-ops-limit=1000000000 \
    -fconstexpr-loop-limit=10000000 \
    -fsyntax-only solver.cpp