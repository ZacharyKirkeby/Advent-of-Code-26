#!/usr/bin/env bash

set -euo pipefail

cd "$(dirname "$0")"

gcc -O2 -Wall -Wextra -fcf-protection=none -fno-pie -no-pie loader.c gadgets.s -o machine

./machine "${1:-input/input.txt}" "${2:-2026}"
