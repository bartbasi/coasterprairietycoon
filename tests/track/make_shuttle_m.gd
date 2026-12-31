# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Makes the ready design of the twin spike shuttle (pack m) from the words
## in recipes_m.gd (SHUTTLE), since the layout maker only builds circuits.
## Not a test: run it by hand and read the printout.
##   godot --headless --path . --script res://tests/track/make_shuttle_m.gd
## adds --write after a lone -- to write data/designs/, --launch=V to try a
## launch speed in m/s (the recipe's own when not given).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Recipes: GDScript = preload("res://tests/track/recipes_m.gd")
const AT: Vector2i = Vector2i(22, 24)
const Z: int = 12


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var lib: DefLibrary = Fx.library()
	for row: Array in Recipes.SHUTTLE:
		var launch: float = float(row[4])
		for a: String in args:
			if a.begins_with("--launch="):
				launch = float(a.trim_prefix("--launch="))
		_make(lib, row, launch, args.has("--write"))
	quit()


## Builds one row: id, name, type, words, launch speed. The words are piece
## ids ("id", "id:launch", "id:brake:V", "...*N"), "back" after which the
## pieces go on the back end, and "finish".
func _make(lib: DefLibrary, row: Array, launch: float, write: bool) -> void:
	var p: Park = Park.new(lib, 3)
	p.scenario.start(p, lib.designer())
	var id: int = Fx.start(p, AT.x, AT.y, Z, 0, 6, str(row[2]))
	if id == 0:
		print("%s: the station was refused" % row[0])
		return
	var front: bool = true
	for word: Variant in row[3]:
		var w: String = str(word)
		if w == "back":
			front = false
			continue
		if w == "finish":
			var fin: CommandResult = p.execute(TrackArea.track_finish(id))
			if not fin.ok:
				print("%s: finish refused: %s" % [row[0], fin.error])
				return
			continue
		var times: PackedStringArray = w.split("*")
		var parts: PackedStringArray = times[0].split(":")
		var count: int = int(times[1]) if times.size() > 1 else 1
		for k: int in count:
			var res: CommandResult = p.execute(TrackArea.track_build(id, front, parts[0], parts[1] if parts.size() > 1 else "", int(parts[2]) if parts.size() > 2 else 0))
			if not res.ok:
				print("%s: %s refused: %s %s" % [row[0], w, res.error, res.data])
				return
	var r: Ride = p.rides.ride(id)
	r.track.launch_speed = launch
	var a: CommandResult = p.execute(RideArea.ride_gate(id, "entrance", AT.x - 1, AT.y - 1, 3))
	var b: CommandResult = p.execute(RideArea.ride_gate(id, "exit", AT.x - 1, AT.y - 4, 3))
	if not a.ok or not b.ok:
		print("%s: gates refused: %s %s" % [row[0], a.error, b.error])
		return
	var ticks: int = Fx.run_test(p, id)
	if r.track.measurements == null or r.test_fail != "":
		print("%s: the test fails after %d ticks: %s" % [row[0], ticks, r.test_fail])
		return
	var design: Dictionary = TrackDesign.from_ride(p, id).to_dict()
	design["id"] = str(row[0])
	design["name"] = str(row[1])
	design["built_in"] = true
	var box: Array = design.get("box", [0, 0, 0, 0])
	print("%s: %d by %d tiles, $%.0f, E %.2f I %.2f N %.2f %s" % [row[0], int(box[2]) - int(box[0]) + 1, int(box[3]) - int(box[1]) + 1,
		float(design.get("cost", 0)) / 100.0, r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, r.why])
	print("    %s; launch %.1f" % [Fx.describe(r.track.measurements), launch])
	if write:
		var f: FileAccess = FileAccess.open("res://data/designs/%s.json" % row[0], FileAccess.WRITE)
		f.store_string(JSON.stringify(design, "\t", false) + "\n")
		f.close()
