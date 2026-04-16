extends Node

# Global seed autoload — single source of truth for the entire run.
# Every generator derives its own sub-seed from this master seed
# so the whole world is deterministic from one random number.

var master_seed: int = 0

func _ready() -> void:
	randomize()
	master_seed = randi()
	print("[GameSeed] Run seed: %d" % master_seed)

# Each system calls this with a unique key to get its own
# deterministic sub-seed that won't collide with other systems.
func get_sub_seed(system_name: String) -> int:
	var h: int = master_seed
	for ch_idx in range(system_name.length()):
		h = h * 31 + system_name.unicode_at(ch_idx)
	return abs(h)
