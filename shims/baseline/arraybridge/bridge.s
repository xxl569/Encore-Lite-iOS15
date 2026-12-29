.text
.p2align 2
.globl _$sSa10FoundationE19_bridgeToObjectiveCSo7NSArrayCyF
_$sSa10FoundationE19_bridgeToObjectiveCSo7NSArrayCyF:
    cbz x0, Lenc_orig_bridge
    lsr x16, x0, #62
    cbnz x16, Lenc_orig_bridge
    ldr x16, [x0]
    adrp x17, _$ss20__StaticArrayStorageCN@GOTPAGE
    ldr x17, [x17, _$ss20__StaticArrayStorageCN@GOTPAGEOFF]
    cmp x16, x17
    b.ne Lenc_orig_bridge
    stp x29, x30, [sp, #-0x20]!
    stp x19, x20, [sp, #0x10]
    mov x19, x1
    bl _encore_make_dynamic_array
    mov x1, x19
    ldp x19, x20, [sp, #0x10]
    ldp x29, x30, [sp], #0x20
Lenc_orig_bridge:
    adrp x16, _g_encore_orig_bridge@GOTPAGE
    ldr x16, [x16, _g_encore_orig_bridge@GOTPAGEOFF]
    ldr x16, [x16]
    br x16
