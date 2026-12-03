.att_syntax prefix
.text
.global probe_square, probe_begin, probe_end, probe_failed
.type probe_square, @function

probe_square:
probe_begin:
    movb (%rdi), %al
    movb (%rsi), %al
    movb (%rdx), %al
    movb (%rcx), %al

probe_end:
    mov $1, %eax
    ret

# the signal handler goes here on failure
probe_failed:
    xor %eax, %eax
    ret

.size probe_square, .-probe_square
.section .note.GNU-stack,"",@progbits
