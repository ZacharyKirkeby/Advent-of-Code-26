#include "maze.h"
#include <stdio.h>
#include <stdlib.h>

void distance_write(Graph *g, int v, int64_t d, int edge) {
    g->dist[v] = d;
    g->parent[v] = edge;
}

int64_t solve_region(Graph *g) {
    (void)g;
    fputs("Missing HOP library (use run.sh)\n", stderr);
    exit(1);
}
