# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackBuilder
extends RefCounted
@warning_ignore_start("integer_division")
## Builder logic with no UI and no state (ARCHITECTURE 7.2, UX 4.4). Pure.
##
## At the back end every choice is seen walking away from the station, so the
## same rules pick the pieces; the pieces are then placed reversed.

## The direction, slope and bank the player wants. Turn: -1 left, 0 straight,
## 1 right. Slope: -3 vertical down to 3 vertical up, 0 flat. Bank: -2 to 2,
## negative leans left. size: "tight", "small", "medium" or "large".
## element: "" or an element id such as "loop". modifier: "" or "lift",
## "brake", "launch", "photo".

## Element ids for the picker, with the family each needs. "lean_curve" is a
## leaning curve of the size, turn and lean asked for.
const ELEMENTS: PackedStringArray = ["vertical_loop", "helix", "s_bend", "corkscrew", "inline_roll", "half_loop", "vertical_drop", "camelback", "splash_pool", "platform", "overbank", "outward_bank",
	"tilt", "lean_curve"]
## Elements whose family has another id. The rest are their own family.
const ELEMENT_FAMILY: Dictionary = {"vertical_drop": "vertical_slope"}
## Families a type has without listing them, because it lists the one named:
## the camelback crest comes with the extra long slopes of the fast types.
const COMES_WITH: Dictionary = {"camelback": "xlong_slope"}
## A piece of each element, to tell whether it fits under the height limit.
const ELEMENT_SAMPLES: Dictionary = {
	"vertical_loop": "loop_medium_r", "helix": "helix_medium_r_up_b1", "s_bend": "sbend_r",
	"corkscrew": "corkscrew_r", "inline_roll": "inline_roll_r", "half_loop": "half_loop_up_r",
	"vertical_drop": "slope_0_m3", "camelback": "camelback", "splash_pool": "splash_pool", "platform": "platform",
	"overbank": "overbank_r", "outward_bank": "outward_bank_r", "tilt": "tilt_drop",
	"lean_curve": "lean_curve_medium_r_b1",
}
## The closing search (UX 4.16): at most this many pieces...
const CLOSE_MAX_PIECES: int = 20
## ...and at most this many nodes looked at in all, whatever the layout:
const CLOSE_BUDGET: int = 7000
## no more than this by the first search, which finds the shortest route or
## shows there is none, and no more than the second by the gentle search.
## Most routes take a few hundred nodes; one over a small hill to lose 2 m
## took 3836. On the dev PC a node takes about 0.15 ms, so a search that
## uses the whole budget costs up to about 1.2 s. One that cannot reach the
## station on the map, even on the flat, stops at once.
const CLOSE_FIRST_BUDGET: int = 5000
const CLOSE_GENTLE_BUDGET: int = 1500
## From this many meters or more above the station the way down winds, and
## the first search may look at this many nodes more, the whole search as
## many more: from 20 m up in a corner of the map the shortest route took
## 7214 nodes.
const CLOSE_HIGH: int = 12
const CLOSE_HIGH_EXTRA: int = 4000
## When the shortest way home comes in too fast even with brakes on its last
## straights, the search for a way that ends in a run of brakes in line with
## the station looks at this many nodes at most.
const CLOSE_TAIL_RESERVE: int = 1000
## Tiles around the two ends the closing search may use.
const CLOSE_MARGIN: int = 10
## The gentle closing search weighs what a rider feels on each piece at the
## speed the train will have there: a piece outside the first of these
## limits costs CLOSE_FIRM_COST more, counted in pieces, and outside the
## second one more piece for each CLOSE_HARD_STEP g it goes over by. Each
## limit is [side, most vertical, least vertical] in g, with no averaging
## (RATINGS 7 calls more than 1.4 g sideways too high, after a 0.25 s
## average).
const CLOSE_LIMITS: Array[Vector3] = [Vector3(1.2, 3.5, 0.0), Vector3(1.6, 4.0, -0.3)]
const CLOSE_FIRM_COST: int = 3
const CLOSE_HARD_STEP: float = 0.5
## The gentle search counts its guide this many times over: it then finds a
## route in far fewer nodes, though not always the cheapest one.
const CLOSE_GUIDE_WEIGHT: int = 2
## Where the train is too fast for the turns that fit, or would come into
## the station too fast, the route puts trim brakes on flat straights. They
## slow the train to this, in m/s: slow enough for any curve, fast enough to
## coast 150 m on the flat (friction 0.12 m/s^2).
const CLOSE_BRAKE_SPEED: float = 6.0
## Brakes that end the route, right before the station, slow it further, to
## this. From 3 m/s a train coasts only about 37 m, so not earlier.
const CLOSE_FINAL_BRAKE: float = 3.0
## A gentle route keeps the train at least this fast, in m/s, by the
## search's guess, which is a little off: slower trains may stall.
const CLOSE_MIN_SPEED: float = 1.5
## When no gentle route exists and the train would come in too fast, the
## route ends in a run of brake straights in line with the station: the
## fewest that are enough, within these.
const CLOSE_TAIL_MIN: int = 2
const CLOSE_TAIL_MAX: int = 6
## A route piece lower than this many meters above the ground near a path
## or beside the station costs this much more, counted in pieces.
const CLOSE_NEAR_HEIGHT: int = 4
const CLOSE_NEAR_COST: int = 2
## Guests must still reach the station. Before searching, close_circuit
## finds the shortest walk over free ground from beside the platform, on
## either side, to a path, at most this many steps long (a park with no path
## that near needs no check)...
const CLOSE_WALK_REACH: int = 20
## ...and a route piece low enough over it to block a path costs this much
## more, counted in pieces. The route then goes round or over where it can.
const CLOSE_WALL_COST: int = 12


static func target(turn: int, slope: int, bank: int, size: String = "medium", element: String = "", modifier: String = "", brake_speed: int = 0) -> Dictionary:
	return {"turn": turn, "slope": slope, "bank": bank, "size": size, "element": element, "modifier": modifier, "brake_speed": brake_speed}


# What a type may build ----------------------------------------------------------

## "ok", "research" or "hidden" (the type can never build it). A family the
## type lists as research (its "families_research") is locked while the
## park's research has it locked (DESIGN 15.3: the feature ids are the family
## ids). The type's other families always come with it. A park with no
## research list locks nothing.
static func family_state(park: Park, ride_def: RideDef, family: String) -> String:
	if ride_def == null:
		return "hidden"
	var list: Variant = ride_def.track.get("families")
	if not (list is Array):
		return "hidden"
	# A family the type does not list may come with one it does, and then
	# waits on that one's research.
	var listed: String = family
	if not (list as Array).has(family):
		listed = str(COMES_WITH.get(family, ""))
		if listed.is_empty() or not (list as Array).has(listed):
			return "hidden"
	var research: Variant = ride_def.track.get("families_research")
	if park != null and park.research != null and research is Array and (research as Array).has(listed) and park.research.is_locked(park, listed):
		return "research"
	return "ok"


static func family_name(family: String) -> String:
	match family:
		"vertical_loop":
			return "Vertical loop"
		"helix":
			return "Helix"
		"s_bend":
			return "S-bend"
		"chain_lift":
			return "Chain lift"
		"brakes":
			return "Brakes"
		"block_brakes":
			return "Block brakes"
		"on_ride_photo":
			return "On-ride photo"
		"launch":
			return "Launch section"
		"corkscrew":
			return "Corkscrew"
		"inline_roll":
			return "Inline roll"
		"half_loop":
			return "Half loop"
		"vertical_slope":
			return "Vertical slope"
		"vertical_drop":
			return "Vertical drop"
		"splash_pool":
			return "Splash pool"
		"steep_drop":
			return "Steep drop"
		"platform":
			return "Station platform"
		"curve_tight":
			return "Tight curve"
		"long_slope":
			return "Long slope change"
		"xlong_slope":
			return "Extra long slope change"
		"camelback":
			return "Camelback"
		"tilt":
			return "Trapdoor"
		"xxlong_slope":
			return "Longest slope change"
		"xlong_vertical":
			return "Extra long vertical bend"
		"overbank":
			return "Overbanked turn"
		"outward_bank":
			return "Outward banked hill"
		"long9_slope":
			return "Nine tile slope change"
		"lean_curve":
			return "Leaning curve"
	return family.replace("_", " ").capitalize()


static func bank_allowed(ride_def: RideDef, bank: int) -> bool:
	if bank == 0:
		return true
	var list: Variant = ride_def.track.get("banks") if ride_def != null else null
	if not (list is Array):
		return false
	for v: Variant in list:
		if (v is int or v is float) and int(v) == absi(bank):
			return true
	return false


static func size_allowed(ride_def: RideDef, size: String) -> bool:
	if family_state(null, ride_def, "curve_" + size) == "hidden":
		return false
	var list: Variant = ride_def.track.get("curve_sizes")
	return not (list is Array) or (list as Array).has(size)


static func modifier_family(modifier: String) -> String:
	match modifier:
		"lift":
			return "chain_lift"
		"brake":
			return "brakes"
		"block":
			return "block_brakes"
		"launch":
			return "launch"
		"photo":
			return "on_ride_photo"
	return ""


## Whether a piece can carry a modifier. forward is true when trains run the
## piece the way it was built (false at the back end).
static func modifier_fits(ride_def: RideDef, p: TrackPiece, forward: bool, modifier: String) -> bool:
	# The trapdoor holds and lets go by itself: it takes no modifier.
	if p == null or p.family == "tilt":
		return false
	var plain: bool = p.element.is_empty() and p.turn == 0 and p.hand == 0 and p.bank_in == 0 and p.bank_out == 0
	match modifier:
		"":
			return true
		"lift":
			var a: int = p.slope_in if forward else -p.slope_out
			var b: int = p.slope_out if forward else -p.slope_in
			return plain and a >= 0 and b >= 0 and a + b > 0
		"brake", "block":
			return p.is_flat_straight()
		"launch":
			var top: float = TrackArea._f(ride_def.track, "launch_max", 0.0) if ride_def != null else 0.0
			return p.is_flat_straight() and top > 0.0
		"photo":
			return plain and p.slope_in == p.slope_out and absi(p.slope_in) <= 1
	return false


## True when the type and the park allow every part of a piece.
## Whether a piece climbs no steeper than the type allows (track.climb_max,
## a slope level; a flume's channel climbs gently and drops steeply, DESIGN
## 10.9), in the direction the train runs it from that end.
static func climb_allowed(ride_def: RideDef, p: TrackPiece, forward: bool) -> bool:
	if ride_def == null or p == null:
		return true
	var most: int = int(TrackArea._f(ride_def.track, "climb_max", 3.0))
	var a: int = p.slope_in if forward else -p.slope_out
	var b: int = p.slope_out if forward else -p.slope_in
	return maxi(a, b) <= most


## The family an element needs.
static func element_family(element: String) -> String:
	return str(ELEMENT_FAMILY.get(element, element))


## The families a type lists that the builder can never offer, with why:
## a curve family whose size is not in curve_sizes, long slopes without the
## large size (choose() picks them only with it), a size without its curve
## family, banked curves with no bank level, or a family no piece, modifier
## or station has. Empty when every one can be built.
static func unusable_families(ride_def: RideDef) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var list: Variant = ride_def.track.get("families") if ride_def != null else null
	if not (list is Array):
		return out
	# banked_curve is a label: curves lean by the banks list (bank_allowed).
	var known: Dictionary = {"station": true, "banked_curve": true}
	for mod: String in ["lift", "brake", "block", "launch", "photo"]:
		known[modifier_family(mod)] = true
	for id: String in TrackCatalog.ids():
		known[TrackCatalog.piece(id).family] = true
	for item: Variant in list:
		var family: String = str(item)
		if not known.has(family):
			out.append(family + ": no piece has this family")
		elif family.begins_with("curve_") and not size_allowed(ride_def, family.trim_prefix("curve_")):
			out.append(family + ": its size is not in curve_sizes")
		elif ["long_slope", "long9_slope", "xlong_slope", "xxlong_slope", "xlong_vertical"].has(family) and not size_allowed(ride_def, "large"):
			out.append(family + ": needs the large size, which this type does not have")
		elif family == "xlong_vertical" and not (list as Array).has("vertical_slope"):
			out.append(family + ": the track after the bend needs vertical_slope")
		elif (family == "banked_curve" or family == "lean_curve") and not bank_allowed(ride_def, 1) and not bank_allowed(ride_def, 2):
			out.append(family + ": banks has no level above 0")
		elif family == "lean_curve" and not (size_allowed(ride_def, "small") or size_allowed(ride_def, "medium") or size_allowed(ride_def, "large")):
			out.append(family + ": no small, medium or large curve")
		elif family == "tilt" and not (list as Array).has("vertical_slope"):
			out.append(family + ": the track below a trapdoor needs vertical_slope")
		elif family == "tilt" and not TrackRide.tilt_fits(ride_def):
			out.append(family + ": the longest train does not fit on the trapdoor")
	var sizes: Variant = ride_def.track.get("curve_sizes")
	if sizes is Array:
		for size: Variant in sizes:
			if not (list as Array).has("curve_" + str(size)):
				out.append("curve size %s: curve_%s is not in families" % [str(size), str(size)])
	return out


static func piece_allowed(park: Park, ride_def: RideDef, p: TrackPiece) -> bool:
	if p == null or family_state(park, ride_def, p.family) != "ok":
		return false
	if not bank_allowed(ride_def, p.bank_in) or not bank_allowed(ride_def, p.bank_out):
		return false
	# A leaning curve leans inside the piece: to a level the type has, in a
	# size it has.
	if p.family == "lean_curve":
		return bank_allowed(ride_def, TrackCatalog.lean_level(p)) and size_allowed(ride_def, p.size)
	return p.size.is_empty() or p.family != "curve_" + p.size or size_allowed(ride_def, p.size)


# Next piece --------------------------------------------------------------------

## The track_build command for the next single piece toward the target, or an
## empty dictionary when no piece can move toward it.
static func next_piece(park: Park, ride_id: int, at_front: bool, wanted: Dictionary) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.track == null or r.track.is_circuit_complete():
		return {}
	var e: Dictionary = r.track.end_state(at_front)
	var id: String = choose(park, r.def, int(e["slope"]), int(e["bank"]), wanted)
	if id.is_empty():
		return {}
	var p: TrackPiece = TrackCatalog.piece(id)
	var modifier: String = str(wanted.get("modifier", ""))
	if not modifier.is_empty():
		if family_state(park, r.def, modifier_family(modifier)) != "ok" or not modifier_fits(r.def, p, at_front, modifier):
			modifier = ""
	var brake: int = 0
	if modifier == "brake" or modifier == "block":
		brake = clampi(_int(wanted, "brake_speed"), 0, TrackArea.MAX_BRAKE)
	return TrackArea.track_build(ride_id, at_front, id, modifier, brake)


## The catalog piece that takes an end at this slope and bank one step toward
## the target, or "" when none can.
static func choose(park: Park, ride_def: RideDef, slope: int, bank: int, wanted: Dictionary) -> String:
	var turn: int = clampi(_int(wanted, "turn"), -1, 1)
	var want_slope: int = clampi(_int(wanted, "slope"), -3, 3)
	var want_bank: int = clampi(_int(wanted, "bank"), -2, 2)
	var size: String = str(wanted.get("size", "medium"))
	var element: String = str(wanted.get("element", ""))
	var id: String = ""
	match element:
		"":
			id = _step(slope, bank, turn, want_slope, want_bank, size)
		"vertical_loop":
			if slope != 0 or bank != 0:
				id = _step(slope, bank, 0, 0, 0, size)
			else:
				id = "loop_%s_%s" % ["large" if size == "large" else "medium", "l" if turn < 0 else "r"]
		"helix":
			var hand: int = -1 if turn < 0 else 1
			var level: int = clampi(absi(want_bank), 1, 2)
			if slope != 0 or bank != hand * level:
				id = _step(slope, bank, 0, 0, hand * level, size)
			else:
				id = "helix_%s_%s_%s_b%d" % ["large" if size == "large" else "medium", "l" if hand < 0 else "r", "down" if want_slope < 0 else "up", level]
		"s_bend":
			if slope != 0 or bank != 0:
				id = _step(slope, bank, 0, 0, 0, size)
			else:
				id = "sbend_" + ("l" if turn < 0 else "r")
		"corkscrew", "inline_roll":
			if slope != 0 or bank != 0:
				id = _step(slope, bank, 0, 0, 0, size)
			else:
				id = element + ("_l" if turn < 0 else "_r")
		"half_loop":
			if slope != 0 or bank != 0:
				id = _step(slope, bank, 0, 0, 0, size)
			else:
				id = "half_loop_%s_%s" % ["down" if want_slope < 0 else "up", "l" if turn < 0 else "r"]
		"vertical_drop":
			if slope != 0 or bank != 0:
				id = _step(slope, bank, 0, 0, 0, size)
			else:
				id = "slope_0_m3"
		"camelback":
			# A crest starts on the gentle climb, so get onto one first.
			if slope != 1 or bank != 0:
				id = _step(slope, bank, 0, 1, 0, size)
			else:
				id = "camelback"
		"overbank", "outward_bank":
			# Both crest from the gentle climb too. Turn picks the hand: the
			# way the overbanked turn turns, the side the hill leans to.
			if slope != 1 or bank != 0:
				id = _step(slope, bank, 0, 1, 0, size)
			else:
				id = element + ("_l" if turn < 0 else "_r")
		"splash_pool", "platform":
			if slope != 0 or bank != 0:
				id = _step(slope, bank, 0, 0, 0, size)
			else:
				id = element
		"lean_curve":
			# Enters and leaves level, so get level first. Turn picks the hand
			# and bank the lean: 2 where asked and the type has it, else 1.
			# Small, medium and large only.
			var level: int = 2 if absi(want_bank) >= 2 and bank_allowed(ride_def, 2) else 1
			if slope != 0 or bank != 0:
				id = _step(slope, bank, 0, 0, 0, size)
			elif TrackCatalog.SIZES.has(size):
				id = "lean_curve_%s_%s_b%d" % [size, "l" if turn < 0 else "r", level]
		"tilt":
			# The trapdoor is a flat piece, so get level first. Below it the
			# vertical drop goes on (vertical_slope).
			if slope != 0 or bank != 0:
				id = _step(slope, bank, 0, 0, 0, size)
			else:
				id = "tilt_drop"
		_:
			return ""
	if id.is_empty():
		return ""
	# A type with short steep drops goes from flat straight to steep, and back
	# to gentle in the short piece, so a big drop fits a low height limit.
	if family_state(park, ride_def, "steep_drop") == "ok":
		if id == "slope_0_m1" and want_slope <= -2 and element == "":
			id = "slope_0_m2"
		elif id == "slope_m2_m1" and size != "large":
			id = "slope_m2_m1_short"
	# With the large size picked, a type with long slope changes uses them:
	# the longest one the type has, except that a type with the nine tile
	# ones takes those between steep and gentle in place of the 12 tile
	# ones, so its giant drops fit under its height limit.
	if size == "large":
		for suffix: String in ["_xxlong", "_long9", "_xlong", "_long"]:
			var long: TrackPiece = TrackCatalog.piece(id + suffix)
			if long != null and piece_allowed(park, ride_def, long) and long.slope_in == slope and long.bank_in == bank:
				id = long.id
				break
	var p: TrackPiece = TrackCatalog.piece(id)
	if p == null or not piece_allowed(park, ride_def, p) or p.slope_in != slope or p.bank_in != bank:
		return ""
	return id


## One step from (slope, bank) toward a plain target. Slope changes first,
## then bank, then the turn. Curves on a slope come only on the gentle slope
## and never lean, so there the lean asked for is left out. Slopes never
## lean, so a lean on a straight slope has no piece.
static func _step(slope: int, bank: int, turn: int, want_slope: int, want_bank: int, size: String) -> String:
	if want_slope != 0:
		if turn != 0 and absi(want_slope) != 1:
			return ""
		if turn == 0 and want_bank != 0:
			return ""
	if slope != want_slope:
		if bank != 0:
			return "bank_%s_%s" % [TrackCatalog.bank_name(bank), TrackCatalog.bank_name(bank - signi(bank))]
		return "slope_%s_%s" % [TrackCatalog.slope_name(slope), TrackCatalog.slope_name(slope + signi(want_slope - slope))]
	if slope != 0:
		if turn != 0:
			return "curve_%s_%s_%s" % [size, "l" if turn < 0 else "r", "up" if slope > 0 else "down"]
		return "slope_%s_%s" % [TrackCatalog.slope_name(slope), TrackCatalog.slope_name(slope)]
	if bank != want_bank:
		return "bank_%s_%s" % [TrackCatalog.bank_name(bank), TrackCatalog.bank_name(bank + signi(want_bank - bank))]
	if turn == 0:
		return "straight" if bank == 0 else "straight_" + TrackCatalog.bank_name(bank)
	if bank != 0 and signi(bank) != turn:
		return ""
	return "curve_%s_%s%s" % [size, "l" if turn < 0 else "r", "" if bank == 0 else "_b%d" % absi(bank)]


static func _int(d: Dictionary, key: String) -> int:
	var v: Variant = d.get(key, 0)
	if (v is int or v is float) and is_finite(float(v)):
		return int(v)
	return 0


# Ghost ------------------------------------------------------------------------

## The segments a track_build command would make, for the ghost.
static func preview(park: Park, command: Dictionary) -> Array[TrackSegment]:
	var out: Array[TrackSegment] = []
	match str(command.get("type", "")):
		"track_start":
			var ride_def: RideDef = park.defs.ride(str(command.get("def", "")))
			if ride_def == null or ride_def.track.is_empty():
				return out
			for key: String in ["x", "y", "z", "dir", "length"]:
				if not CommandInput.has_int(command, key, -4096, 4096):
					return out
			var t: TrackRide = TrackRide.new()
			t.setup(ride_def, Vector2i(int(command["x"]), int(command["y"])), int(command["z"]), int(command["dir"]), int(command["length"]))
			out.append(t.segments[0])
		"track_build":
			var r: Ride = park.rides.ride(CommandInput.get_int(command, "ride", 0, 2147483647, 0))
			if r == null or r.track == null:
				return out
			var seg: TrackSegment = _ghost(r.track, command)
			if seg != null:
				out.append(seg)
		"track_batch":
			var r: Ride = park.rides.ride(CommandInput.get_int(command, "ride", 0, 2147483647, 0))
			if r == null or r.track == null:
				return out
			var plan: TrackRide = r.track.plan_copy()
			var light: bool = _light(plan)
			for item: Variant in CommandInput.get_array(command, "commands", TrackArea.MAX_BATCH):
				if not (item is Dictionary) or str((item as Dictionary).get("type", "")) != "track_build":
					break
				var seg: TrackSegment = _ghost(plan, item)
				if seg == null:
					break
				plan.add_segment(seg, CommandInput.get_bool(item as Dictionary, "front", true), not light)
				if light:
					plan.refresh_ends()
				out.append(seg)
	return out


## True when a ghost's planning copy needs, after each piece, only whether
## its ends meet (_ghost reads that and the end the next piece goes on):
## TrackRide.refresh_ends, for a track that is no line and no shuttle.
static func _light(plan: TrackRide) -> bool:
	return not plan.line and not plan.shuttle()


## The segments a finish (TrackFinisher.command(), a track_batch) builds, for
## the ghost: on a planning copy of the track, its pieces come off
## (track_remove_last), its chain and launch speed change no shape
## (track_modify, track_speed) and its builds are drawn, in order. Stops at
## the first item it cannot follow. Empty for anything but a batch. Pure.
static func preview_finish(park: Park, command: Dictionary) -> Array[TrackSegment]:
	var out: Array[TrackSegment] = []
	if str(command.get("type", "")) != "track_batch":
		return out
	var r: Ride = park.rides.ride(CommandInput.get_int(command, "ride", 0, 2147483647, 0))
	if r == null or r.track == null:
		return out
	var plan: TrackRide = r.track.plan_copy()
	var light: bool = _light(plan)
	for item: Variant in CommandInput.get_array(command, "commands", TrackArea.MAX_BATCH):
		if not (item is Dictionary):
			break
		var sub: Dictionary = item
		match str(sub.get("type", "")):
			"track_modify", "track_speed":
				pass
			"track_remove_last":
				var front: bool = CommandInput.get_bool(sub, "front", true)
				if (plan.front_count if front else plan.back_count) < 1:
					break
				plan.remove_last(front, CommandInput.get_int(sub, "gap", 1, TrackRide.MAX_PIECES, 0), not light)
				if light:
					plan.refresh_ends()
			"track_build":
				var seg: TrackSegment = _ghost(plan, sub)
				if seg == null:
					break
				plan.add_segment(seg, CommandInput.get_bool(sub, "front", true), not light)
				if light:
					plan.refresh_ends()
				out.append(seg)
			_:
				break
	return out


static func _ghost(t: TrackRide, command: Dictionary) -> TrackSegment:
	var p: TrackPiece = TrackCatalog.piece(str(command.get("piece", "")))
	var at_front: bool = CommandInput.get_bool(command, "front", true)
	if p == null or t.is_circuit_complete() or not t.fits(p, at_front):
		return null
	var seg: TrackSegment = t.make_segment(p, at_front)
	seg.flags = TrackArea.modifier_flag(str(command.get("modifier", "")))
	return seg


## How the piece a track_build command adds would ride, for the ghost and the
## info strip (UX 4.10): {"speed": m/s where the piece starts, "g_lat": the
## most sideways g on it, "g_vert": the most vertical g, "g_vert_min": the
## least, "stalls": true when the train would not get over it, "stall_at":
## then the piece where it stops, front_count + 1 for this one, else -1}. All from
## TrackRide.guess() with the piece added: a whole train run from the
## station with the platform's push, chains, brakes, friction and drag, so
## it is "about". The speed is the train's when its middle reaches the
## piece, and the g values are a rider's in the middle, with no averaging,
## so they err a little high. {} when there is no guess: at the back end,
## where the speed is not known until the circuit is closed, for a closed
## circuit, and for anything but a track_build. Pure, and cheap: one pass
## over the built pieces.
static func estimate(park: Park, command: Dictionary) -> Dictionary:
	if str(command.get("type", "")) != "track_build" or not CommandInput.get_bool(command, "front", true):
		return {}
	var r: Ride = park.rides.ride(CommandInput.get_int(command, "ride", 0, 2147483647, 0))
	var p: TrackPiece = TrackCatalog.piece(str(command.get("piece", "")))
	if r == null or r.track == null or p == null or r.track.is_circuit_complete():
		return {}
	return r.track.guess(p, str(command.get("modifier", "")) == "lift")


# Options -----------------------------------------------------------------------

## Which controls this type may ever use, and which are locked or blocked now:
## {group: {key: {"state": "ok" | "research" | "not_in_park" | "too_tall",
## "text"}}} for "slopes", "banks", "turns", "sizes" and "modifiers", and
## "elements": [{"id", "name", "state", "text"}]. A key left out is hidden.
static func options(park: Park, ride_id: int, at_front: bool) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.track == null:
		return {}
	var d: RideDef = r.def
	var slopes: Dictionary = {}
	var climb: int = int(TrackArea._f(d.track, "climb_max", 3.0))
	for s: int in range(-3, 4):
		var family: String = ["vertical_slope", "steep_slope", "gentle_slope", "straight", "gentle_slope", "steep_slope", "vertical_slope"][s + 3]
		var state: String = family_state(park, d, family) if (s <= climb if at_front else -s <= climb) else "hidden"
		if state != "hidden":
			slopes[s] = _state(state, family)
	var banks: Dictionary = {}
	for b: int in range(-2, 3):
		if bank_allowed(d, b):
			banks[b] = _state("ok", "")
	var sizes: Dictionary = {}
	for size: String in ["tight", "small", "medium", "large"]:
		if size_allowed(d, size) and TrackCatalog.piece("curve_%s_r" % size) != null:
			sizes[size] = _state(family_state(park, d, "curve_" + size), "curve_" + size)
	var turns: Dictionary = {0: _state("ok", "")}
	if not sizes.is_empty():
		turns[-1] = _state("ok", "")
		turns[1] = _state("ok", "")
	var modifiers: Dictionary = {}
	for mod: String in ["lift", "brake", "block", "launch", "photo"]:
		var family: String = modifier_family(mod)
		var state: String = family_state(park, d, family)
		if mod == "launch" and not modifier_fits(d, TrackCatalog.piece("straight"), true, "launch"):
			state = "hidden"
		if state != "hidden":
			modifiers[mod] = _state(state, family)
	var elements: Array = []
	var t: TrackRide = r.track
	var e: Dictionary = t.end_state(at_front)
	var limit: float = TrackArea._f(d.track, "max_height", 1000.0)
	var room: int = floori(limit - (float(int(e["z"])) - t.bottom()) + 0.01)
	for element: String in ELEMENTS:
		var state: String = family_state(park, d, element_family(element))
		if state == "hidden":
			continue
		var item: Dictionary = {"id": element, "name": family_name(element), "state": state, "text": _reason(state, element)}
		var p: TrackPiece = TrackCatalog.piece(str(ELEMENT_SAMPLES.get(element, "")))
		if state == "ok" and p != null and p.top > float(room) + 0.01:
			item["state"] = "too_tall"
			item["text"] = "Too tall here: %d m %s, %d m left" % [ceili(p.top - 0.01), family_name(element).to_lower(), maxi(0, room)]
		if state == "ok" and element == "tilt":
			var off: Array = _tilt_off(t, at_front)
			if not off.is_empty():
				item["state"] = off[0]
				item["text"] = off[1]
		elements.append(item)
	return {"slopes": slopes, "banks": banks, "turns": turns, "sizes": sizes, "modifiers": modifiers, "elements": elements}


static func _state(state: String, family: String) -> Dictionary:
	return {"state": state, "text": _reason(state, family)}


## Why the trapdoor cannot go on this end, as [state, words], or [] when it
## can. The rules are TrackArea's: built at the front end only, so it tips
## the way trains run; one a ride; the type's longest train must fit on it.
## The end need not be level: the builder levels it first. Pure.
static func _tilt_off(t: TrackRide, at_front: bool) -> Array:
	if not at_front:
		return ["back_end", "The trapdoor goes on the front end of the track."]
	if t.has_tilt():
		return ["one_tilt", "This ride has its trapdoor already. One a ride."]
	if not t.tilt_fits_train():
		return ["train_long", "The longest train is too long for a trapdoor."]
	return []


static func _reason(state: String, family: String) -> String:
	match state:
		"research":
			return "Needs research: %s." % family_name(family)
		"not_in_park":
			return "Not available in this park: %s." % family_name(family)
	return ""


# Build point --------------------------------------------------------------------

## Where the build point is: {"pos": Vector3, "dir": int, "slope": int,
## "bank": int, "height": float, "closed": bool}
static func build_point(park: Park, ride_id: int, at_front: bool) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.track == null or r.track.segments.is_empty():
		return {}
	var t: TrackRide = r.track
	var e: Dictionary = t.end_state(at_front)
	var pos: Vector3 = t.end_position(at_front)
	var ground: float = park.world.ground_at(pos.x, pos.z) if park.world != null and park.world.width > 0 else 0.0
	return {"pos": pos, "dir": int(e["dir"]), "slope": int(e["slope"]), "bank": int(e["bank"]), "height": pos.y - ground, "closed": t.is_circuit_complete()}


# Closing the circuit -----------------------------------------------------------

## A track_batch command that closes the circuit, or an empty dictionary.
##
## The search (TrackCloser, see find_route) runs at once here. The track tool
## runs a TrackCloser a slice per frame instead and builds the same command
## from its route (route_command). Pure: it reads the world and changes
## nothing.
static func close_circuit(park: Park, ride_id: int) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id)
	# A shuttle never closes: it is done with TrackArea.track_finish.
	if r == null or r.track == null or r.track.is_circuit_complete() or r.track.segments.size() < 1 or r.track.shuttle():
		return {}
	# A line closes with the far station, once it runs level.
	if r.track.line:
		return line_close(r)
	return route_command(park, ride_id, find_route(park, r, r.id))


## The command that ends a line with its far station, once it runs level, or
## an empty dictionary.
static func line_close(r: Ride) -> Dictionary:
	var e: Dictionary = r.track.end_state(true)
	if r.track.front_count < 1 or int(e["slope"]) != 0 or int(e["bank"]) != 0:
		return {}
	return TrackArea.track_build(r.id, true, "platform")


## The track_batch that builds a closing route from the front end, or an
## empty dictionary for none. A brake in the run of brakes that ends the
## route at the station is set to CLOSE_FINAL_BRAKE, any other to
## CLOSE_BRAKE_SPEED.
static func route_command(park: Park, ride_id: int, route: PackedStringArray) -> Dictionary:
	var r: Ride = park.rides.ride(ride_id)
	if r == null or r.track == null or route.is_empty():
		return {}
	var commands: Array = []
	var speeds: PackedInt32Array = route_brakes(r.track, route)
	for i: int in range(route.size() - 1, -1, -1):
		var parts: PackedStringArray = route[i].split(":")
		var modifier: String = parts[1] if parts.size() > 1 else ""
		var build: Dictionary = TrackArea.track_build(ride_id, true, parts[0], modifier, speeds[i])
		# Marks the piece as Close's (TrackSegment.origin).
		build["close"] = true
		commands.insert(0, build)
	return TrackArea.track_batch(ride_id, commands)


## The brake speed a route item asks for, in tenths of m/s: "straight:brake:85"
## is a trim brake at 8.5 m/s, held to 1 m/s to TrackArea.MAX_BRAKE. -1 for
## an item that names no speed: its brake gets the speed route_brakes gives
## the brakes of a way home. Pure.
static func trim_of(item: String) -> int:
	var parts: PackedStringArray = item.split(":")
	if parts.size() < 3 or parts[1] != "brake" or not parts[2].is_valid_int():
		return -1
	return clampi(int(parts[2]), 10, TrackArea.MAX_BRAKE)


## The brake speeds of a route from the front end of t, in tenths of m/s, as
## route_command sets them: a trim brake at its own speed (trim_of), the run
## of brakes that ends the route at the station (on a track with no back
## end) at CLOSE_FINAL_BRAKE, any other brake at CLOSE_BRAKE_SPEED; 0 for a
## piece with no brake. Pure.
static func route_brakes(t: TrackRide, route: PackedStringArray) -> PackedInt32Array:
	var speeds: PackedInt32Array = PackedInt32Array()
	speeds.resize(route.size())
	var final: bool = t.back_count == 0
	for i: int in range(route.size() - 1, -1, -1):
		var parts: PackedStringArray = route[i].split(":")
		var brake: bool = parts.size() > 1 and parts[1] == "brake"
		var trim: int = trim_of(route[i])
		final = final and brake and trim < 0
		if brake:
			speeds[i] = trim if trim >= 0 else roundi((CLOSE_FINAL_BRAKE if final else CLOSE_BRAKE_SPEED) * 10.0)
	return speeds


## The piece ids of a closing route from the front end, or none. An id with
## ":brake" after it is a straight with a brake (see route_command), one with
## ":lift" a climb on the chain. The whole search of TrackCloser, at once:
## gentle_first false gives the shortest route only, as found. All prefer to
## stay clear of paths and of the station's sides, where the entrance and
## exit go, and to leave open the walk from the station to the paths.
static func find_route(park: Park, r: Ride, ride_id: int, gentle_first: bool = true) -> PackedStringArray:
	if r == null or r.id != ride_id:
		return PackedStringArray()
	return TrackCloser.new(park, ride_id, gentle_first).run_all()


## True when the train takes every piece of the route within the limits at
## the speed it will have there, and gets over each.
static func _route_gentle(t: TrackRide, route: PackedStringArray, limits: Vector3) -> bool:
	var state: Vector4 = _start_state(t)
	var carry: float = t.end_carry()
	var carry2: float = carry * carry
	for item: String in route:
		var parts: PackedStringArray = item.split(":")
		var p: TrackPiece = TrackCatalog.piece(parts[0])
		if p == null:
			return false
		var mod: String = parts[1] if parts.size() > 1 else ""
		var trim2: float = _trim2(item)
		var after: Vector4 = _after(t, p, state, mod == "brake", mod == "lift", trim2)
		carry2 = _carry_after(p, mod, carry2)
		after.x = maxf(after.x, minf(carry2, trim2) if mod == "brake" else carry2)
		if after.x < CLOSE_MIN_SPEED * CLOSE_MIN_SPEED or _excess(_felt(p, state, after), limits) > 0.0:
			return false
		state = after
	return true


## What a rider feels on a piece, by forces(), at the speed the train has
## where it matters (see _check_v2), with 5 % to spare.
static func _felt(p: TrackPiece, state: Vector4, after: Vector4) -> Vector3:
	return p.forces(sqrt(_check_v2(p, state, after.x)) * 1.05)


## How far felt forces go past limits, in g, summed: 0 when inside.
static func _excess(felt: Vector3, limits: Vector3) -> float:
	return maxf(0.0, felt.x - limits.x) + maxf(0.0, felt.y - limits.y) + maxf(0.0, limits.z - felt.z)


## True when the route ends somewhere other than at the station (the back
## end's pieces come after it), or the train comes in slowly enough.
static func _arrives_safely(t: TrackRide, route: PackedStringArray) -> bool:
	return t.back_count > 0 or _route_arrival2(t, route) <= _safe_arrival2(t)


## How many brake straights in line with the station bring the train in
## slowly enough, by the same guess: each brakes over its 4 m, and the first
## also over half the train.
static func _tail_needed(t: TrackRide, route: PackedStringArray) -> int:
	var over: float = _route_arrival2(t, route) - _safe_arrival2(t)
	var per: float = 2.0 * TrackRide.BRAKE_DECEL * World.TILE
	var n: int = ceili((over - 2.0 * TrackRide.BRAKE_DECEL * 0.5 * t.train_length()) / per)
	return clampi(n, CLOSE_TAIL_MIN, CLOSE_TAIL_MAX)


## The speed squared a train arrives at the station with, without risking
## the platform end (DESIGN 9.12): the platform brakes at STATION_BRAKE and
## may be left at OVERRUN_SPEED; a margin keeps it well clear of that.
static func _safe_arrival2(t: TrackRide) -> float:
	var cap2: float = TrackRide.OVERRUN_SPEED * TrackRide.OVERRUN_SPEED + 2.0 * TrackRide.STATION_BRAKE * t.segments[0].length
	return 0.64 * cap2


## The speed squared at the end of a route from the front end, by the same
## guess as the search.
static func _route_arrival2(t: TrackRide, route: PackedStringArray) -> float:
	var state: Vector4 = _start_state(t)
	var carry: float = t.end_carry()
	var carry2: float = carry * carry
	for item: String in route:
		var parts: PackedStringArray = item.split(":")
		var p: TrackPiece = TrackCatalog.piece(parts[0])
		if p != null:
			var mod: String = parts[1] if parts.size() > 1 else ""
			var trim2: float = _trim2(item)
			state = _after(t, p, state, mod == "brake", mod == "lift", trim2)
			carry2 = _carry_after(p, mod, carry2)
			state.x = maxf(state.x, minf(carry2, trim2) if mod == "brake" else carry2)
	return state.x


## The speed squared a brake of a route item holds the train to, in (m/s)^2:
## its trim speed (trim_of), else CLOSE_BRAKE_SPEED.
static func _trim2(item: String) -> float:
	var trim: int = trim_of(item)
	var v: float = float(trim) / 10.0 if trim >= 0 else CLOSE_BRAKE_SPEED
	return v * v


## The speed squared the block brakes' drive tyres keep a train at after a
## piece of a route, from carry2 before it: kept along a level piece with no
## modifier or a trim brake, gone after any other (TrackRide.end_carry). Over
## a trim they push no faster than its set speed.
static func _carry_after(p: TrackPiece, mod: String, carry2: float) -> float:
	return carry2 if carry2 > 0.0 and (mod == "" or mod == "brake") and TrackRide.level_piece(p) else 0.0


## The state at the front end (see _after): the guessed speed, and the
## braking still to come when the track ends in brakes.
static func _start_state(t: TrackRide) -> Vector4:
	var v: float = t.end_speed()
	var last: TrackSegment = t.last_segment(true)
	if last == null or last.flags & TrackSegment.FLAG_BRAKE == 0:
		return Vector4(v * v, 0.0, 0.0, 1.0e9)
	var b: float = float(last.brake_speed if last.brake_speed > 0 else TrackRide.DEFAULT_BRAKE) / 10.0
	return Vector4(v * v, 0.5 * t.train_length(), b * b, 0.0)


## One piece of a route, for the middle of the train, where the ratings
## measure. A brake slows the train while any car is on it, so the middle
## brakes from half a train before a run of brakes to half a train after it.
## state and the result: x the speed squared; y the meters of braking still
## to come after a run; z that run's speed squared; w the meters the middle
## has gone since it last braked. Gravity, friction and drag act as usual.
## lift: the piece has the chain, which keeps the train at least at the lift
## speed. trim2: the speed squared a brake holds the train to, below 0 for
## CLOSE_BRAKE_SPEED.
static func _after(t: TrackRide, p: TrackPiece, state: Vector4, brake: bool, lift: bool = false, trim2: float = -1.0) -> Vector4:
	var out: float = state.x - 2.0 * (TrackRide.GRAVITY * p.rise + (t.friction + t.drag * state.x) * p.length)
	if lift:
		out = maxf(out, t.lift_speed * t.lift_speed)
	# Powered vehicles hold their speed. On the level a current pushes a slow
	# boat up to its speed, and the water brakes a fast one in proportion to
	# its extra speed (TrackRide.water_brake), here by v^2 in half meters.
	var d2: float = t.drive_speed * t.drive_speed
	if t.drive == "powered":
		out = d2
	elif t.drive == "current" and p.rise == 0:
		if state.x > d2:
			var pool: bool = p.family == "splash_pool"
			out = state.x
			var left: float = p.length
			while left > 0.0 and out > d2:
				var ds: float = minf(0.5, left)
				out = maxf(d2, out - 2.0 * TrackRide.water_brake(sqrt(out) - t.drive_speed, pool) * ds)
				left -= ds
		else:
			out = minf(d2, state.x + 2.0 * TrackRide.CURRENT_PUSH * p.length)
	elif t.drive == "" and p.family == "splash_pool":
		# A coaster's boats in a splash pool, by v^2 (TrackRide.SPLASH_HULL):
		# over the pool's length v^2 falls to e^(-2 k L) of itself.
		out *= exp(-2.0 * TrackRide.SPLASH_HULL * p.length)
	var decel2: float = 2.0 * TrackRide.BRAKE_DECEL
	var half: float = 0.5 * t.train_length()
	if brake:
		var slow2: float = trim2 if trim2 >= 0.0 else CLOSE_BRAKE_SPEED * CLOSE_BRAKE_SPEED
		if out > slow2:
			out = maxf(slow2, out - decel2 * (p.length + minf(half, state.w)))
		return Vector4(out, half, slow2, 0.0)
	var braked: float = minf(state.y, p.length)
	if braked > 0.0 and out > state.z:
		out = maxf(state.z, out - decel2 * braked)
	var since: float = 0.0
	if state.y < p.length:
		since = (state.w if state.y <= 0.0 else 0.0) + p.length - braked
	return Vector4(out, maxf(0.0, state.y - p.length), state.z, since)


## The speed squared to check a piece's forces at: where its strongest part
## begins, a quarter of the way in, after any braking still to come; or at
## its end, when that is faster.
static func _check_v2(p: TrackPiece, state: Vector4, out: float) -> float:
	var v2: float = state.x
	if state.y > 0.0 and v2 > state.z:
		v2 = maxf(state.z, v2 - 2.0 * TrackRide.BRAKE_DECEL * minf(state.y, 0.25 * p.length))
	return maxf(v2, out)


## The plain route with brakes on its last straights, as many as it takes to
## bring the train in slowly enough, when it ends at the station.
static func _brake_home(t: TrackRide, route: PackedStringArray) -> PackedStringArray:
	if route.is_empty() or t.back_count > 0:
		return route
	var out: PackedStringArray = route.duplicate()
	var i: int = out.size() - 1
	while i >= 0 and _route_arrival2(t, out) > _safe_arrival2(t):
		if out[i] == "straight":
			out[i] = "straight:brake"
		i -= 1
	return out


## One closing search run to its end (TrackCloser.Search), looking at no
## more than budget nodes, which it adds to spent[0]. gentle: banked curves
## and trim brakes may be used, forces at the speed the train will have
## there are weighed (see CLOSE_LIMITS), and the train must come into the
## station slowly enough. tail: the route stops that many tiles short of the
## station, in line with it, and those tiles must be clear for straights
## (the caller adds them as brakes). all_ways: a way into a place at the same
## cost as one already on the list is kept too, not only a cheaper one.
static func _search(park: Park, r: Ride, ride_id: int, gentle: bool, tail: int, budget: int, spent: PackedInt32Array, walk: Dictionary, all_ways: bool = false) -> PackedStringArray:
	if r == null or r.id != ride_id or r.track == null:
		return PackedStringArray()
	var shared: TrackCloser.Shared = TrackCloser.Shared.new(park, r, tail, CLOSE_MARGIN, {})
	shared.use_walk(walk)
	shared.build(1 << 30)
	var s: TrackCloser.Search = TrackCloser.Search.new(park, r, shared, gentle, false, gentle, false, tail, CLOSE_MAX_PIECES, all_ways, budget)
	while s.status != TrackCloser.Search.EMPTY:
		spent[0] += s.run(budget)
		if s.status == TrackCloser.Search.FOUND:
			return s.found
	return PackedStringArray()


## The piece ids from the front end to a node.
static func _route_to(moves: Array[TrackPiece], mods: PackedStringArray, n_move: PackedInt32Array, n_parent: PackedInt32Array, node: int) -> PackedStringArray:
	var route: PackedStringArray = PackedStringArray()
	var at: int = node
	while at > 0:
		var mod: String = mods[n_move[at]]
		route.insert(0, moves[n_move[at]].id + (":" + mod if mod != "" else ""))
		at = n_parent[at]
	return route


## Makes a node's clearance boxes, from its piece and its parent's end, and
## the tiles they cover.
static func _ready(moves: Array[TrackPiece], n_move: PackedInt32Array, n_parent: PackedInt32Array, n_x: PackedInt32Array, n_y: PackedInt32Array, n_dir: PackedInt32Array, n_z: PackedInt32Array, node: int, above: float, below: float, hang: bool, n_boxes: Array[Array], n_rect: PackedInt32Array) -> void:
	var par: int = n_parent[node]
	var boxes: Array = TrackSegment.boxes_for(moves[n_move[node]], Vector2i(n_x[par], n_y[par]), n_dir[par], n_z[par], above, below, hang)
	n_boxes[node] = boxes
	var rc: Vector4i = _rect(boxes)
	n_rect[node * 4] = rc.x
	n_rect[node * 4 + 1] = rc.y
	n_rect[node * 4 + 2] = rc.z
	n_rect[node * 4 + 3] = rc.w


## Tiles a closing route should not cross low when it has a choice: paths
## and the tiles next to them, and two rows each side of the station's
## platform, where the entrance, the exit and their paths go.
static func _keep_clear(park: Park, t: TrackRide, lo: Vector2i, hi: Vector2i) -> Dictionary:
	var keep: Dictionary = {}
	var w: World = park.world
	for y: int in range(lo.y, hi.y + 1):
		for x: int in range(lo.x, hi.x + 1):
			var tile: Vector2i = Vector2i(x, y)
			if not w.in_map(tile) or w.paths.ids_at(tile).is_empty():
				continue
			keep[tile] = true
			for k: int in 4:
				keep[tile + World.DIRS[k]] = true
	var fwd: Vector2i = World.DIRS[t.station_dir]
	var side: Vector2i = World.DIRS[(t.station_dir + 1) % 4]
	for i: int in t.station_length:
		for k: int in [-2, -1, 1, 2]:
			keep[t.station_tile + fwd * i + side * k] = true
	return keep


## True when a piece runs low over a tile to keep clear.
static func _near(park: Park, keep: Dictionary, boxes: Array) -> bool:
	for box: Variant in boxes:
		var b: Array = box
		var tile: Vector2i = Vector2i(int(b[0]), int(b[1]))
		if keep.has(tile) and int(b[4]) < park.world.tile_top(tile) + CLOSE_NEAR_HEIGHT:
			return true
	return false


## The tiles of the shortest walk over free ground from beside the station's
## platform, on either side, to a tile with a path, that tile left out: the
## way guests will come. {} when no path is within CLOSE_WALK_REACH steps.
## Pure: one breadth-first walk over a window around the station (see
## TrackCloser.Walk, which can do it a few rows at a time).
static func _walkway(park: Park, t: TrackRide) -> Dictionary:
	var walk: TrackCloser.Walk = TrackCloser.Walk.new(park, t)
	while not walk.done:
		walk.step(1 << 20)
	return walk.result


## True when a path could go on the tile: the park's land, no water, and
## nothing in a path's head room.
static func _walkable(w: World, tile: Vector2i) -> bool:
	if not w.in_map(tile) or not w.is_owned(tile) or w.is_water(tile):
		return false
	return w.element_blocker(tile, w.tile_low(tile), w.tile_top(tile) + PathNode.CLEARANCE).is_empty()


## True when a piece runs low enough over the walkway to block a path there.
static func _walls(park: Park, walk: Dictionary, boxes: Array) -> bool:
	if walk.is_empty():
		return false
	for box: Variant in boxes:
		var b: Array = box
		var tile: Vector2i = Vector2i(int(b[0]), int(b[1]))
		if walk.has(tile) and int(b[2]) < park.world.tile_top(tile) + PathNode.CLEARANCE:
			return true
	return false


static func _key(x: int, y: int, dir: int, z: int, slope: int, bank: int) -> int:
	return ((((((x + 2048) * 4096 + (y + 2048)) * 4 + dir) * 512 + (z + 256)) * 8 + (slope + 4)) * 8) + (bank + 4)


## Flat pieces needed from each (tile, heading) to reach the goal, by a
## backward breadth-first walk over pieces that start on the map. -1 where
## it cannot be reached in the window.
static func _guide(world: World, flat: Array[TrackPiece], lo: Vector2i, w: int, h: int, goal: Vector2i, goal_dir: int) -> PackedInt32Array:
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(w * h * 4)
	dist.fill(-1)
	var queue: PackedInt32Array = PackedInt32Array()
	var gx: int = goal.x - lo.x
	var gy: int = goal.y - lo.y
	if gx < 0 or gy < 0 or gx >= w or gy >= h:
		return dist
	var first: int = (gy * w + gx) * 4 + goal_dir
	dist[first] = 0
	queue.append(first)
	var head: int = 0
	while head < queue.size():
		var s: int = queue[head]
		head += 1
		var d2: int = s % 4
		var cell: int = s / 4
		var x2: int = cell % w
		var y2: int = cell / w
		for p: TrackPiece in flat:
			var d1: int = posmod(d2 - p.turn, 4)
			var fwd: Vector2i = World.DIRS[d1]
			var right: Vector2i = World.DIRS[(d1 + 1) % 4]
			var x1: int = x2 - fwd.x * p.next_tile.x - right.x * p.next_tile.y
			var y1: int = y2 - fwd.y * p.next_tile.x - right.y * p.next_tile.y
			if x1 < 0 or y1 < 0 or x1 >= w or y1 >= h or not world.in_map(Vector2i(lo.x + x1, lo.y + y1)):
				continue
			var i1: int = (y1 * w + x1) * 4 + d1
			if dist[i1] >= 0:
				continue
			dist[i1] = dist[s] + 1
			queue.append(i1)
	return dist


## vert: the slope pieces it takes at least to reach the goal's height and
## slope (_vert), -1 when it never can, -2 when not known.
static func _estimate(guide: PackedInt32Array, lo: Vector2i, w: int, h: int, x: int, y: int, dir: int, dz: int, dslope: int, dbank: int, vert: int = -2) -> int:
	if vert == -1:
		return CLOSE_MAX_PIECES + 8
	var gx: int = x - lo.x
	var gy: int = y - lo.y
	var base: int = 30
	if gx >= 0 and gy >= 0 and gx < w and gy < h:
		var v: int = guide[(gy * w + gx) * 4 + dir]
		if v >= 0:
			base = v
	var extra: int = 0
	if dz != 0:
		extra += 2
	if dslope != 0:
		extra += 1
	if dbank != 0:
		extra += 1
	# A small height to lose or gain can take more slope pieces than the
	# way home has tiles: then those count.
	return maxi(base + extra, vert + (1 if dbank != 0 else 0))


## The fewest slope pieces among moves that take the track from each height
## above the goal, within span, and slope to the goal's height and slope:
## index (dz + span) * 7 + slope + 3, -1 where no run of them can. A backward
## breadth-first walk; pieces that keep height and slope are left out.
static func _climbs(moves: Array[TrackPiece], span: int, goal_slope: int) -> PackedInt32Array:
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize((2 * span + 1) * 7)
	dist.fill(-1)
	if absi(goal_slope) > 3:
		return dist
	# Only pieces that change the height or the slope count.
	var useful: Array[TrackPiece] = []
	for p: TrackPiece in moves:
		if not (p.rise == 0 and p.slope_in == p.slope_out) and absi(p.slope_in) <= 3 and not useful.has(p):
			useful.append(p)
	var first: int = span * 7 + goal_slope + 3
	dist[first] = 0
	var queue: PackedInt32Array = PackedInt32Array([first])
	var head: int = 0
	while head < queue.size():
		var s: int = queue[head]
		head += 1
		var dz2: int = s / 7 - span
		var slope2: int = s % 7 - 3
		for p: TrackPiece in useful:
			if p.slope_out != slope2:
				continue
			var dz1: int = dz2 - p.rise
			if absi(dz1) > span:
				continue
			var i1: int = (dz1 + span) * 7 + p.slope_in + 3
			if dist[i1] >= 0:
				continue
			dist[i1] = dist[s] + 1
			queue.append(i1)
	return dist


## The entry of _climbs for a height above the goal and a slope: -1 when no
## run of pieces reaches the goal, -2 when outside the table.
static func _vert(climbs: PackedInt32Array, span: int, dz: int, slope: int) -> int:
	if absi(dz) > span or absi(slope) > 3:
		return -2
	return climbs[(dz + span) * 7 + slope + 3]


static func _push(buckets: Array[PackedInt32Array], f: int, node: int) -> void:
	var at: int = clampi(f, 0, 255)
	while buckets.size() <= at:
		buckets.append(PackedInt32Array())
	buckets[at].append(node)


## Lowest f first; newest first inside a bucket, which dives toward the goal.
static func _pop(buckets: Array[PackedInt32Array]) -> int:
	for i: int in buckets.size():
		var list: PackedInt32Array = buckets[i]
		if not list.is_empty():
			var node: int = list[list.size() - 1]
			list.remove_at(list.size() - 1)
			buckets[i] = list
			return node
	return -1


## The node's own piece is clear of the built track, the rest of its route
## and the world. rects holds the tiles each node covers (see _rect), so the
## route's pieces far from this one are skipped. seen keeps the world's
## answer for each box, since many nodes cover the same places and the
## world does not change during a search.
static func _node_clear(park: Park, ride_id: int, own: Dictionary, node: int, parent: PackedInt32Array, boxes: Array[Array], rects: PackedInt32Array, seen: Dictionary) -> bool:
	var w: World = park.world
	var mine: Array = boxes[node]
	for box: Variant in mine:
		var b: Array = box
		var tile: Vector2i = Vector2i(int(b[0]), int(b[1]))
		var from: int = maxi(0, int(b[2]))
		var to: int = int(b[3])
		if int(b[4]) < 0 or to > World.MAX_BOX or not w.in_map(tile):
			return false
		var list: PackedInt32Array = own.get(tile, PackedInt32Array())
		var i: int = 0
		while i < list.size():
			if list[i] < to and from < list[i + 1]:
				return false
			i += 2
	var k: int = node * 4
	var at: int = parent[node]
	while at > 0:
		var a: int = at * 4
		if rects[a] <= rects[k + 2] and rects[k] <= rects[a + 2] and rects[a + 1] <= rects[k + 3] and rects[k + 1] <= rects[a + 3]:
			for box: Variant in mine:
				var b: Array = box
				for other: Variant in boxes[at]:
					var o: Array = other
					if int(o[0]) == int(b[0]) and int(o[1]) == int(b[1]) and maxi(0, int(o[2])) < int(b[3]) and maxi(0, int(b[2])) < int(o[3]):
						return false
		at = parent[at]
	for box: Variant in mine:
		var b: Array = box
		var tile: Vector2i = Vector2i(int(b[0]), int(b[1]))
		var rail: int = int(b[4])
		var low: int = maxi(0, int(b[2]))
		if rail >= w.tile_top(tile):
			low = maxi(low, w.tile_top(tile))
		var key: int = (((tile.x + 2048) * 4096 + tile.y + 2048) * 512 + low) * 512 + int(b[3])
		if not seen.has(key):
			seen[key] = w.blocker(tile, low, int(b[3]), World.EL_TRACK, ride_id).is_empty()
		if not bool(seen[key]):
			return false
	return true


## The tiles a list of boxes covers: x0, y0, x1, y1. Empty (x0 > x1) for none.
static func _rect(boxes: Array) -> Vector4i:
	var out: Vector4i = Vector4i(1, 1, 0, 0)
	for box: Variant in boxes:
		var b: Array = box
		var x: int = int(b[0])
		var y: int = int(b[1])
		if out.x > out.z:
			out = Vector4i(x, y, x, y)
		else:
			out = Vector4i(mini(out.x, x), mini(out.y, y), maxi(out.z, x), maxi(out.w, y))
	return out
