#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"
INPUT="${1:-input/input.txt}"

sudo unshare --net bash -c '
    set -euo pipefail
    ip link set lo up
    nft -f robot.nft
    python3 transmitter.py "$1"

    echo "Robot Distance:"
    nft list counter ip robot distance

    echo
    echo "Instructions processed:"
    nft list counter ip robot instructions

    echo
    echo "Errors:"
    nft list counter ip robot errors
' _ "$INPUT"
