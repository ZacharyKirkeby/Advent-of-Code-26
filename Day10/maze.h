#pragma once
#include <stdint.h>
#include <stddef.h>

#define INF (INT64_MAX/4)

typedef struct { int to, next, cap, cost; } Edge;
typedef struct {
    int n, source, sink, robots, used;
    int *head, *parent;
    Edge *edges;
    int64_t *dist;
} Graph;

void distance_write(Graph *g, int v, int64_t d, int edge);
int64_t solve_region(Graph *g);
