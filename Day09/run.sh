#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")"

INPUT="${1:-input/input.txt}"
SETTLE="${SETTLE_US:-32}"
MAX_SETTLE="${MAX_SETTLE_US:-1048576}"
command -v ngspice >/dev/null || { echo "Install ngspice first." >&2; exit 1; }

while (( SETTLE <= MAX_SETTLE )); do
    python3 generate-board.py "$INPUT" --settle "$SETTLE" > board.cir
    if ! ngspice -b board.cir > board.log 2>&1; then
        cat board.log >&2
        exit 1
    fi

    if ! read -r SCORE PENDING BAD REACHED < <(
        awk '
            $1 == "score"      && $2 == "=" { s=$3; ns++ }
            $1 == "unresolved" && $2 == "=" { p=$3; np++ }
            $1 == "conflicts"  && $2 == "=" { b=$3; nb++ }
            $1 == "reached"    && $2 == "=" { t=$3; nt++ }
            END {
                if (ns!=1 || np!=1 || nb!=1 || nt!=1) exit 1
                print s,p,b,t
            }
        ' board.log
    ); then
        cat board.log >&2
        exit 1
    fi

    if ! awk -v t="$REACHED" -v us="$SETTLE" 'BEGIN { exit !(t >= us*1e-6*0.999999) }'; then
        echo "Simulation did not finish" >&2
        exit 1
    fi

    if awk -v bad="$BAD" 'BEGIN { exit !(bad > 0.5) }'; then
        echo "Contradictory trace constraints" >&2
        exit 1
    fi

    if awk -v pending="$PENDING" 'BEGIN { exit !(pending < 0.5) }'; then
        printf 'Part 1: %.0f\n' "$SCORE"
        exit 0
    fi

    printf 'Still propagating at %s us \n' "$SETTLE" "$PENDING" >&2
    SETTLE=$(( SETTLE * 2 ))
done

echo "Circuit did not settle" >&2
exit 1
