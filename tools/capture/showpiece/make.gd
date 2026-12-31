# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Makes the showpiece designs (recipes in tools/capture/showpiece/recipes.gd)
## with the layout maker of tests/track/layout_maker.gd, and prints what each
## rates and whether it keeps the showpiece rules. Same as
## tests/track/make_designs.gd, with recipes of its own.
##   godot --headless --path . --script res://tools/capture/showpiece/make.gd -- [--write] [--only=id,id] [--trace]
## "--try=<coaster type>|<words>" tries a recipe without writing.
## The rules: closes, tests with no warning, intensity at most 8.6,
## excitement at most 9.5, at most 31 rows deep, nothing below the platform.

const Maker: GDScript = preload("res://tests/track/layout_maker.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Week: GDScript = preload("res://tests/track/test_track_design_week.gd")
const Recipes: GDScript = preload("res://tools/capture/showpiece/recipes.gd")
const MAX_I: float = 8.6
const MAX_E: float = 9.5
const MAX_ROWS: int = Recipes.MAX_ROWS
const WARNINGS: PackedStringArray = ["Vertical forces", "Negative g", "Lateral forces", "Ride is too short", "Track is too short",
	"Nothing much happens", "Too intense", "Only daredevils", "Most guests", "Many guests"]


static func _words(recipe: Variant) -> Array:
	if recipe is Array:
		return recipe as Array
	return Array(str(recipe).split(" "))


## Opens the design in the park of tests/track/test_track_design_week.gd the
## way that test does (its line and exit path from the gates, the test lap,
## opening) and returns what fails there. The line goes down first, so a
## design that leaves one narrow way out from its gates fails here too.
func _week_open(id: String, design: Dictionary) -> PackedStringArray:
	var week: Variant = Week.new()
	var td: TrackDesign = TrackDesign.from_dict(design, week._defs())
	if td.problem != "":
		return PackedStringArray([td.problem])
	week._defs().designs[id] = td
	week._open(week._park(), id)
	return week.failures


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var write: bool = args.has("--write")
	var trace: bool = args.has("--trace")
	var only: PackedStringArray = PackedStringArray()
	var rows: Array = Recipes.RECIPES
	var tries: Array = []
	for a: String in args:
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
		if a.begins_with("--try=") and a.contains("|"):
			var parts: PackedStringArray = a.trim_prefix("--try=").split("|")
			tries.append(["try%d" % tries.size(), "Try", parts[0], parts[1]])
	if not tries.is_empty():
		rows = tries
		write = false
	var lib: DefLibrary = Fx.library()
	var written: Dictionary[String, bool] = {}
	for row: Array in rows:
		var id: String = str(row[0])
		if not only.is_empty() and not only.has(id):
			continue
		if written.has(id):
			continue
		var m: RefCounted = Maker.new()
		var made: bool = m.begin(str(row[2]), lib) and m.make(_words(row[3]))
		if trace:
			for line: String in m.trace:
				print("    " + line)
		if not made:
			print("%s: the layout fails: %s" % [id, m.error])
			continue
		if not m.gates():
			print("%s: the gates fail: %s" % [id, m.error])
			continue
		m.test()
		var r: Ride = m.r
		if r.track.measurements == null or r.test_fail != "":
			print("%s: the test fails: %s" % [id, r.test_fail])
			continue
		var design: Dictionary = m.design(id, str(row[1]))
		if design.is_empty():
			print("%s: no design: %s" % [id, m.error])
			continue
		design["id"] = id
		var below: float = r.track.bottom() - float(Maker.Z)
		var box: Array = design.get("box", [0, 0, 0, 0])
		var cols: int = int(box[2]) - int(box[0]) + 1
		var deep: int = int(box[3]) - int(box[1]) + 1
		var e: float = r.excitement / 100.0
		var i: float = r.intensity / 100.0
		var flags: PackedStringArray = PackedStringArray()
		var top: float = r.track.measurements.top_speed
		if e < float(Recipes.MIN_E) or i < float(Recipes.MIN_I):
			flags.append("BELOW THE RATINGS WANTED")
		if top < float(Recipes.TOP_LO) or top > float(Recipes.TOP_HI):
			flags.append("TOP SPEED %.1f" % top)
		if i > MAX_I:
			flags.append("INTENSITY OVER %.1f" % MAX_I)
		if e > MAX_E:
			flags.append("EXCITEMENT OVER %.1f" % MAX_E)
		if deep > MAX_ROWS:
			flags.append("OVER %d ROWS" % MAX_ROWS)
		if below < -0.01:
			flags.append("%.0f m BELOW THE PLATFORM" % -below)
		for problem: String in _week_open(id, design):
			flags.append("WEEK TEST: " + problem)
		for line: String in r.why:
			for w: String in WARNINGS:
				if line.begins_with(w):
					flags.append("WARNING " + line)
		print("%s: %d wide, %d deep, $%.0f, E %.2f I %.2f N %.2f %s %s" % [id, cols, deep, float(design.get("cost", 0)) / 100.0, e, i, r.nausea / 100.0, r.why, "OK" if flags.is_empty() else str(flags)])
		print("    %d pieces; %s" % [(design.get("front", []) as Array).size(), Fx.describe(r.track.measurements)])
		for spot: Dictionary in TrackArea.sore_spots(m.p, m.id):
			var seg: int = int(spot["segment"])
			var lap_speed: float = r.track._lap.in_speed[seg] if seg < r.track._lap.in_speed.size() else -1.0
			print("    SORE piece %d %s at %.1f m/s: %s %.2f (limit %.1f)" % [seg, r.track.segments[seg].piece, lap_speed, spot["kind"], float(spot["value"]), float(spot["limit"])])
		if trace:
			var listed: PackedStringArray = PackedStringArray()
			for k: int in (design["front"] as Array).size():
				listed.append("%d:%s" % [k + 1, design["front"][k]])
			print("    " + " ".join(listed))
		if write and flags.is_empty() and not written.has(id):
			written[id] = true
			var f: FileAccess = FileAccess.open("res://data/designs/%s.json" % id, FileAccess.WRITE)
			if f == null:
				print("%s: cannot write" % id)
				continue
			f.store_string(JSON.stringify(design, "\t", false) + "\n")
			f.close()
			print("%s: written" % id)
	quit()
