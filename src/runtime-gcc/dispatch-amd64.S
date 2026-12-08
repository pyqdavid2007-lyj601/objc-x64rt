// SPDX-License-Identifier: MIT-0
.text
.p2align 4
.globl __objc_imp_trampolines
.hidden __objc_imp_trampolines
__objc_imp_trampolines:
.set slot, 0
.rept 256
    mov $slot, %r11d
    jmp .Lblock_invoke
    .p2align 4
    .set slot, slot+1
.endr
.Lblock_invoke:
    lea __objc_imp_blocks(%rip), %r10
    mov (%r10,%r11,8), %r11
    testl $0x20000000, 8(%r11)
    jnz .Lblock_stret
    mov %rdi, %rsi
    mov %r11, %rdi
    jmp *16(%r11)
.Lblock_stret:
    mov %rsi, %rdx
    mov %r11, %rsi
    jmp *16(%r11)

// Save the SysV argument registers, leaving stack arguments at their original
// addresses. The resolver changes only the receiver and supplies the tail call.
.globl __objc_forward_target
.hidden __objc_forward_target
.type __objc_forward_target,@function
__objc_forward_target:
.cfi_startproc
    sub $184, %rsp
    .cfi_adjust_cfa_offset 184
    mov %rdi, 0(%rsp)
    mov %rsi, 8(%rsp)
    mov %rdx, 16(%rsp)
    mov %rcx, 24(%rsp)
    mov %r8, 32(%rsp)
    mov %r9, 40(%rsp)
    mov %rax, 48(%rsp)
    movups %xmm0, 56(%rsp)
    movups %xmm1, 72(%rsp)
    movups %xmm2, 88(%rsp)
    movups %xmm3, 104(%rsp)
    movups %xmm4, 120(%rsp)
    movups %xmm5, 136(%rsp)
    movups %xmm6, 152(%rsp)
    movups %xmm7, 168(%rsp)
    mov %rsp, %rdi
    call __objc_forward_lookup
    mov %rax, %r11
    movups 56(%rsp), %xmm0
    movups 72(%rsp), %xmm1
    movups 88(%rsp), %xmm2
    movups 104(%rsp), %xmm3
    movups 120(%rsp), %xmm4
    movups 136(%rsp), %xmm5
    movups 152(%rsp), %xmm6
    movups 168(%rsp), %xmm7
    mov 48(%rsp), %rax
    mov 40(%rsp), %r9
    mov 32(%rsp), %r8
    mov 24(%rsp), %rcx
    mov 16(%rsp), %rdx
    mov 8(%rsp), %rsi
    mov 0(%rsp), %rdi
    add $184, %rsp
    .cfi_adjust_cfa_offset -184
    jmp *%r11
.cfi_endproc
.size __objc_forward_target,.-__objc_forward_target
.section .note.GNU-stack,"",@progbits
