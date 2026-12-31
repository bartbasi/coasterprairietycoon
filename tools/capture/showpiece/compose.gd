# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Runs the layout composer (tests/track/layout_composer.gd) for one or more
## types, one after the other, and writes the best five of each to <out>.
##   bash scripts/cpu.sh 600 --path . --script res://tools/capture/showpiece/compose.gd -- --types=hyper_coaster,inverted_coaster --seconds=250 --out=<dir> --moments=crossing,falling --beat=7.0
## Not part of the game or the tests.

const Composer: GDScript = preload("res://tests/track/layout_composer.gd")


func _initialize() -> void:
	var types: PackedStringArray = PackedStringArray(["hyper_coaster"])
	var seconds: float = 60.0
	var out: String = OS.get_environment("TEMP")
	var moments: PackedStringArray = PackedStringArray()
	var beat: float = 0.0
	var rows: int = 31
	var seed_value: int = 1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--types="):
			types = a.trim_prefix("--types=").split(",", false)
		elif a.begins_with("--seconds="):
			seconds = float(a.trim_prefix("--seconds="))
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--moments="):
			moments = a.trim_prefix("--moments=").split(",", false)
		elif a.begins_with("--beat="):
			beat = float(a.trim_prefix("--beat="))
		elif a.begins_with("--rows="):
			rows = int(a.trim_prefix("--rows="))
		elif a.begins_with("--seed="):
			seed_value = int(a.trim_prefix("--seed="))
	for type_id: String in types:
		var c: RefCounted = Composer.new()
		c.type_id = type_id
		c.rows_max = rows
		c.moments = moments
		c.beat_e = beat
		c.out_dir = out
		c.seed_value = seed_value
		c.run(seconds)
		for k: int in mini(5, c.best.size()):
			var b: Dictionary = c.best[k]
			print("  #%d score %.2f E %.2f I %.2f %d deep $%.0f: %s" % [k + 1, b["score"], b["e"], b["i"], b["rows"], b["cost"], str(b["words"])])
		var keys: Array = c.reasons.keys()
		keys.sort_custom(func(x: String, y: String) -> bool: return c.reasons[x] > c.reasons[y])
		for k: int in mini(30, keys.size()):
			print("  failed x%d: %s" % [c.reasons[keys[k]], keys[k]])
	quit()
