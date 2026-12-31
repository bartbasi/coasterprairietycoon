# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Finds where a saved and loaded park first goes another way than the park that
## never stopped. It plays a park to a tick, saves and loads it, then steps both
## one game minute at a time (with the bot, or with --no-bot) and prints the
## first tick where their saves differ and which top level parts differ.
##
##   godot --headless --path . --script res://tools/soak/drift_probe.gd -- --scenario=s16_cinderpeak_caldera --seed=2 --tick=18000 [--no-bot] [--days=2]

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const PlayBot: GDScript = preload("res://tools/bot/play_bot.gd")
const MINUTE: int = 1200 / 24


func _init() -> void:
	var scenario: String = "s02_brookside_commons"
	var seed_value: int = 1
	var at: int = 18000
	var days: int = 2
	var use_bot: bool = true
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=", 1))
		elif arg.begins_with("--tick="):
			at = int(arg.get_slice("=", 1))
		elif arg.begins_with("--days="):
			days = int(arg.get_slice("=", 1))
		elif arg == "--no-bot":
			use_bot = false
	SaveStore.use_dev_folder("qa_drift_probe")
	var park: Park = ParkSetup.new_park(seed_value, scenario)
	var bot: RefCounted = PlayBot.new()
	bot.park_seed = seed_value
	while park.clock.tick < at:
		bot.act(park)
		park.tick()
	var err: String = SaveStore.save_park(park, "drift")
	print("saved at tick %d: '%s'" % [park.clock.tick, err])
	var loaded: Park = SaveStore.load_park("drift", ParkSetup.library())
	SaveStore.delete_park("drift")
	if loaded == null:
		print("load failed: ", SaveStore.last_error)
		quit(1)
		return
	print("after load: ", "same" if SaveStore.state_hash(loaded) == SaveStore.state_hash(park) else "DIFFERENT")
	var bot_b: RefCounted = PlayBot.new()
	bot_b.park_seed = seed_value
	var end: int = at + days * 1200
	while park.clock.tick < end:
		if use_bot:
			bot.act(park)
			bot_b.act(loaded)
		park.tick()
		loaded.tick()
		if park.clock.tick % MINUTE == 0 and SaveStore.state_hash(park) != SaveStore.state_hash(loaded):
			print("first difference at tick %d (%d after the save): %s" % [park.clock.tick, park.clock.tick - at, _parts(park, loaded)])
			_detail(park, loaded)
			quit(0)
			return
	print("no difference after %d days" % days)
	quit(0)


func _parts(a: Park, b: Park) -> String:
	var da: Dictionary = SaveStore.park_to_dict(a)
	var db: Dictionary = SaveStore.park_to_dict(b)
	var keys: Array = da.keys()
	keys.sort()
	var out: PackedStringArray = PackedStringArray()
	for key: String in keys:
		if JSON.stringify(da[key], "", true, true) != JSON.stringify(db.get(key), "", true, true):
			out.append(key)
	return ", ".join(out)


## For a part that is a list of objects with ids, the first object that differs.
func _detail(a: Park, b: Park) -> void:
	var da: Dictionary = SaveStore.park_to_dict(a)
	var db: Dictionary = SaveStore.park_to_dict(b)
	for key: String in ["guests", "rides", "stalls", "staff", "rng", "world"]:
		var x: Variant = da.get(key)
		var y: Variant = db.get(key)
		if JSON.stringify(x, "", true, true) == JSON.stringify(y, "", true, true):
			continue
		var found: String = _first_path(x, y, key)
		print("  ", key, ": ", found.left(400))


func _first_path(x: Variant, y: Variant, path: String) -> String:
	if typeof(x) != typeof(y):
		return "%s: type %s vs %s" % [path, typeof(x), typeof(y)]
	if x is Dictionary:
		var keys: Array = (x as Dictionary).keys()
		for k: Variant in keys:
			var sub: String = _first_path(x[k], (y as Dictionary).get(k), "%s.%s" % [path, str(k)])
			if sub != "":
				return sub
		for k: Variant in (y as Dictionary).keys():
			if not (x as Dictionary).has(k):
				return "%s.%s only in the loaded park" % [path, str(k)]
		return ""
	if x is Array:
		var ax: Array = x
		var ay: Array = y
		for i: int in mini(ax.size(), ay.size()):
			var sub: String = _first_path(ax[i], ay[i], "%s[%d]" % [path, i])
			if sub != "":
				return sub
		if ax.size() != ay.size():
			return "%s: size %d vs %d" % [path, ax.size(), ay.size()]
		return ""
	if JSON.stringify(x) != JSON.stringify(y):
		return "%s: %s vs %s" % [path, JSON.stringify(x), JSON.stringify(y)]
	return ""
