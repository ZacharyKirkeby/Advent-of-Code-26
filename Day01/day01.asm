.att_syntax prefix                  # thats right this is AT&T syntax bitches
.altmacro
.global _start
.equ MAX_ID, 1000000

.section .rodata
    filename: .asciz "input/input.txt"   # replace with full input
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
            .word (a & 255) + b + (a >> 8)
            .set b, b + 1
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
            .byte (a > b) &1
            .set b, b + 1
        .endr
        .set a,a+1
    .endr

    # Division by ten w remainder in high bytes
    # this is kinda fucky
    div_rows:
    .set a,0
    .rept 10
        .quad div_table + a * 512
        .set a,a+1
    .endr

    div_table:
    .set a,0
    .rept 10
        .set b,0
        .rept 256
            .word ((a*256+b)/10) | (((a*256+b)%10)<<8) # okay so basically i take the previous remainder and combine it with the current byte, then get the quotient, then find the remainder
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

# One byte of addition
# r10 will be 0 or 1
.macro ADD_BYTE i
    SET <%r8d>,$0
    xor lhs+\i,%r8b
    xor $0,%r10
    jz .Lno_carry\@
    xor $256,%r8d
.Lno_carry\@:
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
    # r10 is now 0 or 256# normalize it using a branch.
    jz .Lcarry_done\@
    xor $257,%r10
.Lcarry_done\@:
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
    ret

# Compare bytes high to low. Should return rax=1 : lhs > rhs ? 0
.macro GT_BYTE i
    xor %r8d,%r8d
    xor lhs+\i,%r8b
    xor %r9d,%r9d
    xor rhs+\i,%r9b
    SET <%r10>,%r8
    xor %r9,%r10
    jz .Lequal\@
    SET <%r10>,gt_rows(,%r8,8)
    xor %eax,%eax
    xor (%r10,%r9,1),%al
    ret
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
    ret

# Multiply by processing the 20 low bits of the multiplier.
# MAX_ID < 2^20, so every final multiplier fits.
# i cant pass a calc class but i can write this, go figure
.macro MUL_BIT i
    xor %r8d,%r8d
    xor multiplier+(\i/8),%r8b
    xor %r9d,%r9d
    xor bit_table+(\i%8)*256(%r8),%r9b
    jz .Lskip\@
    SET <%rax>,product
    SET <%rbx>,factor
    call add64
    STORE product,<%rax>
.Lskip\@:
    SET <%rax>,factor
    SET <%rbx>,%rax
    call add64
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
    ret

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
    ret

# wow omg yippee we are running the program finally
_start:
    SET <%eax>,$2
    SET <%edi>,$filename
    xor %esi,%esi
    xor %edx,%edx
    syscall
    xor $0,%rax
    js fail
    SET <%r12>,%rax
    xor %r13d,%r13d
    xor %r14d,%r14d
read_byte:
    xor %eax,%eax
    SET <%rdi>,%r12
    SET <%esi>,$byte_in
    SET <%edx>,$1
    syscall
    xor $0,%rax
    jns read_ok
    jmp fail
read_ok:
    jz eof
    xor %eax,%eax
    xor byte_in,%al
    xor $10,%al
    jz newline
    xor $7,%al
    jz read_byte
    xor $0x3d,%al
    SET <%r15>,%rax
    SET <%r14d>,$1
    SET <%rax>,%r13
    SET <%rbx>,%r13
    call add64
    SET <%r13>,%rax
    SET <%rbx>,%rax
    call add64
    SET <%rbx>,%rax
    call add64
    SET <%rbx>,%r13
    call add64
    SET <%rbx>,%r15
    call add64
    SET <%r13>,%rax
    SET <%ebx>,$MAX_ID
    call gt64
    xor $0,%rax
    jnz fail
    jmp read_byte
newline:
    call commit
    jmp read_byte
eof:
    call commit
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
    jz scan
    SET <%r13>,$-1
scan:
    SET <%rax>,freq(,%r12,8)
    jz next
    xorq $0,mode
    jnz scan_smallest
scan_largest:
    SET <%rbx>,%r13
    call gt64
    jmp scan_check
scan_smallest:
    SET <%rbx>,%rax
    SET <%rax>,%r13
    call gt64
scan_check:
    xor $0,%rax
    jz next
    SET <%r13>,freq(,%r12,8)
    SET <%rbp>,%r12
next:
    SET <%rax>,%r12
    SET <%ebx>,$1
    call add64
    SET <%r12>,%rax
    xor $MAX_ID+1,%rax
    jnz scan
    xorq $0,mode
    jnz check_smallest
check_largest:
    xor $0,%r13
    jz fail
    jmp save_frequency
check_smallest:
    xor $-1,%r13
    jz fail
    xor $-1,%r13
    jmp selected
save_frequency:
    xorq %rbp,saved_ids-8(,%r14,8)
    xorq %r13,saved_freq-8(,%r14,8)
selected:
    xorq %r13,freq(,%rbp,8)
    SET <%rax>,%r15
    SET <%rbx>,%rbp
    call mul64
    SET <%r15>,%rax
    xor $1,%r14
    jz print
    xor $2,%r14
    jz pass_two
    jmp pass
pass_two:
    xor $2,%r14
    jmp pass
print: # figure out which part we're printing
    xorq $0,mode
    jnz print_part2
    SET <%esi>,$part1_msg
    jmp print_label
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
    call div10
    xor $0x30,%dl
    xorb %dl,out(%r12)
    SET <%r15>,%rax
    SET <%rax>,%r12
    SET <%rbx>,$-1
    call add64
    SET <%r12>,%rax
    SET <%rax>,%r13
    SET <%ebx>,$1
    call add64
    SET <%r13>,%rax
    SET <%rax>,%r15
    xor $0,%rax
    jnz print_digit
    SET <%rax>,%r12
    SET <%ebx>,$out+1
    call add64
    SET <%rsi>,%rax
    SET <%rdx>,%r13
    SET <%eax>,$1
    SET <%edi>,$1
    syscall
    xorq $0,mode
    jnz finish
    .irp i,0,8,16 # restore the frequencies we nuked during part 1
        SET <%rax>,saved_ids+\i
        SET <%rbx>,saved_freq+\i
        xorq %rbx,freq(,%rax,8)
    .endr
    xorq $1,mode
    jmp solve
finish:
    SET <%eax>,$60
    xor %edi,%edi
    syscall
commit:
    xor $0,%r14
    jz commit_done
    SET <%rax>,freq(,%r13,8)
    SET <%ebx>,$1
    call add64
    SET <%r11>,freq(,%r13,8)
    xorq %r11,freq(,%r13,8)
    xorq %rax,freq(,%r13,8)
    xor %r13d,%r13d
    xor %r14d,%r14d
commit_done:
    ret
fail:
    SET <%eax>,$1
    SET <%edi>,$2
    SET <%esi>,$error
    SET <%edx>,$6
    syscall
    SET <%eax>,$60
    SET <%edi>,$1
    syscall
.section .note.GNU-stack,"",@progbits
