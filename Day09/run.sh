#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")"

INPUT="${1:-input/input.txt}"
SETTLE="${SETTLE_US:-4096}"
command -v ngspice >/dev/null || { echo "Install ngspice first." >&2; exit 1; }

python3 generate-board.py "$INPUT" --settle "$SETTLE" > board.cir
if ! ngspice -b board.cir > board.log 2>&1; then
    cat board.log >&2
    exit 1
fi

if ! read -r SCORE PENDING BAD UNKNOWN REACHED < <(
    awk '
        $2 == "=" { v[$1]=$3; n[$1]++ }
        END {
            split("score unresolved conflicts unknown reached", k, " ")
            for (i=1; i<=5; i++) {
                if (n[k[i]] != 1) exit 1
                printf "%s ", v[k[i]]
            }
            print ""
        }
    ' board.log
); then
    cat board.log >&2
    exit 1
fi

if awk -v b="$BAD" 'BEGIN { exit !(b > 0.5) }'; then
    echo "Contradictory trace constraints" >&2
    exit 1
fi
if ! awk -v p="$PENDING" 'BEGIN { exit !(p < 0.5) }'; then
    echo "Did not settle by $REACHED s; raise SETTLE_US" >&2
    exit 1
fi
if awk -v u="$UNKNOWN" 'BEGIN { exit !(u > 0.5) }'; then
    printf 'Warning: %.0f edges undetermined; score may be partial\n' "$UNKNOWN" >&2
fi
printf 'Part 1: %.0f\n' "$SCORE"