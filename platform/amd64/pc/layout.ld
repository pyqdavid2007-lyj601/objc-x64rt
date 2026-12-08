/* SPDX-License-Identifier: MIT-0 */
ENTRY(start32)
SECTIONS {
    . = 1M;
    .boot : { KEEP(*(.boot)) }
    .text : { *(.text .text.*) }
    .rodata : { *(.rodata .rodata.*) }
    .gcc_except_table : { *(.gcc_except_table .gcc_except_table.*) }
    .eh_frame_hdr : { __eh_frame_hdr_start = .; *(.eh_frame_hdr) __eh_frame_hdr_end = .; }
    .eh_frame : ALIGN(8) { __eh_frame_start = .; KEEP(*(.eh_frame)) __eh_frame_end = .; }
    .data : { *(.data .data.*) }
    .init_array : ALIGN(8) {
        ctors_start = .;
        KEEP(*(SORT_BY_INIT_PRIORITY(.init_array.*)))
        KEEP(*(.init_array))
        ctors_end = .;
    }
    .bss : { *(.bss .bss.*) *(COMMON) }
    PROVIDE(amd64_heap_size = 8M);
    .heap (NOLOAD) : ALIGN(16) {
        __heap_start = .;
        . += amd64_heap_size;
        __heap_end = .;
    }
    bss_end = .;
    PROVIDE(amd64_application_main = DEFINED(main) ? main :
            (DEFINED(_Z4mainv) ? _Z4mainv : _Z4mainiPPc));
    ASSERT(bss_end < 32M, "Image exceeds the identity mapping")
    /DISCARD/ : { *(.comment .note*) }
}
