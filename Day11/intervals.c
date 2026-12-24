#include "inverse.h"
#include <stdio.h>
#include <stdlib.h>
static void fail(void){fputs("Interval allocation failed\n",stderr);exit(1);}

// Generic storage operations only. No bytecode, conditions, or inverse arithmetic.
void interval_reserve(Inverse *s) {
    if(s->count>SIZE_MAX/2/sizeof(Interval))fail();
    size_t need=s->count*2;
    if(need>s->next_cap) {
        Interval *p=realloc(s->next,need*sizeof(*p));
        if(!p)fail();
        s->next=p;s->next_cap=need;
    }
    s->used=0;
}

static int compare(const void *a,const void *b) {
    const Interval *x=a,*y=b;
    if(x->lo<y->lo)return -1;
    if(x->lo>y->lo)return 1;
    return (x->hi>y->hi)-(x->hi<y->hi);
}

void interval_merge(Inverse *s) {
    if(s->used>1)qsort(s->next,s->used,sizeof(Interval),compare);
    size_t n=0;
    for(size_t i=0;i<s->used;++i) {
        Interval x=s->next[i];
        // Endpoints cannot reach +/-2^127: at most SIZE_MAX/32
        // signed 64-bit operands can affect a signed 64-bit target.
        if(n && x.lo<=s->next[n-1].hi+1) {
            if(x.hi>s->next[n-1].hi)s->next[n-1].hi=x.hi;
        } else s->next[n++]=x;
    }
    Interval *p=s->cur;s->cur=s->next;s->next=p;
    size_t cap=s->cur_cap;s->cur_cap=s->next_cap;s->next_cap=cap;
    s->count=n;
}
