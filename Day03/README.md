# Segfault gaming

compile with ` cc -std=c11 -O2 -Wall -Wextra -Werror solver.c probe.s -o solver` then run solver

Rather than representing the forest as a conventional array, i decided it would be funnier to encode the entire grid using virtual memory permissions. Each cell occupies a memory page, with trees marked as PROT_READ and empty ground marked as PROT_NONE.

To determine whether four trees form a square, the program attempts to read from each of the four corresponding pages. If all four accesses succeed, a square exists. Otherwise, the CPU generates a page fault, resulting in a SIGSEGV (a segfault)

A custom signal handler intercepts the segmentation fault and modifies the saved RIP within the interrupted execution context, redirecting execution to a failure path without terminating the program.

The MMU acts as a conditional statement, page permissions act as Boolean values, and segmentation faults are control flow primitives.