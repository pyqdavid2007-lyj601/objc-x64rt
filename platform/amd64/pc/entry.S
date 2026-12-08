// SPDX-License-Identifier: MIT-0
.section .boot,"ax"
.align 4
header:
    .long 0x1badb002, 0x10003, -(0x1badb002 + 0x10003)
    .long header, header, 0, bss_end, start32  /* load the entire flat file */
.code32
.global start32
start32:
    cli
    cld
    movl $pages, %edi
    xorl %eax, %eax
    movl $3072, %ecx
    rep stosl
    movl $(pages + 4096 + 3), pages
    movl $(pages + 8192 + 3), pages+4096
    movl $pages+8192, %edi
    movl $0x83, %eax
    movl $16, %ecx
1:  stosl
    addl $4, %edi
    addl $0x200000, %eax
    loop 1b
    movl %cr4, %eax
    orl $0x620, %eax
    movl %eax, %cr4
    movl $pages, %eax
    movl %eax, %cr3
    movl $0xc0000080, %ecx
    rdmsr
    orl $0x100, %eax
    wrmsr
    lgdt gdtr
    movl %cr0, %eax
    andl $~4, %eax
    orl $0x80000003, %eax
    movl %eax, %cr0
    ljmp $8, $start64
.code64
start64:
    movw $16, %ax
    movw %ax, %ds
    movw %ax, %es
    movw %ax, %ss
    leaq stack_top(%rip), %rsp
    call amd64_start
1:  hlt
    jmp 1b
.align 8
gdt:
    .quad 0, 0x00af9a000000ffff, 0x00cf92000000ffff
gdtr:
    .word 23
    .long gdt
.section .bss
.balign 4096
pages: .skip 12288
.balign 16
    .skip 131072
stack_top:
