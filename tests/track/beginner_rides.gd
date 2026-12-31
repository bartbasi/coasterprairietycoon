# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The beginner coasters of tests/track/beginner_eval.gd, built the same way
## from the same seed (a copy of its _one and its helpers, so the eval stays
## as it is), for pictures: make(n, type) is {"park", "ride", "shape"}, or
## {"closed": false, ...} where the station or the climb does not go in.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


static func make(n: int, type: String) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 104729 * (n + 1)
	var p: Park = Fx.park(160, 12)
	var id: int = Fx.start(p, 80, 80, 12, 1, 6, type)
	if id == 0:
		return {"closed": false, "why": "station"}
	var r: Ride = p.rides.ride(id)
	var shape: PackedStringArray = PackedStringArray()
	var chain: bool = _ok(p, r, "chain_lift")
	var steep: bool = _ok(p, r, "steep_slope") and rng.randf() < 0.3
	# A launched type with no chain starts with its launch.
	if not chain and _ok(p, r, "launch"):
		var launches: Array = []
		for k: int in rng.randi_range(3, 6):
			launches.append("straight:launch")
		_build(p, r, launches)
		shape.append("launch x%d" % launches.size())
	# The climb, and how much of it has the chain: one piece shorter at a
	# time while it is too high for the type.
	var ups: int = rng.randi_range(2, 6)
	var mode: int = rng.randi_range(0, 2)
	var pick: float = rng.randf()
	var climb: Array = []
	var chained: int = 0
	while true:
		climb = ["slope_0_1"]
		if steep and ups >= 4:
			climb.append("slope_1_2")
			for k: int in ups - 4:
				climb.append("slope_2_2")
			climb.append("slope_2_1")
		else:
			for k: int in ups - 2:
				climb.append("slope_1_1")
		climb.append("slope_1_0")
		chained = 0
		if chain:
			chained = climb.size() if mode == 0 else (1 + int(pick * float(climb.size() - 1)) if mode == 1 else 0)
		for k: int in climb.size():
			if k < chained:
				climb[k] = str(climb[k]) + ":lift"
		if _build(p, r, climb):
			break
		ups -= 1
		if ups < 2:
			return {"closed": false, "why": "climb", "shape": " ".join(shape)}
	shape.append("climb %d%s chain %d" % [climb.size(), " steep" if steep and ups >= 4 else "", chained])
	# The top: level, curved or missing.
	match rng.randi_range(0, 2):
		0:
			var flat: Array = ["straight"]
			if rng.randf() < 0.5:
				flat.append("straight")
			_build(p, r, flat)
			shape.append("top level")
		1:
			var turn: String = _curve(p, r, rng)
			if turn != "" and _build(p, r, [turn]):
				shape.append("top curved")
			else:
				shape.append("top missing")
		_:
			shape.append("top missing")
	_drop(p, r, steep)
	# The mix.
	var made: PackedStringArray = PackedStringArray()
	for k: int in rng.randi_range(3, 7):
		var what: String = _element(p, r, rng)
		if what != "":
			made.append(what)
	shape.append("then " + ",".join(made))
	return {"park": p, "ride": r, "shape": " ".join(shape)}


static func _ok(p: Park, r: Ride, family: String) -> bool:
	return TrackBuilder.family_state(p, r.def, family) == "ok"


## Builds the pieces in order at the front; when one is refused, takes back
## the ones this call built and returns false.
static func _build(p: Park, r: Ride, ids: Array) -> bool:
	var built: int = 0
	for item: Variant in ids:
		var parts: PackedStringArray = str(item).split(":")
		if TrackCatalog.piece(parts[0]) == null:
			break
		var res: CommandResult = p.execute(TrackArea.track_build(r.id, true, parts[0], parts[1] if parts.size() > 1 else "", 0))
		if not res.ok:
			break
		built += 1
	if built == ids.size():
		return true
	for k: int in built:
		p.execute(TrackArea.track_remove_last(r.id, true))
	return false


static func _curve(p: Park, r: Ride, rng: RandomNumberGenerator) -> String:
	var sizes: Array = r.def.track.get("curve_sizes", ["medium"])
	var size: String = str(sizes[rng.randi_range(0, sizes.size() - 1)])
	var id: String = "curve_%s_%s" % [size, "l" if rng.randf() < 0.5 else "r"]
	return id if TrackCatalog.piece(id) != null else ""


## Down to the station's height, gentle or steep.
static func _drop(p: Park, r: Ride, steep: bool) -> void:
	var z0: int = r.track.station_z
	var z: int = int(r.track.end_state(true)["z"])
	if z <= z0:
		return
	var first: Array = ["slope_0_m1", "slope_m1_m2"] if steep else ["slope_0_m1"]
	var last: Array = ["slope_m2_m1", "slope_m1_0"] if steep else ["slope_m1_0"]
	var mid: String = "slope_m2_m2" if steep else "slope_m1_m1"
	var ends: int = 0
	for id: Variant in first + last:
		ends += TrackCatalog.piece(str(id)).rise
	var step: int = TrackCatalog.piece(mid).rise
	var count: int = maxi(0, (z0 - z - ends) / step) if step < 0 else 0
	var down: Array = first.duplicate()
	for k: int in count:
		down.append(mid)
	down.append_array(last)
	if not _build(p, r, down) and steep:
		_drop(p, r, false)


## One part of the mix, built when it fits: its name, or "" when skipped.
static func _element(p: Park, r: Ride, rng: RandomNumberGenerator) -> String:
	var hand: String = "l" if rng.randf() < 0.5 else "r"
	var z0: int = r.track.station_z
	var z: int = int(r.track.end_state(true)["z"])
	var kinds: Array = ["hill", "curve", "curve", "straight"]
	if _ok(p, r, "helix"):
		kinds.append("helix")
	if _ok(p, r, "vertical_loop"):
		kinds.append("loop")
	if _ok(p, r, "inline_roll"):
		kinds.append("roll")
	if _ok(p, r, "corkscrew"):
		kinds.append("corkscrew")
	var kind: String = str(kinds[rng.randi_range(0, kinds.size() - 1)])
	var ids: Array = []
	match kind:
		"hill":
			var k: int = rng.randi_range(0, 2)
			ids = ["slope_0_1"]
			for i: int in k:
				ids.append("slope_1_1")
			ids.append_array(["slope_1_0", "slope_0_m1"])
			for i: int in k:
				ids.append("slope_m1_m1")
			ids.append("slope_m1_0")
		"curve":
			var c: String = _curve(p, r, rng)
			if c == "":
				return ""
			ids = [c]
			if rng.randf() < 0.4:
				ids.append(c)
		"straight":
			for i: int in rng.randi_range(1, 3):
				ids.append("straight")
		"helix":
			var way: String = "down" if z > z0 + 4 else "up"
			ids = ["bank_0_%s1" % hand, "helix_large_%s_%s_b1" % [hand, way], "bank_%s1_0" % hand]
		"loop":
			ids = ["loop_%s_%s" % ["large" if rng.randf() < 0.5 else "medium", hand]]
		"roll":
			ids = ["inline_roll_" + hand]
		"corkscrew":
			ids = ["corkscrew_" + hand]
	return kind if _build(p, r, ids) else ""


