class_name GenRng
extends RefCounted

# ============================================================
#	Deterministic hashing for world generation
# ============================================================
#	Every number here is computed in 32-bit lanes inside GDScript's 64-bit int,
#	and every multiply is split so it can never overflow. Signed 64-bit
#	overflow is undefined in C++ (which runs GDScript), so a hash that relied
#	on wrap-around could differ between compilers or CPUs. These cannot.
#
#	Rules (WORLDGEN_PIPELINE.md section 5):
#	  - pass_seed(world_seed, "caves") gives each pass its own stream, so
#	    adding, removing or reordering one pass never changes another's dice.
#	  - Position randomness uses hash3(x, z, seed), never RNG state.
#	  - No randf()/randi() anywhere in world generation.
# ============================================================

const MASK32 := 0xFFFFFFFF
const MASK62 := 0x3FFFFFFFFFFFFFFF

# FNV-1a 32-bit constants. Two different offset bases give two independent
# lanes, which together make a 62-bit value.
const FNV_PRIME := 16777619
const FNV_BASIS_A := 2166136261
const FNV_BASIS_B := 3735928559


# a * b mod 2^32, with a and b already in 0..2^32-1. Split into 16-bit halves so
# no intermediate goes past 2^48.
static func mul32(a: int, b: int) -> int:
	var lo := a * (b & 0xFFFF)
	var hi := ((a * (b >> 16)) & 0xFFFF) << 16
	return (lo + hi) & MASK32


# murmur3's 32-bit finalizer: every input bit flips about half the output bits.
static func fmix32(h: int) -> int:
	h &= MASK32
	h ^= h >> 16
	h = mul32(h, 0x85EBCA6B)
	h ^= h >> 13
	h = mul32(h, 0xC2B2AE35)
	h ^= h >> 16
	return h


static func _fnv1a32(bytes: PackedByteArray, basis: int) -> int:
	var h := basis
	for b in bytes:
		h = mul32(h ^ b, FNV_PRIME)
	return h


# Stable 62-bit hash of a string. Unlike String.hash(), its algorithm is fixed
# here, so the same text gives the same number on every PC and Godot version.
static func hash_text(text: String) -> int:
	var bytes := text.to_utf8_buffer()
	var a := fmix32(_fnv1a32(bytes, FNV_BASIS_A))
	var b := fmix32(_fnv1a32(bytes, FNV_BASIS_B))
	return ((a << 30) ^ b) & MASK62


# The seed a player types. A whole number is used as-is (so "12345" is world
# 12345); any other text is hashed. An empty string returns 0: callers draw a
# random seed and show it instead (see GameSession / world_create.gd).
static func seed_from_text(text: String) -> int:
	var t := text.strip_edges()
	if t.is_empty():
		return 0
	if t.is_valid_int():
		return int(t)
	return hash_text(t)


# Mix a 64-bit value down to 32 bits, keeping both halves.
static func _fold(v: int) -> int:
	return fmix32((v & MASK32) ^ mul32((v >> 32) & MASK32, 0x9E3779B1))


# Each pass's own seed. Depends only on the world seed and the pass NAME, never
# on the pass's position in the list.
static func pass_seed(world_seed: int, pass_name: String) -> int:
	var name_h := hash_text(pass_name)
	var a := fmix32(_fold(world_seed) ^ (name_h & MASK32))
	var b := fmix32(mul32(a, 0x27D4EB2F) ^ ((name_h >> 30) & MASK32))
	return ((a << 30) ^ b) & MASK62


# Sub-stream i of a seed: feature i of a planner uses sub_seed(pass_seed, i),
# so changing how many features there are never reshuffles the earlier ones.
static func sub_seed(seed: int, i: int) -> int:
	var a := fmix32(_fold(seed) ^ mul32(i & MASK32, 0xCC9E2D51))
	var b := fmix32(a ^ 0x1B873593)
	return ((a << 30) ^ b) & MASK62


# 32-bit hash of a world position under a seed.
static func hash3(x: int, z: int, seed: int) -> int:
	var h := _fold(seed)
	h = fmix32(h ^ mul32(x & MASK32, 0xCC9E2D51))
	h = fmix32(h ^ mul32(z & MASK32, 0x1B873593))
	return h


# The same position hash as a float in [0, 1).
static func hash01(x: int, z: int, seed: int) -> float:
	return float(hash3(x, z, seed)) / 4294967296.0


# A FastNoiseLite seed (32-bit signed range) for one noise field of a pass.
static func noise_seed(seed: int, salt: int) -> int:
	return fmix32(_fold(seed) ^ mul32(salt & MASK32, 0x85EBCA6B)) & 0x7FFFFFFF
