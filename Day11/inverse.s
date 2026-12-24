.equ CUR,0
.equ COUNT,8
.equ NEXT,16
.equ USED,24
.equ INDEX,48
.equ RESUME,56
.equ ANSWER,64

.text
.global inverse_execute
.type inverse_execute,@function
inverse_execute:
    push %rbx
    push %r12
    push %r13
    push %r14
    push %r15
    mov %rsp,%r14
    mov %rdx,%r15
    mov %rsi,%r13
    mov %rsi,%r12
    shl $5,%r12
    lea -32(%rdi,%r12),%r12
    lea layer_check(%rip),%rsp
    ret
.size inverse_execute,.-inverse_execute

# Every G starts an independently reusable gadget.
.macro G name
\name:
.endm
G g_pivot
    mov %rdx,%rsp
    ret
G g_layer_flags
    test %r13,%r13
    ret
G g_layer_choose
    lea reserve_chain(%rip),%rdx
    lea count_start(%rip),%r10
    cmovz %r10,%rdx
    ret
G g_empty_choose
    cmpq $0,COUNT(%r15)
    lea count_start(%rip),%r10
    cmovz %r10,%rdx
    ret
G g_reset_index
    movq $0,INDEX(%r15)
    ret

# Native helper ABI bridge. The helper is entered by ret on a normal
# aligned stack, and returns to a gadget which pivots back to a fixed chain.
G g_reserve_target
    lea interval_reserve(%rip),%r10
    lea layer_begin(%rip),%r11
    ret
G g_merge_target
    lea interval_merge(%rip),%r10
    lea layer_advance(%rip),%r11
    ret
G g_bridge
    mov %r11,RESUME(%r15)
    lea g_resume(%rip),%rsi
    mov %rsi,-8(%r14)
    mov %r10,-16(%r14)
    mov %r15,%rdi
    lea -16(%r14),%rsp
    ret
G g_resume
    mov RESUME(%r15),%rsp
    ret

G g_index_flags
    mov INDEX(%r15),%rcx
    cmp COUNT(%r15),%rcx
    ret
G g_index_choose
    lea false_begin(%rip),%rdx
    lea merge_chain(%rip),%r10
    cmovae %r10,%rdx
    ret
G g_interval_addr
    mov INDEX(%r15),%rdi
    shl $5,%rdi
    add CUR(%r15),%rdi
    ret
G g_load_lo
    mov (%rdi),%rax
    mov 8(%rdi),%rbx
    ret
G g_load_hi
    mov 16(%rdi),%r8
    mov 24(%rdi),%r9
    ret
G g_load_operand
    mov 8(%r12),%r10
    mov %r10,%r11
    sar $63,%r11
    ret
G g_load_threshold
    mov 24(%r12),%r10
    mov %r10,%r11
    sar $63,%r11
    ret
G g_false_dispatch
    mov 16(%r12),%rcx
    lea false_table(%rip),%rdi
    mov (%rdi,%rcx,8),%rdx
    ret
G g_true_dispatch
    mov 16(%r12),%rcx
    lea true_table(%rip),%rdi
    mov (%rdi,%rcx,8),%rdx
    ret
G g_opcode_dispatch
    mov (%r12),%rcx
    lea opcode_table(%rip),%rdi
    mov (%rdi,%rcx,8),%rdx
    ret
G g_clamp_lo
    # lo = max(lo, bound); signed high limb plus low-limb borrow.
    cmp %r10,%rax
    mov %rbx,%rsi
    sbb %r11,%rsi
    cmovl %r10,%rax
    cmovl %r11,%rbx
    ret
G g_clamp_hi
    # hi = min(hi, bound)
    cmp %r8,%r10
    mov %r11,%rsi
    sbb %r9,%rsi
    cmovl %r10,%r8
    cmovl %r11,%r9
    ret
G g_bound_dec
    sub $1,%r10
    sbb $0,%r11
    ret
G g_bound_inc
    add $1,%r10
    adc $0,%r11
    ret
G g_inverse_add_lo
    sub %r10,%rax
    sbb %r11,%rbx
    ret
G g_inverse_add_hi
    sub %r10,%r8
    sbb %r11,%r9
    ret
G g_reflect_hi
    # scratch = X - hi
    mov %r10,%rsi
    mov %r11,%rdi
    sub %r8,%rsi
    sbb %r9,%rdi
    ret
G g_reflect_lo
    # hi = X - lo
    mov %r10,%r8
    mov %r11,%r9
    sub %rax,%r8
    sbb %rbx,%r9
    ret
G g_reflect_swap
    mov %rsi,%rax
    mov %rdi,%rbx
    ret
G g_interval_flags
    # hi < lo means the intersection is empty.
    cmp %rax,%r8
    mov %r9,%rsi
    sbb %rbx,%rsi
    ret
G g_false_valid
    lea append_false(%rip),%rdx
    lea inverse_begin(%rip),%r10
    cmovl %r10,%rdx
    ret
G g_true_valid
    lea append_true(%rip),%rdx
    lea interval_advance(%rip),%r10
    cmovl %r10,%rdx
    ret
G g_output_addr
    mov USED(%r15),%rdi
    shl $5,%rdi
    add NEXT(%r15),%rdi
    ret
G g_store_lo
    mov %rax,(%rdi)
    mov %rbx,8(%rdi)
    ret
G g_store_hi
    mov %r8,16(%rdi)
    mov %r9,24(%rdi)
    ret
G g_output_advance
    incq USED(%r15)
    ret
G g_inverse_select
    lea inverse_begin(%rip),%rdx
    ret
G g_interval_next_select
    lea interval_advance(%rip),%rdx
    ret
G g_interval_step
    incq INDEX(%r15)
    ret
G g_index_select
    lea index_check(%rip),%rdx
    ret
G g_true_select
    lea true_begin(%rip),%rdx
    ret
G g_reverse_pc
    lea -32(%r12),%r12
    ret
G g_decrement
    dec %r13
    ret
G g_layer_select
    lea layer_check(%rip),%rdx
    ret
G g_zero_answer
    movq $0,ANSWER(%r15)
    movq $0,ANSWER+8(%r15)
    ret
G g_count_choose
    lea count_one(%rip),%rdx
    lea halt_chain(%rip),%r10
    cmovae %r10,%rdx
    ret
G g_interval_size
    sub %rax,%r8
    sbb %rbx,%r9
    add $1,%r8
    adc $0,%r9
    ret
G g_accumulate
    add %r8,ANSWER(%r15)
    adc %r9,ANSWER+8(%r15)
    ret
G g_count_select
    lea count_check(%rip),%rdx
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
layer_check:      .quad g_layer_flags,g_layer_choose,g_empty_choose,g_pivot
reserve_chain:    .quad g_reserve_target,g_bridge
layer_begin:      .quad g_reset_index,g_index_select,g_pivot
index_check:      .quad g_index_flags,g_index_choose,g_pivot
false_begin:      .quad g_interval_addr,g_load_lo,g_load_hi,g_load_threshold,g_false_dispatch,g_pivot
# False predicates: < Y becomes >= Y; > Y becomes <= Y.
false_lt:         .quad g_clamp_lo,g_interval_flags,g_false_valid,g_pivot
false_gt:         .quad g_clamp_hi,g_interval_flags,g_false_valid,g_pivot
append_false:     .quad g_output_addr,g_store_lo,g_store_hi,g_output_advance,g_inverse_select,g_pivot
inverse_begin:    .quad g_interval_addr,g_load_lo,g_load_hi,g_load_operand,g_opcode_dispatch,g_pivot
inverse_add:      .quad g_inverse_add_lo,g_inverse_add_hi,g_true_select,g_pivot
inverse_reflect:  .quad g_reflect_hi,g_reflect_lo,g_reflect_swap,g_true_select,g_pivot
true_begin:       .quad g_load_threshold,g_true_dispatch,g_pivot
true_lt:          .quad g_bound_dec,g_clamp_hi,g_interval_flags,g_true_valid,g_pivot
true_gt:          .quad g_bound_inc,g_clamp_lo,g_interval_flags,g_true_valid,g_pivot
true_always:      .quad g_interval_flags,g_true_valid,g_pivot
append_true:      .quad g_output_addr,g_store_lo,g_store_hi,g_output_advance,g_interval_next_select,g_pivot
interval_advance: .quad g_interval_step,g_index_select,g_pivot
merge_chain:      .quad g_merge_target,g_bridge
layer_advance:    .quad g_reverse_pc,g_decrement,g_layer_select,g_pivot
count_start:      .quad g_zero_answer,g_reset_index,g_count_select,g_pivot
count_check:      .quad g_index_flags,g_count_choose,g_pivot
count_one:        .quad g_interval_addr,g_load_lo,g_load_hi,g_interval_size,g_accumulate,g_interval_step,g_count_select,g_pivot
halt_chain:       .quad g_restore
false_table:      .quad inverse_begin,false_lt,false_gt
true_table:       .quad true_always,true_lt,true_gt
opcode_table:     .quad inverse_add,inverse_reflect
.section .note.GNU-stack,"",@progbits
