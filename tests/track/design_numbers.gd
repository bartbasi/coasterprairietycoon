# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Checks the ratings stored in the built-in designs (data/designs/) against
## a fresh test. Not a test: run it by hand after a change to the physics or
## the ratings. Each design is placed on a fresh designer field and tested,
## as tests/track/test_track_designs.gd does (one that reaches further north
## than the field has room for on a bigger one, as test_pack_l_rides.gd
## does), and every design whose fresh
## excitement, intensity or nausea is 0.05 or more off what its file says is
## printed with both:
##   godot --headless --path . --script res://tests/track/design_numbers.gd
## With --write after a lone -- it puts the fresh ratings and test numbers
## ("stats") in those files in place of the old ones, and changes nothing
## else in them, so their pieces, order and layout stay as they are.

const Designs: GDScript = preload("res://tests/track/test_track_designs.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const FOLDER: String = "res://data/designs/"
## Off by this many hundredths or more: refreshed.
const OFF: int = 5
const TEST_LIMIT: int = 40000
const RATINGS: PackedStringArray = ["excitement", "intensity", "nausea"]


func _initialize() -> void:
	var write: bool = OS.get_cmdline_user_args().has("--write")
	var lib: DefLibrary = Fx.library()
	var files: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(FOLDER):
		if f.ends_with(".json"):
			files.append(f)
	files.sort()
	var off: int = 0
	var written: int = 0
	for f: String in files:
		var id: String = f.get_basename()
		var d: TrackDesign = lib.designs.get(id)
		if d == null:
			print("%s: not in the library" % id)
			continue
		var fresh: Dictionary = _fresh(lib, d)
		if fresh.is_empty():
			continue
		var stored: Array[int] = [d.excitement, d.intensity, d.nausea]
		var worst: int = 0
		for i: int in RATINGS.size():
			worst = maxi(worst, absi(int(fresh[RATINGS[i]]) - stored[i]))
		if worst < OFF:
			continue
		off += 1
		print("%s: E %.2f to %.2f, I %.2f to %.2f, N %.2f to %.2f" % [id, d.excitement / 100.0, int(fresh["excitement"]) / 100.0,
			d.intensity / 100.0, int(fresh["intensity"]) / 100.0, d.nausea / 100.0, int(fresh["nausea"]) / 100.0])
		if write:
			if _write(FOLDER + f, fresh):
				written += 1
	print("%d of %d designs are 0.05 or more off a fresh test%s" % [off, files.size(), (", %d written" % written) if write else ""])
	quit()


## The ratings and the "stats" of a fresh test of the design on a designer
## field, as TrackDesign.from_ride writes them. Empty when it fails.
func _fresh(lib: DefLibrary, d: TrackDesign) -> Dictionary:
	var p: Park = Park.new(lib, 3)
	var field: ScenarioDef = lib.designer()
	var at: Vector2i = Designs.AT
	var side: int = maxi(field.map_size.y, field.map_size.y - at.y - d.box.position.y + 2)
	if side > field.map_size.y:
		at = Vector2i(at.x, at.y + side - field.map_size.y)
		field = field.copy()
		field.map_size = Vector2i(side, side)
	p.scenario.start(p, field)
	var placed: CommandResult = p.execute(DesignArea.design_place(d.to_dict(), at.x, at.y, Designs.Z, 0))
	if not placed.ok:
		print("%s: does not place: %s" % [d.id, placed.error])
		return {}
	var r: Ride = p.rides.ride(int(placed.data["id"]))
	p.rides.start_test(p, r, false)
	var n: int = 0
	while n < TEST_LIMIT and r.state == Ride.State.TESTING:
		p.tick()
		n += 1
	if r.test_fail != "" or r.excitement < 0:
		print("%s: the test fails: '%s'" % [d.id, r.test_fail])
		return {}
	var saved: TrackDesign = TrackDesign.from_ride(p, r.id)
	if saved.problem != "":
		print("%s: %s" % [d.id, saved.problem])
		return {}
	return saved.to_dict()


## Puts the fresh numbers in the file's text in place of the old ones: the
## three ratings once each, and each stat inside the "stats" block. True
## when written. Nothing is written when the file does not hold each number
## exactly once, or when the fresh test has other stats than the file.
func _write(path: String, fresh: Dictionary) -> bool:
	var text: String = FileAccess.get_file_as_string(path)
	var open_at: int = text.find("\"stats\": {")
	var close_at: int = text.find("}", open_at)
	if open_at < 0 or close_at < 0:
		print("  %s: no stats block, not written" % path)
		return false
	var stats_text: String = text.substr(open_at, close_at - open_at)
	var new_stats: Dictionary = fresh["stats"]
	var keys: Array = new_stats.keys()
	keys.sort()
	var parsed: Variant = JSON.parse_string(text)
	var old_stats: Variant = (parsed as Dictionary).get("stats") if parsed is Dictionary else null
	var old_keys: Array = (old_stats as Dictionary).keys() if old_stats is Dictionary else []
	old_keys.sort()
	if keys != old_keys:
		print("  %s: the stats are %s, the fresh test has %s, not written" % [path, old_keys, keys])
		return false
	for key: String in keys:
		var swapped: String = _swap(stats_text, key, int(new_stats[key]))
		if swapped == "":
			print("  %s: stat %s is not there once, not written" % [path, key])
			return false
		stats_text = swapped
	var head: String = text.substr(0, open_at)
	var tail: String = text.substr(close_at)
	for key: String in RATINGS:
		var tag: String = "\"%s\": " % key
		if head.count(tag) + tail.count(tag) != 1:
			print("  %s: %s is not there once, not written" % [path, key])
			return false
		if head.count(tag) == 1:
			head = _swap(head, key, int(fresh[key]))
		else:
			tail = _swap(tail, key, int(fresh[key]))
		if head == "" or tail == "":
			print("  %s: %s is no whole number, not written" % [path, key])
			return false
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("  %s: cannot write" % path)
		return false
	f.store_string(head + stats_text + tail)
	f.close()
	return true


## The text with the whole number after "key": set to value, or "" when
## "key": is not there exactly once.
static func _swap(text: String, key: String, value: int) -> String:
	var tag: String = "\"%s\": " % key
	var at: int = text.find(tag)
	if at < 0 or text.find(tag, at + 1) >= 0:
		return ""
	var from: int = at + tag.length()
	var to: int = from
	while to < text.length() and (text[to] == "-" or (text[to] >= "0" and text[to] <= "9")):
		to += 1
	if to == from:
		return ""
	return text.substr(0, from) + str(value) + text.substr(to)
