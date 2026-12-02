#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

INPUT="${1:-input/input.txt}"

for part in 1 2; do
    rules="robot.nft"

    if [[ "$part" == 2 ]]; then
        rules="robot_part2.nft"
    fi

    sudo unshare --net bash -c '
        set -euo pipefail
        ip link set lo up
        nft -f "$2"
        python3 transmitter.py "$1" "$3"
        echo "Part $3:"
        nft list counter ip robot distance
        echo
        echo "Instructions processed:"
        nft list counter ip robot instructions
        echo
        echo "Errors:"
        nft list counter ip robot errors
        echo
    ' _ "$INPUT" "$rules" "$part"
done