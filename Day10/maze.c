#define _GNU_SOURCE
#include "maze.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <inttypes.h>
#include <limits.h>

static void fail(const char *s) { fprintf(stderr, "%s\n", s); exit(1); }

static void arc(Graph *g, int u, int v, int cap, int cost) {
    int i = g->used;
    g->edges[i] = (Edge){v,g->head[u],cap,cost};
    g->head[u] = i;
    g->edges[i+1] = (Edge){u,g->head[v],0,-cost};
    g->head[v] = i+1;
    g->used += 2;
}

static int64_t region(char **rows, size_t h, size_t w) {
    if (!w || h > (size_t)INT_MAX/12/w) fail("Region too large");

    int cells = (int)(h*w);
    Graph g = {.n=cells+2,.source=cells,.sink=cells+1};

    g.head = malloc((size_t)g.n*sizeof(int));
    g.parent = malloc((size_t)g.n*sizeof(int));
    g.dist = malloc((size_t)g.n*sizeof(int64_t));
    g.edges = malloc((size_t)cells*12*sizeof(Edge));

    if (!g.head || !g.parent || !g.dist || !g.edges) fail("Allocation failed");
    for (int i=0;i<g.n;++i) g.head[i]=-1;

    for (size_t y=0;y<h;++y) for(size_t x=0;x<w;++x) {
        char c=rows[y][x];
        if(c=='#') continue;
        int u=(int)(y*w+x);
        if(c=='@'){ ++g.robots; arc(&g,g.source,u,1,0); }
        if(c=='S') arc(&g,u,g.sink,1,0);
        if(x+1<w && rows[y][x+1]!='#') {
            arc(&g,u,u+1,cells,1); arc(&g,u+1,u,cells,1);
        }
        if(y+1<h && rows[y+1][x]!='#') {
            int v=u+(int)w;
            arc(&g,u,v,cells,1); arc(&g,v,u,cells,1);
        }
    }

    int64_t result=solve_region(&g);
    free(g.head);free(g.parent);free(g.dist);free(g.edges);
    return result;
}
int main(int argc,char **argv) {
    FILE *f=fopen(argc>1?argv[1]:"input/input.txt","r");
    if(!f){perror("input");return 1;}

    char *line=NULL,**rows=NULL;size_t cap=0,h=0,w=0;
    uint64_t product=1; unsigned n=0;

    for(;;) {
        ssize_t len = getline(&line,&cap,f);
        if(len>=0) line[strcspn(line,"\r\n")]=0;
        if(len<0 || !*line) {
            if(h) {
                int64_t a=region(rows,h,w);
                if(a<0 || (a && product>UINT64_MAX/(uint64_t)a)) fail("Product overflow");
                product*= (uint64_t)a;
                printf("Region %u: %" PRId64 "\n",++n,a);
                for(size_t i=0;i<h;++i) free(rows[i]);
                h=0;
            }
            if(len<0) break;
            continue;
        }
        
        if(!h)w=strlen(line);
        if(strlen(line)!=w || strspn(line,"#.@S")!=w)fail("Invalid map");
        char **tmp=realloc(rows,(h+1)*sizeof(*rows));
        if(!tmp)fail("Allocation failed");
        rows=tmp;rows[h]=strdup(line);if(!rows[h++])fail("Allocation failed");
    }

    if(ferror(f)||!n)fail("Missing or unreadable regions");
    printf("Part 1: %" PRIu64 "\n",product);
    free(rows);free(line);fclose(f);return 0;
}
