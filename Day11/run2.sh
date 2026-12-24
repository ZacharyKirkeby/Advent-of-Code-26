#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

gcc -O2 -Wall -Wextra -fcf-protection=none -fno-pie -no-pie inverse_rop_loader.c inverse_rop.s -o inverse_rop

./inverse_rop "${1:-input/input.txt}" "${2:-2026}" "${@:3}"
