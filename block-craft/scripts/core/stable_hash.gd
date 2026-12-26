class_name StableHash
extends RefCounted
## FNV-1a, 32 bit. Unlike Godot's hash(), this can never change between engine
## versions, so seeds made with it always give the same pieces and levels.

const OFFSET := 0x811C9DC5
const PRIME := 0x01000193
const MASK := 0xFFFFFFFF


## Mixes whole numbers into one seed. Order matters.
static func of_ints(values: Array[int]) -> int:
	var result := OFFSET
	for value: int in values:
		for i in 8:
			result = ((result ^ ((value >> (i * 8)) & 0xFF)) * PRIME) & MASK
	return result
