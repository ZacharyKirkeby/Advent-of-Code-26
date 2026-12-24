#pragma once
#include <stddef.h>
#include <stdint.h>

typedef __int128 Wide;
typedef unsigned __int128 UWide;
typedef struct { Wide lo, hi; } Interval;
typedef struct {
    Interval *cur;       // 0
    size_t count;        // 8
    Interval *next;      // 16
    size_t used;         // 24
    size_t cur_cap;      // 32
    size_t next_cap;     // 40
    size_t index;        // 48
    const void *resume;  // 56
    UWide answer;        // 64
} Inverse;
#define CHECK(member,off) _Static_assert(offsetof(Inverse,member)==off,"ROP context ABI")
CHECK(cur,0); CHECK(count,8); CHECK(next,16); CHECK(used,24);
CHECK(index,48); CHECK(resume,56); CHECK(answer,64);
_Static_assert(sizeof(Interval)==32,"ROP interval ABI");
#undef CHECK

void interval_reserve(Inverse *);
void interval_merge(Inverse *);
void inverse_execute(const void *,size_t,Inverse *);
