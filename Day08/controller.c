#define _GNU_SOURCE
#include <errno.h>
#include <inttypes.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ptrace.h>
#include <sys/user.h>
#include <sys/wait.h>
#include <unistd.h>

struct state {
    uintptr_t entry, checkpoint;
    const struct state *no, *yes;
};

extern const struct state machine_start, machine_part2;
extern unsigned char branch_false, branch_true;
static pid_t child;

static void fail(const char *msg) {
    perror(msg);
    if (child > 0) {
        kill(child, SIGKILL);
        waitpid(child, NULL, 0);
    }
    exit(EXIT_FAILURE);
}

static long trace(enum __ptrace_request op, uintptr_t addr, uintptr_t data) {
    errno = 0;
    long result = ptrace(op, child, (void *)addr, (void *)data);
    if (result == -1 && errno) fail("ptrace");
    return result;
}

static uintptr_t dr_offset(unsigned n) {
    return offsetof(struct user, u_debugreg) + n * sizeof(((struct user *)0)->u_debugreg[0]);
}

static void dr_write(unsigned n, uintptr_t value) {
    trace(PTRACE_POKEUSER, dr_offset(n), value);
}

static unsigned long dr_read(unsigned n) {
    return (unsigned long)trace(PTRACE_PEEKUSER, dr_offset(n), 0);
}

static int wait_child(void) {
    int status;
    while (waitpid(child, &status, 0) == -1) {
        if (errno != EINTR) fail("waitpid");
    }
    return status;
}

static int execute(const struct state *s, struct user_regs_struct *r) {
    unsigned long long transitions = 0;
    for (;;) {
        dr_write(7, 0);
        dr_write(6, 0);
        if (s->checkpoint) {
            if (s->yes) {
                dr_write(0, (uintptr_t)&branch_false);
                dr_write(1, (uintptr_t)&branch_true);
                // L0/L1; RW0/RW1 = write; LEN0/LEN1 = one byte.
                dr_write(7, 0x00110005);
            } else {
                dr_write(2, s->checkpoint);
                dr_write(7, 0x10);
            }
        }
        r->rip = s->entry;
        r->eflags &= ~(1UL << 16);
        trace(PTRACE_SETREGS, 0, (uintptr_t)r);
        trace(PTRACE_CONT, 0, 0);
        int status = wait_child();
        if (WIFEXITED(status)) {
            child = 0;
            fprintf(stderr, "Hardware transitions: %llu\n", transitions);
            return s->checkpoint ? 1 : WEXITSTATUS(status);
        }
        if (!WIFSTOPPED(status) || WSTOPSIG(status) != SIGTRAP || !s->checkpoint) {
            fprintf(stderr, "Unexpected tracee status: %#x\n", status);
            errno = EPROTO; fail("state machine");
        }
        siginfo_t info;
        trace(PTRACE_GETSIGINFO, 0, (uintptr_t)&info);
        trace(PTRACE_GETREGS, 0, (uintptr_t)r);
        unsigned event = dr_read(6) & 15;
        if (info.si_code != TRAP_HWBKPT || r->rip != s->checkpoint ||
            (s->yes ? (event != 1 && event != 2) : event != 4)) {
            fprintf(stderr, "Bad Debug event: code=%d DR6=%x RIP=%llx\n",
                    info.si_code, event, r->rip);
            errno = EPROTO; fail("debug transition");
        }
        s = event == 2 ? s->yes : s->no;
        ++transitions;
    }
}

int main(int argc, char **argv) {
    const char *part = argc > 2 ? argv[2] : "1";
    if (argc > 3 || (strcmp(part, "1") && strcmp(part, "2"))) {
        fprintf(stderr, "Usage: %s [input] [1|2]\n", argv[0]);
        return 1;
    }

    int part2 = !strcmp(part, "2");
    FILE *f = fopen(argc > 1 ? argv[1] : "input/input.txt", "r");
    if (!f) fail("input");
    char *seed = NULL;
    uint64_t start, length;
    if (fscanf(f, " Seed: %ms Password start: %" SCNu64 " Password length: %" SCNu64,
               &seed, &start, &length) != 3 || !start || !length ||
        length > SIZE_MAX - 1 || start > UINT64_MAX - (length - 1)) {
        fprintf(stderr, "Invalid input\n"); return 1;
    }
    fclose(f);
    if (strlen(seed) < 2) { fprintf(stderr, "Seed must contain at least two letters\n"); return 1; }
    char *output = malloc((size_t)length + 1);
    if (!output) fail("malloc");

    if (part2 && UINT64_MAX - start - (length - 1) < UINT64_C(100000000000000)) {
        fprintf(stderr, "Part 2 position overflows uint64_t\n");
        return 1;
    }

    child = fork();
    if (child < 0) fail("fork");
    if (!child) {
        if (ptrace(PTRACE_TRACEME, 0, NULL, NULL) == -1) _exit(1);
        raise(SIGSTOP);
        _exit(1);
    }
    int status = wait_child();
    if (!WIFSTOPPED(status) || WSTOPSIG(status) != SIGSTOP) {
        fprintf(stderr, "Tracee initialization failed\n"); return 1;
    }
    trace(PTRACE_SETOPTIONS, 0, PTRACE_O_EXITKILL);
    struct user_regs_struct r;
    trace(PTRACE_GETREGS, 0, (uintptr_t)&r);
    r.r8 = (uintptr_t)seed; r.r9 = strlen(seed);
    r.r10 = start; r.r11 = length; r.r12 = (uintptr_t)output; r.r14 = 0;
    int result = execute(part2 ? &machine_part2 : &machine_start, &r);
    free(output); free(seed);
    return result;
}
