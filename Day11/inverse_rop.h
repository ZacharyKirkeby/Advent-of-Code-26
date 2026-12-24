#pragma once
#include <stddef.h>
#include <stdint.h>
typedef __int128 Wide;
typedef unsigned __int128 UWide;
typedef struct { Wide lo, hi; } Interval;
typedef struct {
    Interval *cur;       // 0
    size_t count;        // 8
    void *map;           // 16
    size_t map_len;      // 24
    void *new_map;       // 32
    size_t new_len;      // 40
    size_t index;        // 48
    uint64_t status;     // 56
    UWide answer;        // 64
    Interval *false_end; // 80
    Interval *true_start;// 88
    Interval *true_end;  // 96
    Interval *out_start; // 104
    Interval *out_end;   // 112
    Interval *false_read;// 120
    Interval *true_read; // 128
} Inverse;

#define CHECK(member,off) _Static_assert(offsetof(Inverse,member)==off,"ROP context ABI")

CHECK(cur,0); CHECK(count,8); CHECK(map,16); CHECK(map_len,24);
CHECK(new_map,32); CHECK(new_len,40); CHECK(index,48); CHECK(status,56);
CHECK(answer,64); CHECK(false_end,80); CHECK(true_start,88); CHECK(true_end,96);
CHECK(out_start,104); CHECK(out_end,112); CHECK(false_read,120); CHECK(true_read,128);
_Static_assert(sizeof(Interval)==32,"ROP interval ABI");
#undef CHECK
void inverse_execute(const void *, size_t, Inverse *);
