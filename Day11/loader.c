#define _GNU_SOURCE
#include <stdint.h>
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <ctype.h>

typedef struct { uint64_t op; int64_t operand; uint64_t cond; int64_t threshold; } Instruction;
_Static_assert(sizeof(Instruction)==32, "ABI mismatch");

extern int64_t execute(const Instruction *,size_t,int64_t,uint64_t *);
static void fail(const char *msg) { fprintf(stderr,"%s\n",msg);exit(1); }

static int64_t number(const char **p) {
    char *end;
    errno=0;
    int64_t v=strtoimax(*p,&end,10);
    if(errno || end==*p) fail("Invalid integer");
    *p=end;
    return v;
}

static int take(const char **p,const char *s) {
    size_t n=strlen(s);
    if(strncmp(*p,s,n))return 0;
    *p+=n;return 1;
}

int main(int argc,char **argv) {
    FILE *f=fopen(argc>1?argv[1]:"input/input.txt","r");

    if(!f){perror("input");return 1;}
    int64_t start=2026;

    if(argc>2){const char *p=argv[2];start=number(&p);if(*p)fail("Invalid initial accumulator");}
    Instruction *code=NULL;size_t n=0,cap=0,lcap=0;char *line=NULL;

    while(getline(&line,&lcap,f)>=0) {
        line[strcspn(line,"\r\n")]=0;
        const char *p=line;
        if(!*p)continue;
        Instruction i={0};
        if(!take(&p,"acc = "))fail("Invalid instruction");
        if(take(&p,"acc + "))i.operand=number(&p);
        else {i.op=1;i.operand=number(&p);if(!take(&p," - acc"))fail("Invalid reflection");}
        if(take(&p," if acc < ")){i.cond=1;i.threshold=number(&p);}
        else if(take(&p," if acc > ")){i.cond=2;i.threshold=number(&p);}
        while(isspace((unsigned char)*p))++p;
        if(*p)fail("Unexpected instruction suffix");
        if(n==cap){cap=cap?cap*2:64;Instruction *t=realloc(code,cap*sizeof(*code));if(!t)fail("Allocation failed");code=t;}
        code[n++]=i;
    }
    
    if(ferror(f))fail("Read failure");
    fclose(f);free(line);
    uint64_t overflow=0;
    int64_t answer=execute(code,n,start,&overflow);
    free(code);
    if(overflow)fail("Accumulator overflowed int64_t");
    printf("Part 1: %" PRId64 "\n",answer);
    return 0;
}
