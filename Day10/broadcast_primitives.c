#include "broadcast.h"
#include <stdio.h>
#include <stdlib.h>

void state_write(Search *s, size_t id, uint32_t cost, size_t parent, char action) {
    s->states[id] = (State){cost,parent,action};
}

uint64_t solve_broadcast(const Board *b) {
    (void)b;
    fputs("Missing broadcast hooks (use run2.sh)\n",stderr);
    exit(1);
}
