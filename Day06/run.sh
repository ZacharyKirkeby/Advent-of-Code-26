#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

GHIDRA_HOME="${GHIDRA_HOME:-/opt/ghidra}"

gcc -O0 -fno-pie -no-pie \
    -fno-stack-protector \
    -fno-omit-frame-pointer \
    airfield.c -o airfield

strip --strip-all airfield

PROJECT=$(mktemp -d)
trap 'rm -rf "$PROJECT"' EXIT

"$GHIDRA_HOME/support/analyzeHeadless" \
    "$PROJECT" Airfield \
    -import "$PWD/airfield" \
    -scriptPath "$PWD" \
    -postScript SolveAirfield.java \
    -deleteProject