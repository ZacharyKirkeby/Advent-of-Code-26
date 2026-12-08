#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

awk '
function section(id) {
    printf ".section .loc.%s,\"a\"\n", id > "locations.s"
    printf ".global loc_%s\nloc_%s:\n", id, id > "locations.s"
}

function ref(id) {
    print "    .quad loc_" id > "locations.s"
}

function emit(id, expr) {
    print "loc_" id, expr > "coordinates.txt"
}

NF {
    id = $1
    section(id)

    # absolute coordinates
    if ($3 == "at") {
        split($4, p, ",")

        print "    .byte 0" > "locations.s"

        emit(id, id "_X = " p[1] ";")
        emit(id, id "_Y = " p[2] ";")
    }

    # midpoint between two locations
    else if ($3 == "between") {
        ref($4)
        ref($6)

        emit(id, id "_X = (" $4 "_X + " $6 "_X) / 2;")
        emit(id, id "_Y = (" $4 "_Y + " $6 "_Y) / 2;")
    }

    # coordinates relative to another location
    else if ($4 == "from") {
        split($3, p, ",")
        ref($5)

        emit(id, id "_X = " $5 "_X " p[1] ";")
        emit(id, id "_Y = " $5 "_Y " p[2] ";")
    }

    else {
        print "Invalid instruction: " $0 > "/dev/stderr"
        exit 1
    }
}
' "${1:-input/input.txt}"