//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2014 - 2025 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
//===----------------------------------------------------------------------===//
// An enumerated collection is a collection since iOS 26. Module Swift (module-abi-name); build_compat.py takes the SDK's out of its sight.
// Changed for Encore Lite: how the base is read.

extension EnumeratedSequence: Collection where Base: Collection {
  @frozen
  public struct Index {
    public let base: Base.Index

    @usableFromInline
    let _offset: Int

    init(base: Base.Index, offset: Int) {
      self.base = base
      self._offset = offset
    }
  }

  public var startIndex: Index {
    Index(base: encoreBase.startIndex, offset: 0)
  }

  public var endIndex: Index {
    Index(base: encoreBase.endIndex, offset: 0)
  }

  public var count: Int {
    encoreBase.count
  }

  public var isEmpty: Bool {
    encoreBase.isEmpty
  }

  // The one stored property of the system's type.
  private var encoreBase: Base { unsafeBitCast(self, to: Base.self) }

  func _offset(of index: Index) -> Int {
    index.base == encoreBase.endIndex ? encoreBase.count : index._offset
  }

  public func distance(from start: Index, to end: Index) -> Int {
    if start.base == encoreBase.endIndex || end.base == encoreBase.endIndex {
      return encoreBase.distance(from: start.base, to: end.base)
    } else {
      return end._offset - start._offset
    }
  }

  public func index(after index: Index) -> Index {
    Index(base: encoreBase.index(after: index.base), offset: index._offset + 1)
  }

  public func index(_ i: Index, offsetBy distance: Int) -> Index {
    let index = encoreBase.index(i.base, offsetBy: distance)
    let offset = distance >= 0 ? i._offset : _offset(of: i)
    return Index(base: index, offset: offset + distance)
  }

  public func index(
    _ i: Index,
    offsetBy distance: Int,
    limitedBy limit: Index
  ) -> Index? {
    guard let index = encoreBase.index(
      i.base,
      offsetBy: distance,
      limitedBy: limit.base
    ) else {
      return nil
    }

    let offset = distance >= 0 ? i._offset : _offset(of: i)
    return Index(base: index, offset: offset + distance)
  }

  public subscript(_ position: Index) -> Element {
    precondition(
      encoreBase.startIndex <= position.base && position.base < encoreBase.endIndex,
      "Index out of bounds"
    )

    return (position._offset, encoreBase[position.base])
  }
}

extension EnumeratedSequence.Index: Comparable {
  public static func ==(lhs: Self, rhs: Self) -> Bool {
    lhs.base == rhs.base
  }

  public static func <(lhs: Self, rhs: Self) -> Bool {
    lhs.base < rhs.base
  }
}

extension EnumeratedSequence: BidirectionalCollection where Base: RandomAccessCollection {
  public func index(before index: Index) -> Index {
    Index(base: encoreBase.index(before: index.base), offset: _offset(of: index) - 1)
  }
}

extension EnumeratedSequence: RandomAccessCollection where Base: RandomAccessCollection {}
