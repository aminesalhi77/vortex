class_name WorldSeed
extends RefCounted

# The player-facing side of seeds (decision D2): what the creation screen, the
# pause menu and the tests share. Same seed + same size = same world.
#
#   "12345"  -> world 12345 (a whole number is used as-is)
#   "vael"   -> GenRng.hash_text("vael"), a hash fixed in our own code, so it is
#               the same number on every PC and Godot version
#   ""       -> a random 9-digit number is drawn AND written back as the seed
#               text, so every world has a seed the player can see and share


static func to_int(text: String) -> int:
	return GenRng.seed_from_text(text)


# A random seed as text, short enough to read out or type. Picking it uses the
# global RNG on purpose; the world it makes does not.
static func random_text() -> String:
	return str(100000000 + randi() % 900000000)


# The text to store for what the player typed: their own text, or a drawn one
# when they left it blank.
static func resolve_text(typed: String) -> String:
	var t := typed.strip_edges()
	return t if not t.is_empty() else random_text()
