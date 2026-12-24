#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

gcc -O2 -Wall -Wextra -fPIC -shared broadcast_primitives.c -o broadcast_primitives.so
gcc -O2 -Wall -Wextra -fPIC -shared -fsemantic-interposition broadcast_hooks.c -ldl -o broadcast_hooks.so
gcc -O2 -Wall -Wextra broadcast.c -L. -l:broadcast_primitives.so -Wl,-rpath,'$ORIGIN' -o broadcast

LD_PRELOAD="$PWD/broadcast_hooks.so" ./broadcast "${1:-input/input.txt}"
