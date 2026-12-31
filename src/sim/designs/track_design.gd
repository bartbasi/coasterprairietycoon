# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackDesign
extends RefCounted
## A saved track design (DESIGN 4.4, ARCHITECTURE 11): a finished tracked ride
## taken out of a park as plain data, and turned back into a ride by
## DesignArea. It holds the ride type, the station length, the pieces built
## forward from the station and the pieces built backward from it, the
## trains, the lift, launch and drive speeds, the ride settings, where the
## entrances and exits stand, and the stats and ratings of its last passed
## test. No scenery.
##
## Position and rotation: pieces are kept in build order, each placed where
## the one before it ends, so they carry no position. Gates and the footprint
## box are kept in the station's frame: tiles relative to the station's first
## tile, as if the station ran north (World.DIRS[0]). turn() takes them to a
## placed station's direction. Heights are relative to the station platform.
##
## File shape (FORMAT 1), one JSON object:
##   format: 1, name: text, ride: ride type id, station_length: 2 to 12,
##   front: [piece, ...], back: [piece, ...] in build order. A piece is
##     "id", "id:modifier" or "id:brake:speed" (speed in tenths of m/s), the
##     same notation as a scenario's named layout (StartingPark). A track
##     effect (FEATURES F20) follows after " fx ": "straight fx 1", or
##     "id fx 5 2" for a sound with its sound number. A bad or misplaced
##     effect is dropped, never the design; files without effects are as
##     before.
##   trains, cars: whole numbers.
##   lift, launch, drive: speeds in tenths of m/s, left out when the type
##     has none.
##   laps, load_rule, min_wait_s, max_wait_s: the ride settings.
##   gates: [{which: "entrance" or "exit", station: 0 to 3, x, y, dir}] in
##     the station's frame. station 0 is the ride's first station.
##   stats: {top_speed, average_speed, g_vertical_max, g_vertical_min,
##     g_lateral, airtime, biggest_drop, length, lap_time, max_height,
##     drops, inversions}, for showing only. Every one but drops and
##     inversions is in hundredths (1441 is 14.41 m/s, 2.07 g, 59.56 s).
##   excitement, intensity, nausea: hundredths.
##   paint: the ride's colors, PaintPalette.SLOTS ints (-1 keeps the
##     model's own color). Optional: left out when all -1, and a design
##     without it, or with a bad value, is built in the model's colors.
##   train_look: the cars the player chose (FEATURES F21), a train look id.
##     Optional: left out for the usual cars, and dropped on load unless the
##     ride type lists it in its train_styles.
##   box: [x0, y0, x1, y1], low, high (meters), cost (cents on flat ground):
##     written for people who read the file. The game works them out again
##     from the pieces on every load and never trusts the file's numbers,
##     except for the designs in data/designs (from_dict with measured set):
##     the loader reads their numbers instead of laying out and driving
##     48 tracks at every start, and tests/content/test_design_measures.gd
##     proves each stored number equals a fresh measurement.
##   built_in: true only in data/designs/ (DefLoader).
##
## Reading (from_dict): every field is checked for type, range and shape.
## The ride type and every piece must exist and must join up into a closed
## circuit (or a finished line), or the design is refused with a sentence in
## problem. A bad setting, gate or stat falls back to its default or is
## dropped. Pure: nothing here reads a file, the clock or a random number.

@warning_ignore_start("integer_division")

const FORMAT: int = 1
const MAX_NAME: int = 40
const MAX_GATES: int = 8
## Far ceilings on loaded numbers, never reached by a real ride.
const MAX_RATING: int = 100000
const MAX_SPEED: int = 10000
const MAX_OFFSET: int = 256
const MAX_STAT: int = 100000000
const MAX_COUNT: int = 100000
const GATES: PackedStringArray = ["entrance", "exit"]
const SPEEDS: PackedStringArray = ["lift", "launch", "drive"]
## Ride settings a design carries, and their defaults (as a new Ride).
const SETTINGS: PackedStringArray = ["laps", "load_rule", "min_wait_s", "max_wait_s"]
const SETTING_DEFAULTS: PackedInt32Array = [1, 2, 10, 40]
const FLOAT_STATS: PackedStringArray = ["top_speed", "average_speed", "g_vertical_max", "g_vertical_min", "g_lateral", "airtime", "biggest_drop", "length", "lap_time", "max_height"]
const INT_STATS: PackedStringArray = ["drops", "inversions"]

## The built-in design's id in data/designs/, else "".
var id: String = ""
var built_in: bool = false
var name: String = ""
## Ride type id, and its definition once read.
var ride: String = ""
var ride_def: RideDef
var station_length: int = 6
## Each piece as [piece id, modifier, brake speed], in build order.
var front: Array[Array] = []
var back: Array[Array] = []
var trains: int = 1
var cars: int = 1
## Tenths of m/s, by SPEEDS index, -1 when not set.
var speeds: PackedInt32Array = [-1, -1, -1]
## By SETTINGS index.
var settings: PackedInt32Array = SETTING_DEFAULTS.duplicate()
## {"which", "station", "x", "y", "dir"} in the station's frame.
var gates: Array[Dictionary] = []
## Whole numbers by stat name, in hundredths for FLOAT_STATS; a bad one is
## left out.
var stats: Dictionary = {}
var excitement: int = -1
var intensity: int = -1
var nausea: int = -1
## The ride's colors (PaintPalette), all -1 when not painted.
var paint: PackedInt32Array = PaintPalette.default_paint()
## The cars the ride was given (FEATURES F21), "" for the usual ones. Kept on
## load only when the type's train_styles list holds it.
var train_look: String = ""
## "shuttle" for a ride that runs out and back on an open track (TrackRide
## operation), "" for a circuit. Only a type whose track "modes" list holds
## "shuttle" can have it, and a type that only runs as a shuttle always does.
var operation: String = ""

## Worked out from the pieces on every read.
## Tiles the track covers, in the station's frame.
var box: Rect2i = Rect2i()
## Lowest and highest point of the track, meters from the platform.
var low: int = 0
var high: int = 0
## Pieces, supports on flat ground at the platform's height, trains and
## gates, in cents. The real price depends on the ground (DesignArea).
var flat_cost: int = 0
## Families the pieces and their modifiers use, sorted.
## A design read with its stored measures works them out on the first read.
var families: PackedStringArray:
	get:
		_fill_families()
		return _families
	set(value):
		_families = value
var _families: PackedStringArray = PackedStringArray()
## "" for a good design, else why it was refused, in plain words.
var problem: String = ""
## How many designs had their track laid out and measured (_build_plan) since the
## game started. A test counts it: loading the built-in designs adds nothing.
static var plans_built: int = 0
## True for a design read with its stored measures: families are worked out when read.
var _families_due: bool = false


# Rotation ----------------------------------------------------------------------

## A tile offset in the station's frame turned to a station facing rot.
static func turn(v: Vector2i, rot: int) -> Vector2i:
	match posmod(rot, 4):
		1:
			return Vector2i(-v.y, v.x)
		2:
			return Vector2i(-v.x, -v.y)
		3:
			return Vector2i(v.y, -v.x)
	return v


## The footprint in map tiles for a station at tile facing rot.
func footprint(tile: Vector2i, rot: int) -> Rect2i:
	var a: Vector2i = tile + turn(box.position, rot)
	var b: Vector2i = tile + turn(box.end - Vector2i.ONE, rot)
	return Rect2i(Vector2i(mini(a.x, b.x), mini(a.y, b.y)), (a - b).abs() + Vector2i.ONE)


## Pieces in all, the station not counted.
func piece_count() -> int:
	return front.size() + back.size()


# Taking a ride out of a park -------------------------------------------------

## The design of a finished tracked ride, or one with problem set. A read:
## changes nothing in the park.
static func from_ride(park: Park, ride_id: int) -> TrackDesign:
	var out: TrackDesign = TrackDesign.new()
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.track == null:
		out.problem = "Only a tracked ride can be saved as a design."
		return out
	var t: TrackRide = r.track
	# A design keeps front and back pieces only. The stretch beyond a gap was
	# built forward and would come back mirrored, so the gap is joined first.
	if t.loose_count > 0 or t.has_gap():
		out.problem = "Join the gap in the track first."
		return out
	if not t.is_circuit_complete():
		out.problem = "Finish the track first."
		return out
	if t.measurements == null or t.excitement < 0 or r.needs_test or r.track_version != t.version:
		out.problem = "Test the ride first. A design keeps the results of its last test."
		return out
	return from_dict(_ride_dict(park, r), park.defs)


static func _ride_dict(park: Park, r: Ride) -> Dictionary:
	var t: TrackRide = r.track
	var front_list: Array = []
	var back_list: Array = []
	for i: int in range(1, t.front_count + 1):
		front_list.append(_piece_text(t.segments[i]))
	for i: int in range(t.segments.size() - 1, t.front_count, -1):
		back_list.append(_piece_text(t.segments[i]))
	var gate_list: Array = []
	for s: int in park.rides.station_count(r):
		for which: String in GATES:
			var tile: Vector2i = r.entrance if which == "entrance" else r.exit
			var dir: int = r.entrance_dir if which == "entrance" else r.exit_dir
			if s > 0:
				if s > r.platforms.size():
					continue
				var st: TrackStation = r.platforms[s - 1]
				tile = st.entrance if which == "entrance" else st.exit
				dir = st.entrance_dir if which == "entrance" else st.exit_dir
			if tile.x < 0:
				continue
			var local: Vector2i = turn(tile - t.station_tile, -t.station_dir)
			gate_list.append({"which": which, "station": s, "x": local.x, "y": local.y, "dir": posmod(dir - t.station_dir, 4)})
	var m: RideMeasurements = t.measurements
	var d: Dictionary = {
		"format": FORMAT, "name": r.name, "ride": r.def.id, "station_length": t.station_length,
		"front": front_list, "back": back_list, "trains": t.train_count, "cars": t.cars,
		"laps": r.laps, "load_rule": r.load_rule, "min_wait_s": r.min_wait_s, "max_wait_s": r.max_wait_s,
		"gates": gate_list,
		"stats": {"drops": m.drops, "inversions": m.inversions},
		"excitement": t.excitement, "intensity": t.intensity, "nausea": t.nausea,
	}
	if not PaintPalette.is_default(r.paint):
		d["paint"] = PaintPalette.to_save(r.paint)
	if r.train_look != "":
		d["train_look"] = r.train_look
	if t.shuttle():
		d["operation"] = "shuttle"
	var values: Array[float] = [m.top_speed, m.average_speed, m.g_vertical_max, m.g_vertical_min, m.g_lateral, m.airtime,
		m.biggest_drop, m.length, m.lap_time, m.max_height]
	for i: int in FLOAT_STATS.size():
		if is_finite(values[i]):
			(d["stats"] as Dictionary)[FLOAT_STATS[i]] = clampi(roundi(values[i] * 100.0), -MAX_STAT, MAX_STAT)
	for which: String in SPEEDS:
		if TrackArea.speed_limits(r.def, which).y > 0:
			d[which] = TrackArea.speed_of(t, which)
	return d


static func _piece_text(seg: TrackSegment) -> String:
	var modifier: String = TrackArea.modifier_of(seg)
	return with_fx(StartingPark.layout_text(seg.piece, modifier, seg.brake_speed), seg.fx, seg.fx_sound)


## A piece text with its track effect after " fx " (FEATURES F20), or the
## text alone for none. Pure.
static func with_fx(text: String, kind: int, sound: int) -> String:
	if kind <= TrackSegment.FX_NONE or kind >= TrackRide.FX_COST.size():
		return text
	if kind == TrackSegment.FX_SOUND:
		return "%s fx %d %d" % [text, kind, clampi(sound, TrackSegment.SOUND_HORN, TrackSegment.SOUND_CHIMES)]
	return "%s fx %d" % [text, kind]


## The track effect of a piece entry, FX_NONE when it has none. Pure.
static func fx_of(p: Array) -> int:
	return int(p[3]) if p.size() > 4 else TrackSegment.FX_NONE


## The sound of a piece entry's FX_SOUND effect. Pure.
static func sound_of(p: Array) -> int:
	return int(p[4]) if p.size() > 4 else TrackSegment.SOUND_HORN


## A piece of the file as [id, modifier, brake speed, fx, sound], or [] when
## the piece itself is not readable. A bad effect reads as none. Pure.
static func read_piece(item: Variant) -> Array:
	var value: Variant = item
	var kind: int = TrackSegment.FX_NONE
	var sound: int = TrackSegment.SOUND_HORN
	if item is String and (item as String).contains(" fx "):
		var halves: PackedStringArray = (item as String).split(" fx ", true, 1)
		value = halves[0]
		var nums: PackedStringArray = halves[1].split(" ")
		if nums.size() <= 2 and nums[0].is_valid_int():
			var k: int = nums[0].to_int()
			var s: int = nums[1].to_int() if nums.size() == 2 and nums[1].is_valid_int() else -1
			if k > TrackSegment.FX_NONE and k < TrackRide.FX_COST.size():
				if k != TrackSegment.FX_SOUND and nums.size() == 1:
					kind = k
				elif k == TrackSegment.FX_SOUND and s >= TrackSegment.SOUND_HORN and s <= TrackSegment.SOUND_CHIMES:
					kind = k
					sound = s
	var p: Array = StartingPark.layout_piece(value)
	if p.is_empty():
		return p
	p.append(kind)
	p.append(sound)
	return p


# Writing -------------------------------------------------------------------------

## The file form. Plain JSON data only.
func to_dict() -> Dictionary:
	var front_list: Array = []
	for p: Array in front:
		front_list.append(with_fx(StartingPark.layout_text(str(p[0]), str(p[1]), int(p[2])), fx_of(p), sound_of(p)))
	var back_list: Array = []
	for p: Array in back:
		back_list.append(with_fx(StartingPark.layout_text(str(p[0]), str(p[1]), int(p[2])), fx_of(p), sound_of(p)))
	var gate_list: Array = []
	for g: Dictionary in gates:
		gate_list.append({"which": g["which"], "station": g["station"], "x": g["x"], "y": g["y"], "dir": g["dir"]})
	var stat_out: Dictionary = {}
	for key: String in FLOAT_STATS:
		if stats.has(key):
			stat_out[key] = stats[key]
	for key: String in INT_STATS:
		if stats.has(key):
			stat_out[key] = stats[key]
	var d: Dictionary = {
		"format": FORMAT, "name": name, "ride": ride, "station_length": station_length,
		"front": front_list, "back": back_list, "trains": trains, "cars": cars,
		"gates": gate_list, "stats": stat_out,
		"excitement": excitement, "intensity": intensity, "nausea": nausea,
		"box": [box.position.x, box.position.y, box.end.x - 1, box.end.y - 1],
		"low": low, "high": high, "cost": flat_cost,
	}
	for i: int in SPEEDS.size():
		if speeds[i] >= 0:
			d[SPEEDS[i]] = speeds[i]
	for i: int in SETTINGS.size():
		d[SETTINGS[i]] = settings[i]
	if not PaintPalette.is_default(paint):
		d["paint"] = PaintPalette.to_save(paint)
	if train_look != "":
		d["train_look"] = train_look
	if operation != "":
		d["operation"] = operation
	if built_in:
		d["built_in"] = true
	return d


# Reading -------------------------------------------------------------------------

## A design from parsed JSON (or from to_dict()). Never crashes on bad data:
## a refused design comes back with problem set.
## measured: the file's box, low, high and cost are taken as they are (only the
## designs of data/designs, which a test checks), so nothing is laid out. When one
## of them is missing or out of range the design is measured as usual.
static func from_dict(data: Dictionary, defs: DefLibrary, measured: bool = false) -> TrackDesign:
	var out: TrackDesign = TrackDesign.new()
	if not CommandInput.has_int(data, "format", 1, 1000000):
		out.problem = "This design is damaged (format)."
		return out
	if int(data["format"]) > FORMAT:
		out.problem = "This design was made by a newer version of the game."
		return out
	out.name = clean_name(CommandInput.get_string(data, "name", ""))
	if out.name.is_empty():
		out.name = "Design"
	out.ride = CommandInput.get_string(data, "ride", "")
	out.ride_def = defs.ride(out.ride) if defs != null and Objectives._good_id(out.ride) else null
	if out.ride_def == null:
		out.problem = "This design is for a ride type this game does not have (%s)." % out.ride.left(64)
		return out
	if out.ride_def.kind != "tracked" or out.ride_def.track.is_empty():
		out.problem = "This design is for a ride that has no track (%s)." % out.ride_def.name
		return out
	if not CommandInput.has_int(data, "station_length", TrackCatalog.MIN_STATION, TrackCatalog.MAX_STATION):
		out.problem = "This design is damaged (station)."
		return out
	out.station_length = int(data["station_length"])
	var stored: bool = measured and _stored_measures(data)
	for end: String in ["front", "back"]:
		var value: Variant = data.get(end, [])
		if not (value is Array) or (value as Array).size() > TrackRide.MAX_PIECES:
			out.problem = "This design is damaged (%s pieces)." % end
			return out
		for item: Variant in value:
			var p: Array = read_piece(item)
			if p.is_empty():
				out.problem = "This design is damaged (a piece is not readable)."
				return out
			if not stored and TrackCatalog.piece(str(p[0])) == null:
				out.problem = "This design uses a track piece this game does not have (%s)." % str(p[0])
				return out
			if end == "front":
				out.front.append(p)
			else:
				out.back.append(p)
	if out.piece_count() > TrackRide.MAX_PIECES:
		out.problem = "This design has more pieces than a ride can have."
		return out
	out.trains = CommandInput.get_int(data, "trains", 1, 64, -1)
	out.cars = CommandInput.get_int(data, "cars", 1, 256, -1)
	for i: int in SPEEDS.size():
		out.speeds[i] = CommandInput.get_int(data, SPEEDS[i], 0, MAX_SPEED, -1)
	for i: int in SETTINGS.size():
		out.settings[i] = CommandInput.get_int(data, SETTINGS[i], 0, 1000, SETTING_DEFAULTS[i])
	for item: Variant in CommandInput.get_array(data, "gates", MAX_GATES):
		var g: Dictionary = _gate(item)
		if g.is_empty():
			continue
		var taken: bool = false
		for other: Dictionary in out.gates:
			taken = taken or (other["which"] == g["which"] and other["station"] == g["station"])
		if not taken:
			out.gates.append(g)
	var stat_data: Variant = data.get("stats", {})
	if stat_data is Dictionary:
		for key: String in FLOAT_STATS:
			if CommandInput.has_int(stat_data, key, -MAX_STAT, MAX_STAT):
				out.stats[key] = int((stat_data as Dictionary)[key])
		for key: String in INT_STATS:
			if CommandInput.has_int(stat_data, key, 0, MAX_COUNT):
				out.stats[key] = int((stat_data as Dictionary)[key])
	out.excitement = CommandInput.get_int(data, "excitement", 0, MAX_RATING, -1)
	out.intensity = CommandInput.get_int(data, "intensity", 0, MAX_RATING, -1)
	out.nausea = CommandInput.get_int(data, "nausea", 0, MAX_RATING, -1)
	out.built_in = CommandInput.get_bool(data, "built_in")
	out.paint = PaintPalette.from_save(data.get("paint"), out.ride_def.paint_slots.size())
	out.train_look = RideArea.clean_train_look(out.ride_def, data.get("train_look"))
	out.operation = operation_of(out.ride_def, data.get("operation"))
	if stored and out.trains > 0 and out.cars > 0:
		var b: Array = data["box"]
		out.box = Rect2i(int(b[0]), int(b[1]), int(b[2]) - int(b[0]) + 1, int(b[3]) - int(b[1]) + 1)
		out.low = int(data["low"])
		out.high = int(data["high"])
		out.flat_cost = int(data["cost"])
		out._families_due = true
		return out
	for end: String in ["front", "back"]:
		for p: Array in (out.front if end == "front" else out.back):
			if TrackCatalog.piece(str(p[0])) == null:
				out.problem = "This design uses a track piece this game does not have (%s)." % str(p[0])
				return out
	out._build_plan()
	return out


## True when the file holds a readable box, low, high and cost.
static func _stored_measures(data: Dictionary) -> bool:
	var b: Variant = data.get("box")
	if not (b is Array) or (b as Array).size() != 4:
		return false
	for v: Variant in b:
		if not (v is float or v is int) or absf(float(v)) > 1000.0 or float(v) != floorf(float(v)):
			return false
	if int(b[2]) < int(b[0]) or int(b[3]) < int(b[1]):
		return false
	return CommandInput.has_int(data, "low", -1000, 1000) and CommandInput.has_int(data, "high", -1000, 1000) \
			and CommandInput.has_int(data, "cost", 0, 1000000000)


## Fills families for a design read with its stored measures: the family of each
## piece and of each modifier, sorted, as _build_plan collects them.
func _fill_families() -> void:
	if not _families_due:
		return
	_families_due = false
	var used: Dictionary[String, bool] = {}
	for list: Array[Array] in [front, back]:
		for p: Array in list:
			var piece: TrackPiece = TrackCatalog.piece(str(p[0]))
			if piece != null:
				used[piece.family] = true
			if not str(p[1]).is_empty():
				used[TrackBuilder.modifier_family(str(p[1]))] = true
	var keys: PackedStringArray = PackedStringArray(used.keys())
	keys.sort()
	_families = keys


static func _gate(item: Variant) -> Dictionary:
	if not (item is Dictionary):
		return {}
	var d: Dictionary = item
	var which: String = CommandInput.get_string(d, "which", "")
	if not GATES.has(which) or not CommandInput.has_int(d, "station", 0, TrackArea.MAX_STATIONS - 1) \
			or not CommandInput.has_int(d, "x", -MAX_OFFSET, MAX_OFFSET) or not CommandInput.has_int(d, "y", -MAX_OFFSET, MAX_OFFSET) \
			or not CommandInput.has_int(d, "dir", 0, 3):
		return {}
	return {"which": which, "station": int(d["station"]), "x": int(d["x"]), "y": int(d["y"]), "dir": int(d["dir"])}


## "shuttle" when the file asks for it and the type can run so, or when the
## type only runs so; "" otherwise. Anything else in the file falls back to
## the type's usual way. Pure.
static func operation_of(def: RideDef, value: Variant) -> String:
	if def == null:
		return ""
	var probe: TrackRide = TrackRide.new()
	probe.def = def
	var modes: PackedStringArray = probe.modes()
	if modes == PackedStringArray(["shuttle"]):
		return "shuttle"
	return "shuttle" if value is String and value == "shuttle" and modes.has("shuttle") else ""


## Words for a shuttle shape code (TrackRide.shuttle_shape). Pure.
static func shape_words(code: String) -> String:
	match code:
		"shuttle_no_front", "shuttle_front_climb", "shuttle_no_back", "shuttle_back_climb":
			return "both ends must climb steeply away from the station"
		"shuttle_closed":
			return "its ends meet in a circuit"
		"no_launch":
			return "it has no launch"
	return code


## Letters, digits, spaces and punctuation; no control characters.
static func clean_name(text: String) -> String:
	# The same cleaning as a ride's name (review 2026-12-24 L8).
	return CommandInput.clean_text(text, MAX_NAME)


## Builds the track at the origin, facing north, to check that the pieces
## join up under the type's rules, and works out the box, heights, flat cost
## and families. Sets problem when they do not. The same rules as building
## piece by piece (TrackArea), less the ones that depend on the place.
func _build_plan() -> void:
	plans_built += 1
	var def: RideDef = ride_def
	var t: TrackRide = TrackRide.new()
	t.setup(def, Vector2i.ZERO, 0, 0, station_length)
	if operation == "shuttle" and not t.shuttle():
		t.operation = "shuttle"
		t.refresh()
	var cost: int = TrackArea.piece_cost(def, TrackCatalog.station(station_length), "")
	var photo: bool = false
	var effects: int = 0
	var used: Dictionary[String, bool] = {}
	var all: Array[Array] = []
	for p: Array in front:
		all.append([p, true])
	for p: Array in back:
		all.append([p, false])
	for i: int in all.size():
		var p: Array = all[i][0]
		var at_front: bool = all[i][1]
		var piece: TrackPiece = TrackCatalog.piece(str(p[0]))
		var modifier: String = str(p[1])
		var where: String = "piece %d (%s)" % [i + 1, piece.name]
		if TrackBuilder.family_state(null, def, piece.family) == "hidden" or not TrackBuilder.bank_allowed(def, piece.bank_in) \
				or not TrackBuilder.bank_allowed(def, piece.bank_out):
			problem = "A %s can't have %s." % [def.name, where]
			return
		if not TrackBuilder.climb_allowed(def, piece, at_front):
			problem = "In this design, %s climbs too steeply for a %s." % [where, def.name]
			return
		if t.is_circuit_complete() or (t.line and not at_front) or not t.fits(piece, at_front):
			problem = "In this design, %s does not join the track before it." % where
			return
		if piece.family == "platform" and not t.line:
			var last: TrackSegment = t.last_segment(at_front)
			var longer: bool = last != null and last.flags & TrackSegment.FLAG_STATION != 0
			if not longer and t.station_count() >= TrackArea.MAX_STATIONS:
				problem = "This design has more stations than a ride can have."
				return
		if not modifier.is_empty():
			if TrackBuilder.family_state(null, def, TrackBuilder.modifier_family(modifier)) == "hidden" \
					or not TrackBuilder.modifier_fits(def, piece, at_front, modifier) or (modifier == "photo" and photo):
				problem = "In this design, %s can't have its %s." % [where, modifier]
				return
			photo = photo or modifier == "photo"
			used[TrackBuilder.modifier_family(modifier)] = true
		used[piece.family] = true
		var seg: TrackSegment = t.make_segment(piece, at_front)
		seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackArea.modifier_flag(modifier)
		if modifier == "brake" or modifier == "block":
			seg.brake_speed = int(p[2])
		t.add_segment(seg, at_front)
		cost += TrackArea.piece_cost(def, piece, modifier) + _flat_supports(def, seg, piece.units)
		# A track effect the type or the piece can not take, or a fifth one,
		# is dropped. The price counts the rest (FEATURES F20).
		var kind: int = fx_of(p)
		if kind != TrackSegment.FX_NONE:
			if not t.fx_allowed(kind) or seg.flags & TrackSegment.FLAG_STATION != 0 \
					or TrackRide.fx_shape_refusal(piece, kind) != "" or effects >= TrackRide.FX_MAX:
				p.resize(3)
			else:
				effects += 1
				cost += TrackRide.FX_COST[kind]
	# A shuttle is never closed: it is finished when its shape allows it.
	if t.shuttle():
		var shape: String = t.shuttle_shape()
		if shape != "":
			problem = "This shuttle design can't run: %s." % shape_words(shape)
			return
		t.shuttle_done = true
		t.refresh()
	if not t.is_circuit_complete():
		problem = "The track in this design is not finished."
		return
	var limit: float = _num(def.track, "max_height", 1000.0)
	if t.top() - t.bottom() > limit + 0.01:
		problem = "This design is taller than a %s may be." % def.name
		return
	# Trains: what the type and this track allow, the type's own when unset.
	var cars_min: int = maxi(1, int(_num(def.track, "cars_min", 1.0)))
	var cars_max: int = maxi(cars_min, int(_num(def.track, "cars_max", 8.0)))
	# The cars first: longer trains may leave room for fewer of them.
	cars = clampi(cars, cars_min, cars_max) if cars > 0 else t.cars
	trains = clampi(trains, 1, t.max_trains_with(cars)) if trains > 0 else mini(t.train_count, t.max_trains_with(cars))
	cost += TrackArea.vehicle_cost(def, cars, trains)
	for i: int in SPEEDS.size():
		var limits: Vector2i = TrackArea.speed_limits(def, SPEEDS[i])
		if speeds[i] >= 0 and (limits.y <= 0 or speeds[i] < limits.x or speeds[i] > limits.y):
			speeds[i] = -1
	for g: Dictionary in gates:
		cost += RideStore.ENTRANCE_COST if g["which"] == "entrance" else RideStore.EXIT_COST
	flat_cost = cost
	# The box and the heights.
	var lo: Vector2i = Vector2i(1 << 20, 1 << 20)
	var hi: Vector2i = -lo
	for seg: TrackSegment in t.segments:
		for b: Array in seg.boxes:
			lo = Vector2i(mini(lo.x, int(b[0])), mini(lo.y, int(b[1])))
			hi = Vector2i(maxi(hi.x, int(b[0])), maxi(hi.y, int(b[1])))
	box = Rect2i(lo, hi - lo + Vector2i.ONE)
	low = floori(t.bottom() + 0.001)
	high = ceili(t.top() - 0.001)
	var keys: PackedStringArray = PackedStringArray(used.keys())
	keys.sort()
	families = keys


## Supports under a piece on flat ground at the platform's height: the same
## sum as TrackArea.support_cost with the ground at 0.
static func _flat_supports(def: RideDef, seg: TrackSegment, units: float) -> int:
	var height: float = maxf(0.0, seg.position_at(seg.length * 0.5).y)
	var cents: float = _num(def.track, "support_price", 0.0) * height * units
	return maxi(0, floori(cents / 100.0 + 1.0e-6)) * 100


static func _num(d: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = d.get(key)
	if (v is float or v is int) and is_finite(float(v)):
		return float(v)
	return fallback


# In a park -------------------------------------------------------------------------

## Why this park can't build the design, or {} when it can: {"error":
## "research" or "not_in_park", "name": what is missing}. The ride type comes
## first, then the families in name order. Pure.
func availability(park: Park) -> Dictionary:
	if ride_def == null:
		return {"error": "bad_design", "name": name}
	if park.research.is_locked(park, ride):
		return {"error": "research", "name": ride_def.name}
	if not RideArea.is_available(park, ride):
		return {"error": "not_in_park", "name": ride_def.name}
	for family: String in families:
		match TrackBuilder.family_state(park, ride_def, family):
			"research":
				return {"error": "research", "name": TrackBuilder.family_name(family)}
			"hidden":
				return {"error": "not_in_park", "name": TrackBuilder.family_name(family)}
	return {}
