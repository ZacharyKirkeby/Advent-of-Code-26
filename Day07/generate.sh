#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

awk '
function rule(id, k, x, y) {
    printf "%s_X = (!%s_K && (%s)) ? (%s) : %s_X;\n",
        id, id, k, x, id > "rules.ld"

    printf "%s_Y = (!%s_K && (%s)) ? (%s) : %s_Y;\n",
        id, id, k, y, id > "rules.ld"

    printf "%s_K = %s_K || (%s);\n\n",
        id, id, k > "rules.ld"
}

NF {
    id = $1
    nodes[id] = 1

    # absolute coordinates
    if ($3 == "at") {
        split($4, p, ",")

        rule(id, "1", p[1], p[2])
    }

    # midpoint
    else if ($3 == "between") {
        a = $4
        b = $6

        nodes[a] = nodes[b] = 1

        # id = (a + b) / 2
        rule(id,
            "old_" a "_K && old_" b "_K",
            "(old_" a "_X + old_" b "_X) / 2",
            "(old_" a "_Y + old_" b "_Y) / 2")

        # a = 2 * id - b
        rule(a,
            "old_" id "_K && old_" b "_K",
            "2 * old_" id "_X - old_" b "_X",
            "2 * old_" id "_Y - old_" b "_Y")

        # b = 2 * id - a
        rule(b,
            "old_" id "_K && old_" a "_K",
            "2 * old_" id "_X - old_" a "_X",
            "2 * old_" id "_Y - old_" a "_Y")
    }

    # relative coordinates
    else if ($4 == "from") {
        a = $5
        nodes[a] = 1
        split($3, p, ",")

        # id = a + offset
        rule(id,
            "old_" a "_K",
            "old_" a "_X + (" p[1] ")",
            "old_" a "_Y + (" p[2] ")")

        # a = id - offset
        rule(a,
            "old_" id "_K",
            "old_" id "_X - (" p[1] ")",
            "old_" id "_Y - (" p[2] ")")
    }

    else {
        print "Invalid instruction: " $0 > "/dev/stderr"
        exit 1
    }
}

END {
    for (id in nodes) {
        for (i = 1; i <= 3; i++) {
            s = substr("KXY", i, 1)

            print "old_" id "_" s " = 0;" > "initial.ld"
            print id "_" s " = old_" id "_" s ";" > "carry.ld"
        }
    }
}
' "${1:-input/input.txt}"