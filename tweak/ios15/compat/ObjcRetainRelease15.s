// iOS 16+ ObjC ARM64 寄存器特化版 retain/release 桩函数及 objc_claimAutoreleasedReturnValue。
// iOS 15.6.1 libobjc.A.dylib 缺少这些入口，高版本 Xcode 编译的 App 会在启动或首次 ARC 调用时崩溃。
.text
.macro objc_rr_entry function, register
.p2align 2
.globl _\function\()_x\register
_\function\()_x\register\():
    mov x0, x\register
    b _\function
.endm
.irp function, objc_retain, objc_release
.irp register, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28
    objc_rr_entry \function, \register
.endr
.endr

.p2align 2
.globl _objc_claimAutoreleasedReturnValue
_objc_claimAutoreleasedReturnValue:
    b _objc_retainAutoreleasedReturnValue
