#define _GNU_SOURCE
#include "broadcast.h"
#include <dlfcn.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define NONE SIZE_MAX
#define UNREACHED UINT32_MAX
#define PDB_BUDGET (8u*1024u*1024u)
#define PDB_MAX_PAIRS 128

static const char directions[]="UDLR";

typedef struct { int *tiles,n,robots,shelters; } Component;
typedef struct { int a,b; uint32_t *dist; } Pair;
typedef struct { size_t id; uint32_t g; uint64_t f; } Entry;

typedef struct {
    const Board *b;
    int (*move)[4];
    int *comp,*local,*single_pos;
    uint32_t *distance;
    Component *components;
    int nc;
    Pair pairs[PDB_MAX_PAIRS];
    size_t np;
    int *positions, * current, * next;
    size_t count, capacity, * table, table_cap;
    Entry *heap;
    size_t heap_n, heap_cap, goal, expanded;
    int active;
} Context;

static void (*original_write)(Search *,size_t,uint32_t,size_t,char);
static void fail(const char *s){fprintf(stderr,"%s\n",s);exit(1);}

static void *resize(void *p,size_t n,size_t size) {
    if(size && n>SIZE_MAX/size)fail("Allocation size overflow");
    void *q=realloc(p,n*size);
    if(n&&!q)fail("Allocation failed");
    return q;
}

static void *zero(size_t n,size_t size) {
    if(size && n>SIZE_MAX/size)fail("Allocation size overflow");
    void *p=calloc(n,size);
    if(n&&!p)fail("Allocation failed");
    return p;
}

static size_t larger(size_t n) {
    if(n>SIZE_MAX/2)fail("Search capacity overflow");
    return n?n*2:1024;
}

// reverse single-robot distances.
static void prepare(Context *c) {
    const Board *b=c->b;
    int n=b->cells,w=b->width,h=b->height;

    c->move=resize(NULL,n,sizeof(*c->move));
    c->comp=resize(NULL,n,sizeof(int));
    c->local=resize(NULL,n,sizeof(int));
    c->distance=resize(NULL,n,sizeof(uint32_t));
    c->components=zero(n,sizeof(Component));

    int *q=resize(NULL,n,sizeof(int));

    for(int i=0;i<n;++i) {
        int x=i%w,y=i/w;
        int v[4]={y?i-w:i,y+1<h?i+w:i,x?i-1:i,x+1<w?i+1:i};
        for(int d=0;d<4;++d)c->move[i][d]=b->grid[v[d]]=='#'?i:v[d];
        c->comp[i]=-1;
        c->distance[i]=UNREACHED;
    }

    for(int i=0;i<n;++i)if(b->grid[i]!='#' && c->comp[i]<0) {
        Component *a=&c->components[c->nc];
        int end=0;
        q[end++]=i;c->comp[i]=c->nc;

        for(int j=0;j<end;++j) {
            int u=q[j];c->local[u]=j;
            a->robots+=b->grid[u]=='@';a->shelters+=b->grid[u]=='S';

            for(int d=0;d<4;++d) {
                int v=c->move[u][d];
                if(c->comp[v]<0){c->comp[v]=c->nc;q[end++]=v;}
            }
        }
        if(a->robots>a->shelters)fail("Component has too few shelters");

        a->n=end;a->tiles=resize(NULL,end,sizeof(int));
        memcpy(a->tiles,q,(size_t)end*sizeof(int));
        ++c->nc;
    }
    int end=0;

    for(int i=0;i<n;++i)if(b->grid[i]=='S'){
        c->distance[i]=0;q[end++]=i;
    }

    for(int j=0;j<end;++j)for(int d=0;d<4;++d) {
        int u=q[j],v=c->move[u][d];
        if(c->distance[v]==UNREACHED){c->distance[v]=c->distance[u]+1;q[end++]=v;}
    }

    free(q);
    c->single_pos=resize(NULL,c->nc,sizeof(int));
}

// Reverse predecessors
static int predecessors(const Context *c,int u,int d,int out[2]) {
    int n=0,v=c->move[u][d^1];
    if(c->move[u][d]==u)out[n++]=u;
    if(v!=u && c->move[v][d]==u)out[n++]=v;
    return n;
}

static void prepare_pairs(Context *c) {
    size_t budget=PDB_BUDGET;
    for(int i=0;i<c->nc;++i) {
        Component *a=&c->components[i];
        if(a->robots!=1)continue;

        for(int j=i+1;j<c->nc && c->np<PDB_MAX_PAIRS;++j) {
            Component *b=&c->components[j];
            if(b->robots!=1 || (size_t)a->n>budget/(size_t)b->n)continue;
            size_t n=(size_t)a->n*b->n;
            uint32_t *dist=resize(NULL,n,sizeof(uint32_t));
            uint32_t *q=resize(NULL,n,sizeof(uint32_t));

            for(size_t k=0;k<n;++k)dist[k]=UNREACHED;
            size_t end=0;

            for(int x=0;x<a->n;++x)if(c->b->grid[a->tiles[x]]=='S')
                for(int y=0;y<b->n;++y)if(c->b->grid[b->tiles[y]]=='S'){
                    uint32_t k=(uint32_t)((size_t)x*b->n+y);
                    dist[k]=0;q[end++]=k;
                }

            for(size_t k=0;k<end;++k) {
                uint32_t id=q[k];
                int u=a->tiles[id/b->n],v=b->tiles[id%b->n];

                for(int d=0;d<4;++d) {
                    int pu[2],pv[2],nu=predecessors(c,u,d,pu),nv=predecessors(c,v,d,pv);

                    for(int x=0;x<nu;++x)for(int y=0;y<nv;++y) {
                        // fah this will run forever
                        uint32_t z=(uint32_t)((size_t)c->local[pu[x]]*b->n+c->local[pv[y]]);
                        if(dist[z]==UNREACHED){dist[z]=dist[id]+1;q[end++]=z;}
                    }
                }
            }
            free(q);
            c->pairs[c->np++]=(Pair){i,j,dist};budget-=n;
        }
        if(c->np==PDB_MAX_PAIRS || !budget)break;
    }
}

static uint32_t heuristic(Context *c,const int *p) {
    uint32_t h=0;
    for(int k=0;k<c->b->robots;++k) {
        int v=p[k];
        if(c->distance[v]>h)h=c->distance[v];
        c->single_pos[c->comp[v]]=c->local[v];
    }
    for(size_t k=0;k<c->np;++k) {
        Pair *a=&c->pairs[k];
        uint32_t d=a->dist[(size_t)c->single_pos[a->a]*c->components[a->b].n+c->single_pos[a->b]];
        if(d>h)h=d;
    }
    return h;
}
static uint64_t hash_positions(const int *p,int n) {
    uint64_t h=UINT64_C(1469598103934665603);
    for(int i=0;i<n;++i){h^=(uint32_t)p[i];h*=UINT64_C(1099511628211);}
    return h;
}

static size_t slot(Context *c,const int *p) {
    size_t t=(size_t)hash_positions(p,c->b->robots)&(c->table_cap-1);
    while(c->table[t]) {
        size_t id=c->table[t]-1;
        if(!memcmp(c->positions+id*(size_t)c->b->robots,p,(size_t)c->b->robots*sizeof(int)))break;
        t=(t+1)&(c->table_cap-1);
    }
    return t;
}

static void grow_table(Context *c) {
    free(c->table);c->table_cap=larger(c->table_cap);
    c->table=zero(c->table_cap,sizeof(size_t));
    for(size_t i=0;i<c->count;++i)c->table[slot(c,c->positions+i*(size_t)c->b->robots)]=i+1;
}

static int before(Entry a,Entry b) {return a.f<b.f || (a.f==b.f && a.g>b.g);}
static void push(Context *c,Entry e) {
    if(c->heap_n==c->heap_cap) {
        c->heap_cap=larger(c->heap_cap);
        c->heap=resize(c->heap,c->heap_cap,sizeof(Entry));
    }
    size_t i=c->heap_n++;
    while(i && before(e,c->heap[(i-1)/2])){c->heap[i]=c->heap[(i-1)/2];i=(i-1)/2;}
    c->heap[i]=e;
}

static Entry pop(Context *c) {
    Entry first=c->heap[0],e=c->heap[--c->heap_n];
    size_t i=0;
    while(i<c->heap_n/2) {
        size_t j=i*2+1;
        if(j+1<c->heap_n && before(c->heap[j+1],c->heap[j]))++j;
        if(!before(c->heap[j],e))break;
        c->heap[i]=c->heap[j];i=j;
    }
    if(c->heap_n)c->heap[i]=e;
    return first;
}

static int find_robot(const int *p,int n,int v) {
    int lo=0,hi=n;
    while(lo<hi){int m=lo+(hi-lo)/2;if(p[m]<v)lo=m+1;else hi=m;}
    return lo<n && p[lo]==v?lo:-1;
}

// Advance the first robots first
// a robot blocked against a wall also blocks the robots behind it.
static void broadcast(Context *c,int d) {
    int n=c->b->robots,*p=c->current,*q=c->next;
    memcpy(q,p,(size_t)n*sizeof(int));
    for(int k=0;k<n;++k) {
        int i=(d==1||d==3)?n-1-k:k;
        int v=c->move[p[i]][d],j=find_robot(p,n,v);
        if(j<0 || q[j]!=v)q[i]=v;
    }
    //robot occupancy.
    for(int i=1;i<n;++i) {
        int v=q[i],j=i;
        while(j && q[j-1]>v){q[j]=q[j-1];--j;}
        q[j]=v;
    }
}
static void discover(Search *s,const int *p,uint32_t cost,size_t parent,char action) {
    Context *c=s->context;
    if(heuristic(c,p)==UNREACHED)return;
    if(!c->table_cap || c->count>=c->table_cap/2)grow_table(c);
    size_t t=slot(c,p);

    if(!c->table[t]) {
        if(c->count==c->capacity) {
            c->capacity=larger(c->capacity);
            s->states=resize(s->states,c->capacity,sizeof(State));
            c->positions=resize(c->positions,c->capacity,(size_t)c->b->robots*sizeof(int));
        }

        size_t id=c->count++;
        c->table[t]=id+1;
        memcpy(c->positions+id*(size_t)c->b->robots,p,(size_t)c->b->robots*sizeof(int));
        s->states[id].g=UNREACHED;
    }
    size_t id=c->table[t]-1;
    if(cost<s->states[id].g)state_write(s,id,cost,parent,action);
}


void state_write(Search *s,size_t id,uint32_t cost,size_t parent,char action) {
    Context *c=s->context;
    if(!original_write) {
        original_write=dlsym(RTLD_NEXT,"state_write");
        if(!original_write)fail("Cannot resolve original state_write");
    }

    original_write(s,id,cost,parent,action);
    uint32_t h=heuristic(c,c->positions+id*(size_t)c->b->robots);
    push(c,(Entry){id,cost,(uint64_t)cost+h});
    if(c->active)return;

    c->active=1;

    while(c->heap_n) {

        Entry e=pop(c);
        if(s->states[e.id].g!=e.g)continue;
        memcpy(c->current,c->positions+e.id*(size_t)c->b->robots,(size_t)c->b->robots*sizeof(int));
        ++c->expanded;
        if(e.f==e.g){c->goal=e.id;break;}
        if(e.g==UNREACHED-1)fail("Instruction count overflow");
        for(int d=0;d<4;++d) {
            broadcast(c,d);
            discover(s,c->next,e.g+1,e.id,directions[d]);
        }
    }
    c->active=0;
}

uint64_t solve_broadcast(const Board *b) {
    if(!b->robots)return 0;

    Context c={.b=b,.goal=NONE};
    Search s={.context=&c};

    prepare(&c);prepare_pairs(&c);

    c.current=resize(NULL,b->robots,sizeof(int));
    c.next=resize(NULL,b->robots,sizeof(int));

    discover(&s,b->start,0,NONE,0);
    if(c.goal==NONE)fail("No broadcast sequence reaches all shelters");

    uint32_t answer=s.states[c.goal].g;
    char *path=resize(NULL,(size_t)answer+1,1);
    path[answer]=0;
    size_t id=c.goal;

    for(uint32_t i=answer;i;--i) {
        if(id==NONE)fail("Broken predecessor chain");
        path[i-1]=s.states[id].action;id=s.states[id].parent;
    }

    if(id==NONE || s.states[id].parent!=NONE)fail("Broken predecessor chain");
    fprintf(stderr,"Broadcast: %s (states: %zu, expanded: %zu, pair tables: %zu)\n",
            path,c.count,c.expanded,c.np);
            
    free(path);
    for(size_t i=0;i<c.np;++i)free(c.pairs[i].dist);
    for(int i=0;i<c.nc;++i)free(c.components[i].tiles);
    free(c.components);free(c.comp);free(c.local);free(c.single_pos);
    free(c.distance);free(c.move);free(c.current);free(c.next);
    free(c.positions);free(c.table);free(c.heap);free(s.states);
    return answer;
}
