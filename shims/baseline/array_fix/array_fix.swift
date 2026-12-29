extension Array where Element == AnyObject {
  @_silgen_name("$sSa034_makeUniqueAndReserveCapacityIfNotB0yyFyXl_Ts5")
  public mutating func _enc_makeUniqueAndReserveCapacityIfNotUnique() {
    reserveCapacity(count + 1)
  }

  @_silgen_name("$sSa16_createNewBuffer14bufferIsUnique15minimumCapacity13growForAppendySb_SiSbtFyXl_Ts5")
  public mutating func _enc_createNewBuffer(bufferIsUnique: Bool, minimumCapacity: Int, growForAppend: Bool) {
    reserveCapacity(minimumCapacity)
  }

  @_silgen_name("$sSa37_appendElementAssumeUniqueAndCapacity_03newB0ySi_xntFyXl_Ts5")
  public mutating func _enc_appendElementAssumeUniqueAndCapacity(_ index: Int, newElement: consuming AnyObject) {
    append(newElement)
  }
}

extension ContiguousArray where Element == AnyObject {
  @_silgen_name("$ss15ContiguousArrayV034_makeUniqueAndReserveCapacityIfNotD0yyFyXl_Ts5")
  public mutating func _enc_makeUniqueAndReserveCapacityIfNotUnique() {
    reserveCapacity(count + 1)
  }

  @_silgen_name("$ss15ContiguousArrayV15reserveCapacityyySiFyXl_Ts5")
  public mutating func _enc_reserveCapacity(_ minimumCapacity: Int) {
    reserveCapacity(minimumCapacity)
  }

  @_silgen_name("$ss15ContiguousArrayV36_reserveCapacityAssumingUniqueBuffer8oldCountySi_tFyXl_Ts5")
  public mutating func _enc_reserveCapacityAssumingUniqueBuffer(oldCount: Int) {
    reserveCapacity(oldCount + 1)
  }

  @_silgen_name("$ss15ContiguousArrayV37_appendElementAssumeUniqueAndCapacity_03newD0ySi_xntFyXl_Ts5")
  public mutating func _enc_appendElementAssumeUniqueAndCapacity(_ index: Int, newElement: consuming AnyObject) {
    append(newElement)
  }

  @_silgen_name("$ss15ContiguousArrayV12_endMutationyyFyXl_Ts5")
  public mutating func _enc_endMutation() {
  }
}
