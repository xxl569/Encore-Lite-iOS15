// iOS 16+ Swift Array / ContiguousArray / _ArrayBuffer 针对 AnyObject 的预特化入口。
// 所有实现通过 @inline(never) 泛型中转到 iOS 15 libswiftCore 原生泛型实现，避免递归调用自身。

@inline(never)
private func _encoreArrayReserve<T>(_ a: inout [T], _ n: Int) {
    a.reserveCapacity(n)
}

@inline(never)
private func _encoreArrayAppend<T>(_ a: inout [T], _ x: T) {
    a.append(x)
}

@inline(never)
private func _encoreArrayUnique<T>(_ a: inout [T]) {
    if !a.isEmpty {
        let first = a[0]
        a[0] = first
    } else {
        a.reserveCapacity(1)
    }
}

@inline(never)
private func _encoreContiguousReserve<T>(_ a: inout ContiguousArray<T>, _ n: Int) {
    a.reserveCapacity(n)
}

@inline(never)
private func _encoreContiguousAppend<T>(_ a: inout ContiguousArray<T>, _ x: T) {
    a.append(x)
}

@inline(never)
private func _encoreContiguousUnique<T>(_ a: inout ContiguousArray<T>) {
    if !a.isEmpty {
        let first = a[0]
        a[0] = first
    } else {
        a.reserveCapacity(1)
    }
}

@inline(never)
private func _encoreArrayGet<T>(_ a: [T], _ i: Int) -> T {
    a[i]
}

extension Array where Element == AnyObject {
    @_silgen_name("$sSa034_makeUniqueAndReserveCapacityIfNotB0yyFyXl_Ts5")
    public mutating func _encore15MakeUnique() {
        _encoreArrayUnique(&self)
    }

    @_silgen_name("$sSa16_createNewBuffer14bufferIsUnique15minimumCapacity13growForAppendySb_SiSbtFyXl_Ts5")
    public mutating func _encore15CreateNewBuffer(bufferIsUnique: Bool, minimumCapacity: Int, growForAppend: Bool) {
        var req = minimumCapacity
        if growForAppend && minimumCapacity > capacity && capacity < Int.max / 2 {
            req = Swift.max(minimumCapacity, capacity * 2)
        }
        if !bufferIsUnique { _encoreArrayUnique(&self) }
        if req > capacity {
            _encoreArrayReserve(&self, req)
        }
    }

    @_silgen_name("$sSa37_appendElementAssumeUniqueAndCapacity_03newB0ySi_xntFyXl_Ts5")
    public mutating func _encore15AppendAssumeUnique(_ oldCount: Int, newElement: __owned AnyObject) {
        _encoreArrayAppend(&self, newElement)
    }

    @_silgen_name("$ss12_ArrayBufferV19_getElementSlowPathyyXlSiFyXl_Ts5")
    public func _encore15GetElementSlowPath(_ index: Int) -> AnyObject {
        _encoreArrayGet(self, index)
    }
}

extension ContiguousArray where Element == AnyObject {
    @_silgen_name("$ss15ContiguousArrayV034_makeUniqueAndReserveCapacityIfNotD0yyFyXl_Ts5")
    public mutating func _encore15MakeUnique() {
        _encoreContiguousUnique(&self)
    }

    @_silgen_name("$ss15ContiguousArrayV12_endMutationyyFyXl_Ts5")
    public mutating func _encore15EndMutation() {
        // 内部 COW 优化提示，无副作用空实现完全安全
    }

    @_silgen_name("$ss15ContiguousArrayV15reserveCapacityyySiFyXl_Ts5")
    public mutating func _encore15ReserveCapacity(_ minimumCapacity: Int) {
        _encoreContiguousReserve(&self, minimumCapacity)
    }

    @_silgen_name("$ss15ContiguousArrayV36_reserveCapacityAssumingUniqueBuffer8oldCountySi_tFyXl_Ts5")
    public mutating func _encore15ReserveAssumingUnique(oldCount: Int) {
        let minCap = oldCount + 1
        guard minCap > capacity else { return }
        let req = capacity < Int.max / 2 ? Swift.max(minCap, capacity * 2) : minCap
        _encoreContiguousReserve(&self, req)
    }

    @_silgen_name("$ss15ContiguousArrayV37_appendElementAssumeUniqueAndCapacity_03newD0ySi_xntFyXl_Ts5")
    public mutating func _encore15AppendAssumeUnique(_ oldCount: Int, newElement: __owned AnyObject) {
        _encoreContiguousAppend(&self, newElement)
    }
}
