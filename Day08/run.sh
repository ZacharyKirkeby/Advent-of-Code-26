#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
gcc -O2 -Wall -Wextra -fno-pie -no-pie controller.c machine.s -o machine
./machine "${1:-input/input.txt}"

