# r8=seed
# r9=seed length
# r10=start (1-based)
# r11=password length
# r12=output, r13=current position, r14=output index
# rbx=search low, rcx=search high, rsi=midpoint

.text
.macro jump_state name
\name\()_end:
    ud2
.endm
.macro branch_state name
    lea branch_false(%rip), %rdi
    movb $0, (%rdi,%r15)
\name\()_end:
    ud2
.endm

part2_offset:
    movabs $100000000000000, %rax
    add %rax, %r10
    jump_state part2_offset

init:
    lea (%r10,%r14), %r13
    jump_state init

check_seed:
    xor %r15d, %r15d
    cmp %r9, %r13
    setbe %r15b
    branch_state check_seed

search_init:
    mov $1, %ebx
    mov %r13, %rcx
    sub %r9, %rcx
    movabs $6074001000, %rax
    cmp %rax, %rcx
    cmova %rax, %rcx
    jump_state search_init

search_check:
    xor %r15d, %r15d
    cmp %rcx, %rbx
    sete %r15b
    branch_state search_check

search_mid:
    mov %rcx, %rsi
    sub %rbx, %rsi
    shr $1, %rsi
    add %rbx, %rsi
    # triangular, using a 128-bit product
    mov %rsi, %rax
    lea 1(%rsi), %rdi
    mul %rdi
    shrd $1, %rdx, %rax
    shr $1, %rdx
    # triangular >= position - seed length
    mov %r13, %rdi
    sub %r9, %rdi
    xor %r15d, %r15d
    cmp %rdi, %rax
    setae %r15b
    test %rdx, %rdx
    setne %al
    or %al, %r15b
    branch_state search_mid

search_low:
    lea 1(%rsi), %rbx
    jump_state search_low

search_high:
    mov %rsi, %rcx
    jump_state search_high

translate:
    # prev = seed length + n*(n-1)/2
    mov %rbx, %rax
    lea -1(%rbx), %rdi
    mul %rdi
    shrd $1, %rdx, %rax
    add %r9, %rax
    # position = 2*n - (position - previous)
    sub %rax, %r13
    lea (%rbx,%rbx), %rax
    sub %r13, %rax
    mov %rax, %r13
    jump_state translate

emit:
    movb -1(%r8,%r13), %al
    movb %al, (%r12,%r14)
    jump_state emit

advance:
    inc %r14
    xor %r15d, %r15d
    cmp %r11, %r14
    sete %r15b
    branch_state advance

halt:
    movb $10, (%r12,%r14)
    lea 1(%r14), %rdx
    mov %r12, %rsi
    mov $1, %edi
    mov $1, %eax
    syscall
    xor %edi, %edi
    cmp %rdx, %rax
    setne %dil
    mov $60, %eax
    syscall
    ud2

.section .rodata
.align 8
# entry, checkpoint
.macro state name, no, yes=0
s_\name:
    .quad \name, \name\()_end, \no, \yes
.endm
.global machine_start
machine_start:
state init, s_check_seed
state check_seed, s_search_init, s_emit
state search_init, s_search_check
state search_check, s_search_mid, s_translate
state search_mid, s_search_low, s_search_high
state search_low, s_search_check
state search_high, s_search_check
state translate, s_check_seed
state emit, s_advance
state advance, s_init, s_halt
s_halt:
    .quad halt, 0, 0, 0
.global machine_part2
machine_part2:
state part2_offset, machine_start

.bss
.align 8
.global branch_false, branch_true
branch_false: .skip 1
branch_true: .skip 1

.section .note.GNU-stack,"",@progbits
