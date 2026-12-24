.text
.global execute
.type execute,@function
execute:
    push %rbx
    push %r12
    push %r13
    push %r14
    push %r15
    mov %rsp,%r14
    mov %rdi,%r12
    mov %rsi,%r13
    mov %rdx,%rax
    mov %rcx,%r15
    lea check_chain(%rip),%rsp
    ret
.size execute,.-execute

.macro G name
\name:
.endm
G g_count_flags
    test %r13,%r13
    ret
G g_choose_count
    lea fetch_chain(%rip),%rdx
    lea halt_chain(%rip),%r10
    cmovz %r10,%rdx
    ret
G g_pivot
    mov %rdx,%rsp
    ret
G g_fetch_opcode
    mov (%r12),%r8
    ret
G g_fetch_operand
    mov 8(%r12),%rbx
    ret
G g_fetch_condition
    mov 16(%r12),%rcx
    ret
G g_fetch_threshold
    mov 24(%r12),%r9
    ret
G g_cond_dispatch
    lea cond_table(%rip),%r10
    mov (%r10,%rcx,8),%rdx
    ret
G g_compare
    cmp %r9,%rax
    ret
G g_choose_lt
    lea advance_chain(%rip),%rdx
    lea dispatch_chain(%rip),%r10
    cmovl %r10,%rdx
    ret
G g_choose_gt
    lea advance_chain(%rip),%rdx
    lea dispatch_chain(%rip),%r10
    cmovg %r10,%rdx
    ret
G g_op_dispatch
    lea op_table(%rip),%r10
    mov (%r10,%r8,8),%rdx
    ret
G g_add
    add %rbx,%rax
    ret
G g_sub
    sub %rax,%rbx
    ret
G g_swap
    xchg %rax,%rbx
    ret
G g_overflow_check
    lea advance_chain(%rip),%rdx
    lea overflow_chain(%rip),%r10
    cmovo %r10,%rdx
    ret
G g_overflow
    # return without continuing
    movq $1,(%r15)
    ret
G g_advance_pc
    lea 32(%r12),%r12
    ret
G g_decrement
    dec %r13
    ret
G g_select_check
    lea check_chain(%rip),%rdx
    ret
G g_restore
    mov %r14,%rsp
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %rbx
    ret

.section .data.rel.ro,"aw"
.balign 8
check_chain:     .quad g_count_flags,g_choose_count,g_pivot
fetch_chain:     .quad g_fetch_opcode,g_fetch_operand,g_fetch_condition,g_fetch_threshold,g_cond_dispatch,g_pivot
dispatch_chain:  .quad g_op_dispatch,g_pivot
lt_chain:        .quad g_compare,g_choose_lt,g_pivot
gt_chain:        .quad g_compare,g_choose_gt,g_pivot
add_chain:       .quad g_add,g_overflow_check,g_pivot
reflect_chain:   .quad g_sub,g_swap,g_overflow_check,g_pivot
advance_chain:   .quad g_advance_pc,g_decrement,g_select_check,g_pivot
overflow_chain:  .quad g_overflow,g_restore
halt_chain:      .quad g_restore
cond_table:      .quad dispatch_chain,lt_chain,gt_chain
op_table:        .quad add_chain,reflect_chain
.section .note.GNU-stack,"",@progbits
