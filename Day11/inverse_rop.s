.equ CUR,0
.equ COUNT,8
.equ MAP,16
.equ MAPLEN,24
.equ NEWMAP,32
.equ NEWLEN,40
.equ INDEX,48
.equ STATUS,56
.equ ANSWER,64
.equ FEND,80
.equ TSTART,88
.equ TEND,96
.equ OSTART,104
.equ OEND,112
.equ FREAD,120
.equ TREAD,128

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

# The workspace contains n false intervals, n true intervals, and
# 2*n output intervals. No allocation or merge helper is called.
G g_size_flags
    mov COUNT(%r15),%rsi
    movabs $0x01ffffffffffffff,%r10
    cmp %r10,%rsi
    ret
G g_size_choose
    lea mmap_chain(%rip),%rdx
    lea error_chain(%rip),%r10
    cmova %r10,%rdx
    ret
G g_mmap_size
    shl $7,%rsi
    mov %rsi,NEWLEN(%r15)
    ret
G g_mmap_args1
    xor %edi,%edi
    mov $3,%edx
    ret
G g_mmap_args2
    mov $0x22,%r10d
    mov $-1,%r8
    xor %r9d,%r9d
    ret
G g_mmap_number
    mov $9,%eax
    ret
G g_syscall
    syscall
    ret
G g_syscall_flags
    cmp $-4095,%rax
    ret
G g_mmap_choose
    lea mmap_result(%rip),%rdx
    lea error_chain(%rip),%r10
    cmovae %r10,%rdx
    ret
G g_map_store
    mov %rax,NEWMAP(%r15)
    mov %rax,FEND(%r15)
    mov %rax,FREAD(%r15)
    ret
G g_partition_size
    mov COUNT(%r15),%rsi
    shl $5,%rsi
    ret
G g_partition_true
    # Addition fills the true stream forward, reflection backward.
    lea (%rax,%rsi),%rdi
    lea (%rdi,%rsi),%rcx
    cmpq $1,(%r12)
    cmove %rcx,%rdi
    mov %rdi,TSTART(%r15)
    mov %rdi,TEND(%r15)
    ret
G g_partition_out
    mov %rcx,OSTART(%r15)
    mov %rcx,OEND(%r15)
    ret
G g_error
    movq $1,STATUS(%r15)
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
G g_false_addr
    mov FEND(%r15),%rdi
    ret
G g_false_advance
    addq $32,FEND(%r15)
    ret
G g_true_append_choose
    lea append_add(%rip),%rdx
    lea append_reflect(%rip),%r10
    cmpq $1,(%r12)
    cmove %r10,%rdx
    ret
G g_add_addr
    mov TEND(%r15),%rdi
    ret
G g_add_advance
    addq $32,TEND(%r15)
    ret
G g_reflect_addr
    subq $32,TSTART(%r15)
    mov TSTART(%r15),%rdi
    ret
G g_store_lo
    mov %rax,(%rdi)
    mov %rbx,8(%rdi)
    ret
G g_store_hi
    mov %r8,16(%rdi)
    mov %r9,24(%rdi)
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
# Merge two already-sorted interval streams; no sort or native helper.
G g_merge_init
    mov TSTART(%r15),%rax
    mov %rax,TREAD(%r15)
    ret
G g_merge_select
    lea merge_check(%rip),%rdx
    ret
G g_false_read_flags
    mov FREAD(%r15),%rdi
    cmp FEND(%r15),%rdi
    ret
G g_false_read_choose
    lea merge_both_check(%rip),%rdx
    lea merge_only_true_check(%rip),%r10
    cmovae %r10,%rdx
    ret
G g_true_read_flags
    mov TREAD(%r15),%rsi
    cmp TEND(%r15),%rsi
    ret
G g_merge_both_choose
    lea merge_compare(%rip),%rdx
    lea merge_take_false(%rip),%r10
    cmovae %r10,%rdx
    ret
G g_merge_only_true_choose
    lea merge_take_true(%rip),%rdx
    lea release_check(%rip),%r10
    cmovae %r10,%rdx
    ret
G g_compare_streams
    # Compare false.lo against true.lo (signed 128-bit).
    mov (%rdi),%rax
    mov 8(%rdi),%rbx
    cmp (%rsi),%rax
    sbb 8(%rsi),%rbx
    ret
G g_stream_choose
    lea merge_take_true(%rip),%rdx
    lea merge_take_false(%rip),%r10
    cmovl %r10,%rdx
    ret
G g_take_false
    mov FREAD(%r15),%rdi
    addq $32,FREAD(%r15)
    ret
G g_take_true
    mov TREAD(%r15),%rdi
    addq $32,TREAD(%r15)
    ret
G g_output_empty_flags
    mov OEND(%r15),%rdi
    cmp OSTART(%r15),%rdi
    ret
G g_output_empty_choose
    lea merge_overlap(%rip),%rdx
    lea merge_append(%rip),%r10
    cmove %r10,%rdx
    ret
G g_last_addr
    mov OEND(%r15),%rdi
    sub $32,%rdi
    ret
G g_load_last_hi
    mov 16(%rdi),%r10
    mov 24(%rdi),%r11
    ret
G g_overlap_flags
    # Disjoint iff previous hi+1 < candidate lo.
    cmp %rax,%r10
    mov %r11,%rsi
    sbb %rbx,%rsi
    ret
G g_overlap_choose
    lea merge_extend(%rip),%rdx
    lea merge_append(%rip),%r10
    cmovl %r10,%rdx
    ret
G g_extend_hi
    # max(last.hi, candidate.hi)
    cmp %r8,%r10
    mov %r11,%rsi
    sbb %r9,%rsi
    cmovge %r10,%r8
    cmovge %r11,%r9
    ret
G g_output_addr
    mov OEND(%r15),%rdi
    ret
G g_output_advance
    addq $32,OEND(%r15)
    ret

# Release the previous mapping; the initial interval belongs to the loader.
G g_release_flags
    cmpq $0,MAPLEN(%r15)
    ret
G g_release_choose
    lea release_chain(%rip),%rdx
    lea adopt_chain(%rip),%r10
    cmove %r10,%rdx
    ret
G g_munmap_args
    mov MAP(%r15),%rdi
    mov MAPLEN(%r15),%rsi
    ret
G g_munmap_number
    mov $11,%eax
    ret
G g_release_result
    lea adopt_chain(%rip),%rdx
    lea error_chain(%rip),%r10
    cmovae %r10,%rdx
    ret
G g_adopt_map
    mov NEWMAP(%r15),%rax
    mov %rax,MAP(%r15)
    mov NEWLEN(%r15),%rax
    mov %rax,MAPLEN(%r15)
    ret
G g_adopt_cur
    mov OSTART(%r15),%rax
    mov %rax,CUR(%r15)
    mov OEND(%r15),%rsi
    sub %rax,%rsi
    shr $5,%rsi
    mov %rsi,COUNT(%r15)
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
reserve_chain:    .quad g_size_flags,g_size_choose,g_pivot
mmap_chain:       .quad g_mmap_size,g_mmap_args1,g_mmap_args2,g_mmap_number,g_syscall,g_syscall_flags,g_mmap_choose,g_pivot
mmap_result:      .quad g_map_store,g_partition_size,g_partition_true,g_partition_out,g_reset_index,g_index_select,g_pivot
error_chain:      .quad g_error,g_restore
index_check:      .quad g_index_flags,g_index_choose,g_pivot
false_begin:      .quad g_interval_addr,g_load_lo,g_load_hi,g_load_threshold,g_false_dispatch,g_pivot
# False predicates: < Y becomes >= Y; > Y becomes <= Y.
false_lt:         .quad g_clamp_lo,g_interval_flags,g_false_valid,g_pivot
false_gt:         .quad g_clamp_hi,g_interval_flags,g_false_valid,g_pivot
append_false:     .quad g_false_addr,g_store_lo,g_store_hi,g_false_advance,g_inverse_select,g_pivot
inverse_begin:    .quad g_interval_addr,g_load_lo,g_load_hi,g_load_operand,g_opcode_dispatch,g_pivot
inverse_add:      .quad g_inverse_add_lo,g_inverse_add_hi,g_true_select,g_pivot
inverse_reflect:  .quad g_reflect_hi,g_reflect_lo,g_reflect_swap,g_true_select,g_pivot
true_begin:       .quad g_load_threshold,g_true_dispatch,g_pivot
true_lt:          .quad g_bound_dec,g_clamp_hi,g_interval_flags,g_true_valid,g_pivot
true_gt:          .quad g_bound_inc,g_clamp_lo,g_interval_flags,g_true_valid,g_pivot
true_always:      .quad g_interval_flags,g_true_valid,g_pivot
append_true:      .quad g_true_append_choose,g_pivot
append_add:       .quad g_add_addr,g_store_lo,g_store_hi,g_add_advance,g_interval_next_select,g_pivot
append_reflect:   .quad g_reflect_addr,g_store_lo,g_store_hi,g_interval_next_select,g_pivot
interval_advance: .quad g_interval_step,g_index_select,g_pivot
merge_chain:      .quad g_merge_init,g_merge_select,g_pivot
merge_check:      .quad g_false_read_flags,g_false_read_choose,g_pivot
merge_both_check: .quad g_true_read_flags,g_merge_both_choose,g_pivot
merge_only_true_check: .quad g_true_read_flags,g_merge_only_true_choose,g_pivot
merge_compare:    .quad g_compare_streams,g_stream_choose,g_pivot
merge_take_false: .quad g_take_false,g_load_lo,g_load_hi,g_output_empty_flags,g_output_empty_choose,g_pivot
merge_take_true:  .quad g_take_true,g_load_lo,g_load_hi,g_output_empty_flags,g_output_empty_choose,g_pivot
merge_overlap:    .quad g_last_addr,g_load_last_hi,g_bound_inc,g_overlap_flags,g_overlap_choose,g_pivot
merge_extend:     .quad g_load_last_hi,g_extend_hi,g_store_hi,g_merge_select,g_pivot
merge_append:     .quad g_output_addr,g_store_lo,g_store_hi,g_output_advance,g_merge_select,g_pivot
release_check:    .quad g_release_flags,g_release_choose,g_pivot
release_chain:    .quad g_munmap_args,g_munmap_number,g_syscall,g_syscall_flags,g_release_result,g_pivot
adopt_chain:      .quad g_adopt_map,g_adopt_cur,g_reverse_pc,g_decrement,g_layer_select,g_pivot
count_start:      .quad g_zero_answer,g_reset_index,g_count_select,g_pivot
count_check:      .quad g_index_flags,g_count_choose,g_pivot
count_one:        .quad g_interval_addr,g_load_lo,g_load_hi,g_interval_size,g_accumulate,g_interval_step,g_count_select,g_pivot
halt_chain:       .quad g_restore
false_table:      .quad inverse_begin,false_lt,false_gt
true_table:       .quad true_always,true_lt,true_gt
opcode_table:     .quad inverse_add,inverse_reflect
.section .note.GNU-stack,"",@progbits
