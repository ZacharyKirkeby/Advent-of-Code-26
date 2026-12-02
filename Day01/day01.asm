.att_syntax prefix                  # thats right this is AT&T syntax bitches
.altmacro
.global _start
.equ MAX_ID, 1000000

.section .rodata
    filename: .asciz "input/input.txt"
    error: .ascii "Error\n"

    part1_msg: .ascii "Part 1: "
    part2_msg: .ascii "Part 2: "

    .balign 8

    # okay so the following is a teeeeny tiny bit psychotic but trust the process
    # i am precomputing a shit ton of math in advance to avoid having to do actual computations
    # none of this is executed by the cpu sooooo this counts for my attempt at nearly all xor

    # addition
    add_rows:
    .set a,0
    .rept 512
        .quad add_table + a*512
        .set a,a+1
    .endr

    add_table:
    .set a,0
    .rept 512
        .set b,0
        .rept 256
            .word (a & 255)+b+(a >> 8)
            .set b,b+1
        .endr
        .set a,a+1
    .endr

    # Comparison rows: 1 if lhs > rhs and 0 otherwise.
    # this also is just... alllll the comparisons
    gt_rows:
    .set a,0
    .rept 256
        .quad gt_table+a*256
        .set a,a+1
    .endr

    gt_table:
    .set a,0
    .rept 256
        .set b,0
        .rept 256
            .byte (a>b)&1
            .set b,b+1
        .endr
        .set a,a+1
    .endr

    # Division by ten w remainder in high bytes
    # this is kinda fucky
    div_rows:
    .set a,0
    .rept 10
        .quad div_table+a*512
        .set a,a+1
    .endr

    div_table:
    .set a,0
    .rept 10
        .set b,0
        .rept 256
            .word ((a*256+b)/10) | (((a*256+b)%10)<<8)
            .set b,b+1
        .endr
        .set a,a+1
    .endr

    # one row per bit position
    bit_table:
    .set a,0
    .rept 8
        .set b,0
        .rept 256
            .byte (b>>a)&1
            .set b,b+1
        .endr
        .set a,a+1
    .endr

.section .bss # my vars idk
    .balign 8
    freq: .zero (MAX_ID+1)*8
    byte_in: .zero 1
    .balign 8
    lhs: .zero 8
    rhs: .zero 8
    result: .zero 8
    multiplier: .zero 8
    factor: .zero 8
    product: .zero 8
    out: .zero 32
    mode: .zero 8
    saved_ids: .zero 24
    saved_freq: .zero 24
    return_add64: .zero 8
    return_gt64: .zero 8
    return_mul64: .zero 8
    return_div10: .zero 8
    return_commit: .zero 8

.section .text # all of this exists because i think it would be abusive to myself to write this many xors

# who needs MOV
.macro SET dst,src:vararg
    xor \dst,\dst
    xor \src,\dst
.endm

# i can mov to memory with xor too
.macro STORE loc,src
    SET <%r11>,\loc
    xorq %r11,\loc
    xorq \src,\loc
.endm

# force the zero flag clear, then use the only conditional branch
.macro GO target
    xor %r11d,%r11d
    xor $1,%r11d
    jnz \target
.endm

# who needs jz when we have jnz
.macro BZ target
    jnz .Lnonzero\@
    GO \target
.Lnonzero\@:
.endm

# store the continuation and emit a matching return-dispatch entry
.macro INVOKE target
    SET <%r11>,return_\target
    xorq %r11,return_\target

    SET <%r11d>,$.Lresume\@
    xorq %r11,return_\target

    GO \target

.Lresume\@:

    .pushsection .text.return_\target,"ax",@progbits
        SET <%r11>,return_\target
        xor $.Lresume\@,%r11
        jnz .Ltry_next\@
        GO .Lresume\@
.Ltry_next\@:
    .popsection
.endm

# who needs ret either
.macro RETURN target
    GO dispatch_\target
.endm

# each function gets its own return dispatcher
.pushsection .text.return_add64,"ax",@progbits
dispatch_add64:
.popsection

.pushsection .text.return_gt64,"ax",@progbits
dispatch_gt64:
.popsection

.pushsection .text.return_mul64,"ax",@progbits
dispatch_mul64:
.popsection

.pushsection .text.return_div10,"ax",@progbits
dispatch_div10:
.popsection

.pushsection .text.return_commit,"ax",@progbits
dispatch_commit:
.popsection

# One byte of addition
# r10 will be 0 or 256
.macro ADD_BYTE i
    xor %r8d,%r8d
    xor lhs+\i,%r8b
    xor %r10d,%r8d
    SET <%r9>,add_rows(,%r8,8) # remember the evil horrible table??? its back bitches
    xor %r8d,%r8d
    xor rhs+\i,%r8b
    xor %r10d,%r10d
    xor (%r9,%r8,2),%r10w
    xor %r8d,%r8d
    xor result+\i,%r8b
    xorb %r8b,result+\i
    xorb %r10b,result+\i
    xor %r8d,%r8d
    xor %r10b,%r8b
    xor %r8,%r10
    # r10 is now 0 or 256; no need to normalize it.
.endm

# my add replacement, using the above so we can navigate my table of doom
add64:
    STORE lhs,<%rax>
    STORE rhs,<%rbx>
    xor %r10d,%r10d
    .irp i,0,1,2,3,4,5,6,7
        ADD_BYTE \i
    .endr
    SET <%rax>,result
    RETURN add64

# Compare bytes high to low. Return rax=1 if lhs > rhs, else 0.
.macro GT_BYTE i
    xor %r8d,%r8d
    xor lhs+\i,%r8b
    xor %r9d,%r9d
    xor rhs+\i,%r9b
    SET <%r10>,%r8
    xor %r9,%r10
    BZ .Lequal\@
    SET <%r10>,gt_rows(,%r8,8)
    xor %eax,%eax
    xor (%r10,%r9,1),%al
    RETURN gt64
.Lequal\@:
.endm

# 64 bits of comparison, in, believe it or not, XOR!
gt64:
    STORE lhs,<%rax>
    STORE rhs,<%rbx>
    .irp i,7,6,5,4,3,2,1,0
        GT_BYTE \i
    .endr
    xor %eax,%eax
    RETURN gt64

# Multiply by processing the 20 low bits of the multiplier.
# MAX_ID < 2^20, so every final multiplier fits.
# i cant pass a calc class but i can write this, go figure
.macro MUL_BIT i
    xor %r8d,%r8d
    xor multiplier+(\i/8),%r8b
    xor %r9d,%r9d
    xor bit_table+(\i%8)*256(%r8),%r9b
    BZ .Lskip\@
    SET <%rax>,product
    SET <%rbx>,factor
    INVOKE add64
    STORE product,<%rax>
.Lskip\@:
    SET <%rax>,factor
    SET <%rbx>,%rax
    INVOKE add64
    STORE factor,<%rax>
.endm

# full multilication
mul64:
    STORE multiplier,<%rbx>
    STORE factor,<%rax>
    SET <%r11>,product
    xorq %r11,product
    .set bit,0
    .rept 20
        MUL_BIT %bit
        .set bit,bit+1
    .endr
    SET <%rax>,product
    RETURN mul64

# Divide by 10, high byte first. rax=quotient, rdx=remainder.
# is the same stylr as the rest
.macro DIV_BYTE i
    SET <%r9>,div_rows(,%r10,8)
    xor %r8d,%r8d
    xor lhs+\i,%r8b
    xor %r10d,%r10d
    xor (%r9,%r8,2),%r10w
    xor %r8d,%r8d
    xor result+\i,%r8b
    xorb %r8b,result+\i
    xorb %r10b,result+\i
    STORE rhs,<%r10>
    xor %r10d,%r10d
    xor rhs+1,%r10b
.endm

# division via 10
div10:
    STORE lhs,<%rax>
    xor %r10d,%r10d
    .irp i,7,6,5,4,3,2,1,0
        DIV_BYTE \i
    .endr
    SET <%rax>,result
    SET <%rdx>,%r10
    RETURN div10

# wow omg yippee we are running the program finally
_start:
    SET <%eax>,$2
    SET <%edi>,$filename
    xor %esi,%esi
    xor %edx,%edx
    syscall

    # check the high byte instead of using the sign flag
    STORE lhs,<%rax>
    xor %r8d,%r8d
    xor lhs+7,%r8b
    jnz fail

    SET <%r12>,%rax
    xor %r13d,%r13d
    xor %r14d,%r14d
read_byte:
    xor %eax,%eax
    SET <%rdi>,%r12
    SET <%esi>,$byte_in
    SET <%edx>,$1
    syscall

    STORE lhs,<%rax>
    xor %r8d,%r8d
    xor lhs+7,%r8b
    jnz fail

    xor $0,%rax
    BZ eof
    xor %eax,%eax
    xor byte_in,%al
    xor $10,%al
    BZ newline
    xor $7,%al
    BZ read_byte
    xor $0x3d,%al
    SET <%r15>,%rax
    SET <%r14d>,$1

    # ID*10 via doubling: 2x, 4x, 8x, then 8x+2x.
    SET <%rax>,%r13
    SET <%rbx>,%r13
    INVOKE add64
    SET <%r13>,%rax
    SET <%rbx>,%rax
    INVOKE add64
    SET <%rbx>,%rax
    INVOKE add64
    SET <%rbx>,%r13
    INVOKE add64
    SET <%rbx>,%r15
    INVOKE add64
    SET <%r13>,%rax
    SET <%ebx>,$MAX_ID
    INVOKE gt64
    xor $0,%rax
    jnz fail
    GO read_byte
newline:
    INVOKE commit
    GO read_byte
eof:
    INVOKE commit
    SET <%eax>,$3
    SET <%rdi>,%r12
    syscall
solve:
    SET <%r14d>,$3
    SET <%r15d>,$1
pass:
    xor %r13d,%r13d
    xor %ebp,%ebp
    xor %r12d,%r12d
    xorq $0,mode
    BZ scan
    SET <%r13>,$-1
scan:
    SET <%rax>,freq(,%r12,8)
    BZ next
    xorq $0,mode
    jnz scan_smallest
scan_largest:
    SET <%rbx>,%r13
    INVOKE gt64
    GO scan_check
scan_smallest:
    SET <%rbx>,%rax
    SET <%rax>,%r13
    INVOKE gt64
scan_check:
    xor $0,%rax
    BZ next
    SET <%r13>,freq(,%r12,8)
    SET <%rbp>,%r12
next:
    SET <%rax>,%r12
    SET <%ebx>,$1
    INVOKE add64
    SET <%r12>,%rax
    xor $MAX_ID+1,%rax
    jnz scan
    xorq $0,mode
    jnz check_smallest
check_largest:
    xor $0,%r13
    BZ fail
    GO save_frequency
check_smallest:
    xor $-1,%r13
    BZ fail
    xor $-1,%r13
    GO selected
save_frequency:
    xorq %rbp,saved_ids-8(,%r14,8)
    xorq %r13,saved_freq-8(,%r14,8)
selected:
    xorq %r13,freq(,%rbp,8)
    SET <%rax>,%r15
    SET <%rbx>,%rbp
    INVOKE mul64
    SET <%r15>,%rax
    xor $1,%r14
    BZ print
    xor $2,%r14
    BZ pass_two
    GO pass
pass_two:
    xor $2,%r14
    GO pass
print:
    xorq $0,mode
    jnz print_part2
    SET <%esi>,$part1_msg
    GO print_label
print_part2:
    SET <%esi>,$part2_msg
print_label:
    SET <%eax>,$1
    SET <%edi>,$1
    SET <%edx>,$8
    syscall

    # gotta clear this shit before printing again
    .irp i,0,8,16,24
        SET <%r11>,out+\i
        xorq %r11,out+\i
    .endr

    SET <%rax>,%r15
    SET <%r12d>,$30
    xorb $10,out+31
    SET <%r13d>,$1
print_digit:
    INVOKE div10
    xor $0x30,%dl
    xorb %dl,out(%r12)
    SET <%r15>,%rax
    SET <%rax>,%r12
    SET <%rbx>,$-1
    INVOKE add64
    SET <%r12>,%rax
    SET <%rax>,%r13
    SET <%ebx>,$1
    INVOKE add64
    SET <%r13>,%rax
    SET <%rax>,%r15
    xor $0,%rax
    jnz print_digit

    # Compute out + index + 1 using add64.
    SET <%rax>,%r12
    SET <%ebx>,$out+1
    INVOKE add64
    SET <%rsi>,%rax
    SET <%rdx>,%r13
    SET <%eax>,$1
    SET <%edi>,$1
    syscall

    # are we actually done or is there more suffering
    xorq $0,mode
    jnz finish

    # restore the frequencies we nuked during part 1
    .irp i,0,8,16
        SET <%rax>,saved_ids+\i
        SET <%rbx>,saved_freq+\i
        xorq %rbx,freq(,%rax,8)
    .endr
    xorq $1,mode
    GO solve
finish:
    SET <%eax>,$60
    xor %edi,%edi
    syscall
commit:
    xor $0,%r14
    BZ commit_done
    SET <%rax>,freq(,%r13,8)
    SET <%ebx>,$1
    INVOKE add64
    SET <%r11>,freq(,%r13,8)
    xorq %r11,freq(,%r13,8)
    xorq %rax,freq(,%r13,8)
    xor %r13d,%r13d
    xor %r14d,%r14d
commit_done:
    RETURN commit
fail:
    SET <%eax>,$1
    SET <%edi>,$2
    SET <%esi>,$error
    SET <%edx>,$6
    syscall
    SET <%eax>,$60
    SET <%edi>,$1
    syscall

# if we somehow reach the end of a return dispatcher
# without finding a matching address then something is very wrong
.pushsection .text.return_add64,"ax",@progbits
    GO fail
.popsection

.pushsection .text.return_gt64,"ax",@progbits
    GO fail
.popsection

.pushsection .text.return_mul64,"ax",@progbits
    GO fail
.popsection

.pushsection .text.return_div10,"ax",@progbits
    GO fail
.popsection

.pushsection .text.return_commit,"ax",@progbits
    GO fail
.popsection

.section .note.GNU-stack,"",@progbits
