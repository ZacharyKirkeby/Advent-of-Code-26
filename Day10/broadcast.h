#pragma once
#include <stddef.h>
#include <stdint.h>
typedef struct {
    int width, height, cells, robots;
    char *grid;
    int *start;
} Board;

typedef struct {
    uint32_t g;
    size_t parent;
    char action;
} State;

typedef struct Search Search;
struct Search {
    State *states;
    /* Remaining data belongs to my hook library. */
    void *context;
};

void state_write(Search *s, size_t id, uint32_t cost, size_t parent, char action);
uint64_t solve_broadcast(const Board *b);
