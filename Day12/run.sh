#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

INPUT="${1:-input/input.txt}"
DEPTH="${2:-8}"

[[ "$DEPTH" =~ ^(0|[1-9][0-9]*)$ ]] || { echo "Invalid expansion count" >&2; exit 1; }

command -v m4 >/dev/null || { echo "Install GNU m4 first." >&2; exit 1; }

python3 generate.py "$INPUT" > rooms.m4
m4 --gnu --fatal-warnings -L 0 -DEXPANSIONS="$DEPTH" rooms.m4 solver.m4
