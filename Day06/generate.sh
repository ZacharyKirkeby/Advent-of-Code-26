#!/usr/bin/env bash

set -euo pipefail
cd "$(dirname "$0")"

awk -F '[-,]' '
{
    gsub(/[[:space:]]/, "", $0)

    if ($0 == "")
        next

    nodes[$1] = 1

    for (i = 2; i <= NF; i++) {
        nodes[$i] = 1
        edges[$1, $i] = 1
        edges[$i, $1] = 1
    }
}

END {
    print "#include <stdint.h>\n"

    for (id in nodes)
        printf "static void light_%s(void);\n", id

    print ""

    for (id in nodes) {
        printf "static void light_%s(void)\n{\n", id
        printf "    volatile uint64_t id = %s;\n", id

        for (neighbor in nodes)
            if ((id, neighbor) in edges)
                printf "    light_%s();\n", neighbor

        print "}\n"
    }

    print "int main(void)\n{"

    for (id in nodes) {
        printf "    light_%s();\n", id
        break
    }

    print "    return 0;\n}"
}
' "${1:-input/input.txt}" > airfield.c
