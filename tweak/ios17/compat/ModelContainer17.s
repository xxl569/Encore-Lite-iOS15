// ModelContainer.init(for: Schema, configurations:), for who made the object already. Ours in SwiftData17.swift is an extension's, which
// only has the function that makes one (fC). Of the class itself iOS 18 has both, and some apps call this one. The object they made has
// no contents yet and cannot be released: it is left behind, some hundred bytes for each container.
.text
.p2align 2
.globl _$s9SwiftData14ModelContainerC3for14configurationsAcA6SchemaC_SayAA0B18StoreConfiguration_pGtKcfc
_$s9SwiftData14ModelContainerC3for14configurationsAcA6SchemaC_SayAA0B18StoreConfiguration_pGtKcfc:
    stp x20, x19, [sp, #-48]!
    stp x0, x1, [sp, #16]
    stp x29, x30, [sp, #32]
    add x29, sp, #32
    mov x0, #0
    bl _$s9SwiftData14ModelContainerCMa
    mov x20, x0
    ldp x0, x1, [sp, #16]
    bl _$s9SwiftData14ModelContainerCAAE3for14configurationsAcA6SchemaC_SayAA0B18StoreConfiguration_pGtKcfC
    ldp x29, x30, [sp, #32]
    ldp x20, x19, [sp], #48
    ret
.subsections_via_symbols
