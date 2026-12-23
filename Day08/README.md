# Day 08 - Debug Register Oriented Programming

The state machine is entirely comprised of x86-64 hardware breakpoints.

R0–DR2 trigger conditional and unconditional state transitions, DR6
identifies which breakpoint fired, and DR7 controls breakpoint configuration.
A generic ptrace controller redirects RIP to the next state so it keeps working. 