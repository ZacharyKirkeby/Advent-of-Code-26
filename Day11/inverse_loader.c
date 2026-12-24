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

#include "inverse.h"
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
static void print_unsigned(UWide n) {
    char b[40];size_t i=0;
    do { b[i++]=(char)('0'+n%10); n/=10; } while(n);
    while(i)putchar(b[--i]);
}
static void print_wide(Wide n) {
    if(n<0){putchar('-');print_unsigned(0-(UWide)n);}
    else print_unsigned((UWide)n);
}
int main(int argc,char **argv) {
    FILE *f=fopen(argc>1?argv[1]:"input/input.txt","r");
    if(!f){perror("input");return 1;}
    int64_t start=2026;
    if(argc>2){const char *p=argv[2];start=number(&p);if(*p)fail("Invalid target item");}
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
    Inverse s={0};
    s.cur=malloc(sizeof(Interval));
    if(!s.cur)fail("Allocation failed");
    s.cur[0]=(Interval){start,start};
    s.count=s.cur_cap=1;
    inverse_execute(code,n,&s);
    free(code);
    if(argc>3 && !strcmp(argv[3],"--ranges")) {
        for(size_t i=0;i<s.count;++i) {
            print_wide(s.cur[i].lo);
            fputs("..",stdout);
            print_wide(s.cur[i].hi);
            putchar('\n');
        }
    }
    fputs("Part 2: ",stdout);
    print_unsigned(s.answer);
    putchar('\n');
    free(s.cur);free(s.next);
    return 0;
}
