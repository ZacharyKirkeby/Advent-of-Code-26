#define _GNU_SOURCE
#include "broadcast.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <inttypes.h>
#include <limits.h>

static void fail(const char *s) { fprintf(stderr,"%s\n",s); exit(1); }

static uint64_t region(char **rows,size_t h,size_t w) {
    if(!w || h>(size_t)INT_MAX/w) fail("Region too large");
    Board b={.width=(int)w,.height=(int)h,.cells=(int)(w*h)};
    b.grid=malloc((size_t)b.cells);
    b.start=malloc((size_t)b.cells*sizeof(int));
    if(!b.grid||!b.start)fail("Allocation failed");

    for(size_t y=0;y<h;++y)for(size_t x=0;x<w;++x) {
        int i=(int)(y*w+x);
        b.grid[i]=rows[y][x];
        if(b.grid[i]=='@')b.start[b.robots++]=i;
    }

    uint64_t a=solve_broadcast(&b);
    free(b.grid);free(b.start);
    return a;
}

int main(int argc,char **argv) {
    FILE *f=fopen(argc>1?argv[1]:"input/input.txt","r");
    if(!f){perror("input");return 1;}
    char *line=NULL,**rows=NULL;size_t cap=0,h=0,w=0;
    uint64_t product=1;unsigned n=0;
    for(;;) {

        ssize_t len=getline(&line,&cap,f);
        if(len>=0)line[strcspn(line,"\r\n")]=0;
        if(len<0 || !*line) {
            if(h) {
                uint64_t a=region(rows,h,w);
                if(a && product>UINT64_MAX/a)fail("Product overflow");
                product*=a;
                printf("Region %u: %" PRIu64 "\n",++n,a);
                fflush(stdout);
                for(size_t i=0;i<h;++i)free(rows[i]);
                h=0;
            }
            if(len<0)break;
            continue;
        }

        if(!h)w=strlen(line);
        if(strlen(line)!=w || strspn(line,"#.@S")!=w)fail("Invalid map");
        char **tmp=realloc(rows,(h+1)*sizeof(*rows));
        if(!tmp)fail("Allocation failed");
        rows=tmp;rows[h]=strdup(line);if(!rows[h++])fail("Allocation failed");
    }
    
    if(ferror(f)||!n)fail("Missing or unreadable regions");
    printf("Part 2: %" PRIu64 "\n",product);
    free(rows);free(line);fclose(f);
    return 0;
}
