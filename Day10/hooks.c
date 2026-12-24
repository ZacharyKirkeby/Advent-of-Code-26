#define _GNU_SOURCE
#include "maze.h"
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>

static void (*original_write)(Graph *, int, int64_t, int);
static int *queue;
static unsigned char *queued;
static int head, tail, count;
static int active;

static void fail(const char *s) { fprintf(stderr, "%s\n", s); exit(1); }

void distance_write(Graph *g, int v, int64_t d, int edge) {
    if (d >= g->dist[v]) return;
    if (!original_write) {
        original_write = dlsym(RTLD_NEXT, "distance_write");
        if (!original_write) fail("Cannot resolve original distance_write");
    }
    original_write(g, v, d, edge);
    if (!queued[v]) {
        queued[v] = 1;
        queue[tail] = v;
        tail = (tail + 1) % g->n;
        ++count;
    }
    if (active) return;
    active = 1;
    while (count) {
        int u = queue[head];
        head = (head + 1) % g->n;
        --count;
        queued[u] = 0;
        for (int i = g->head[u]; i >= 0; i = g->edges[i].next) {
            Edge *e = &g->edges[i];
            if (e->cap)
                distance_write(g, e->to, g->dist[u] + e->cost, i);
        }
    }
    active = 0;
}

int64_t solve_region(Graph *g) {
    queue = malloc((size_t)g->n * sizeof(*queue));
    queued = calloc((size_t)g->n, 1);
    if (!queue || !queued) fail("Allocation failed");
    int64_t answer = 0;
    for (int flow = 0; flow < g->robots; ++flow) {
        for (int i = 0; i < g->n; ++i) {
            g->dist[i] = INF;
            g->parent[i] = -1;
        }
        head = tail = count = active = 0;
        distance_write(g, g->source, 0, -1);
        if (g->dist[g->sink] == INF) fail("Not enough reachable shelters");
        answer += g->dist[g->sink];
        for (int v = g->sink; v != g->source;) {
            int i = g->parent[v];
            if (i < 0) fail("Broken residual path");
            --g->edges[i].cap;
            ++g->edges[i ^ 1].cap;
            v = g->edges[i ^ 1].to;
        }
    }
    free(queued);
    free(queue);
    return answer;
}
