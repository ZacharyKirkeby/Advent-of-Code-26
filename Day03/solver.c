#define _GNU_SOURCE
#include <errno.h>
#include <inttypes.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/mman.h>
#include <ucontext.h>
#include <unistd.h>

extern int probe_square(const void *, const void *, const void *, const void *);
extern const char probe_begin[], probe_end[], probe_failed[];
static uintptr_t forest_start, forest_end;

static void segv(int sig, siginfo_t *info, void *context)
{
    ucontext_t *ctx = context;
    uintptr_t rip = (uintptr_t)ctx->uc_mcontext.gregs[REG_RIP];
    uintptr_t addr = (uintptr_t)info->si_addr;

    if (sig != SIGSEGV || info->si_code != SEGV_ACCERR ||
        rip < (uintptr_t)probe_begin ||
        rip >= (uintptr_t)probe_end ||
        addr < forest_start || addr >= forest_end)
        _exit(128 + SIGSEGV);

    ctx->uc_mcontext.gregs[REG_RIP] =
        (greg_t)(uintptr_t)probe_failed;
}

static void die(const char *msg)
{
    perror(msg);
    exit(EXIT_FAILURE);
}

int main(int argc, char **argv)
{
    const char *path = argc > 1 ? argv[1] : "input/input.txt";
    FILE *fp = fopen(path, "r");
    if (!fp) die(path);

    char *line = NULL;
    size_t cap = 0, width = 0, height = 0;
    ssize_t n;

    // first pass: validate the grid and get its dimensions
    while ((n = getline(&line, &cap, fp)) != -1) {
        while (n && (line[n-1] == '\n' || line[n-1] == '\r'))
            --n;

        if (!n || (height && (size_t)n != width)) {
            fprintf(stderr, "Invalid grid dimensions\n");
            return 1;
        }

        width = (size_t)n;

        for (size_t x = 0; x < width; ++x)
            if (line[x] != '#' && line[x] != '.') {
                fprintf(stderr, "Invalid grid character\n");
                return 1;
            }

        ++height;
    }

    if (ferror(fp)) die("getline");

    if (!height) {
        fprintf(stderr, "Empty grid\n");
        return 1;
    }

    long p = sysconf(_SC_PAGESIZE);
    if (p <= 0) die("sysconf");

    size_t page = (size_t)p;

    if (width > SIZE_MAX / height ||
        width * height > SIZE_MAX / page) {
        fprintf(stderr, "Grid too large\n");
        return 1;
    }

    size_t length = width * height * page;

    unsigned char *forest = mmap(
        NULL, length, PROT_NONE,
        MAP_PRIVATE | MAP_ANONYMOUS, -1, 0
    );

    if (forest == MAP_FAILED) die("mmap");

    forest_start = (uintptr_t)forest;
    forest_end = forest_start + length;

    // trees get readable pages, everything else stays inaccessible
    if (fseek(fp, 0, SEEK_SET)) die("fseek");

    for (size_t y = 0; y < height; ++y) {
        if (getline(&line, &cap, fp) < 0)
            die("getline");

        for (size_t x = 0; x < width;) {
            if (line[x] != '#') {
                ++x;
                continue;
            }

            size_t start = x++;

            while (x < width && line[x] == '#')
                ++x;

            if (mprotect(
                forest + (y * width + start) * page,
                (x - start) * page,
                PROT_READ))
                die("mprotect");
        }
    }

    free(line);
    fclose(fp);

    struct sigaction sa = {0};
    sa.sa_sigaction = segv;
    sa.sa_flags = SA_SIGINFO;

    sigemptyset(&sa.sa_mask);

    if (sigaction(SIGSEGV, &sa, NULL))
        die("sigaction");

    uint64_t part1 = 0, part2 = 0, candidates = 0;
    size_t limit = width < height ? width : height;

    // they hate me and the trees rotate now
    for (size_t a = 1; a < limit; ++a) {
        for (size_t b = 0; b < limit - a; ++b) {

            // the bounding box of a rotated square is (a+b) x (a+b)
            for (size_t y = 0; y < height - a - b; ++y) {
                for (size_t x = b; x < width - a; ++x) {

                    unsigned char *p1 = forest + (y * width + x) * page;
                    unsigned char *p2 = forest + ((y + b) * width + x + a) * page;
                    unsigned char *p3 = forest + ((y + a) * width + x - b) * page;
                    unsigned char *p4 = forest + ((y + a + b) * width + x + a - b) * page;

                    int valid = probe_square(p1, p2, p3, p4);
                    part2 += valid;

                    // if b is zero then the square isnt rotated
                    if (b == 0)
                        part1 += valid;

                    ++candidates;
                }
            }
        }
    }

    printf("Part 1: %" PRIu64 "\n", part1);
    printf("Part 2: %" PRIu64 "\n", part2);
    printf("Candidates: %" PRIu64 "\n", candidates);
    printf("SIGSEGVs: %" PRIu64 "\n", candidates - part2);
    printf("Virtual memory: %zu bytes\n", length);

    munmap(forest, length);

    return 0;
}
