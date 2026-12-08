#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

awk '
NR == FNR {
    if ($1 ~ /^[A-Z]+_K$/) {
        id = $1
        sub(/_K$/, "", id)
        known[id] = ($3 == "1")
    }

    next
}

NF {
    n++
    lines[n] = $0

    nodes[n, 1] = $1

    if ($3 == "between") {
        nodes[n, 2] = $4
        nodes[n, 3] = $6
    }

    else if ($4 == "from") {
        nodes[n, 2] = $5
    }
}

END {
    relevant["X"] = 1

    do {
        changed = 0

        for (i = 1; i <= n; i++) {
            connected = 0

            for (j = 1; j <= 3; j++) {
                id = nodes[i, j]

                if (id in relevant)
                    connected = 1
            }

            if (!connected)
                continue

            selected[i] = 1

            for (j = 1; j <= 3; j++) {
                id = nodes[i, j]

                if (id != "" && !known[id] && !(id in relevant)) {
                    relevant[id] = 1
                    changed = 1
                }
            }
        }
    } while (changed)

    print "Relevant unresolved locations:"

    for (id in relevant)
        print "    " id

    print "\nRelevant equations:"

    for (i = 1; i <= n; i++)
        if (selected[i])
            print lines[i]
}
' symbols.txt input/input.txt
