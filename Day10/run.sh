#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

gcc -O2 -Wall -Wextra -fPIC -shared primitives.c -o primitives.so
gcc -O2 -Wall -Wextra -fPIC -shared -fsemantic-interposition hooks.c -ldl -o hooks.so
gcc -O2 -Wall -Wextra maze.c -L. -l:primitives.so -Wl,-rpath,'$ORIGIN' -o maze

LD_PRELOAD="$PWD/hooks.so" ./maze "${1:-input/input.txt}"
