# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ScenarioEditor
extends RefCounted
## The scenario editor without screens (DESIGN 4.3, UX 11.2): an editing
## session is a park on ScenarioDef.make_editor() with a ScenarioDraft in
## park.scenario.draft. Building and terrain are free (money is off), every
## item can be placed, the session owns every tile so the tools work
## anywhere, and time stands still (Park.tick does nothing but apply
## commands). The map, paths, rides, stalls, scenery and staff are the
## session's own objects, built with the normal tools; EditorArea holds the
## commands for the rest.
##
## to_scenario() turns a session into the same data as data/scenarios/
## (with the map drawn tile by tile, StartingPark explains the keys), and
## open() turns a scenario back into a session. problems() lists what blocks
## saving. test_play() starts the scenario as a player would, without saving.

@warning_ignore_start("integer_division")

const STEP_MAP: int = 1
const STEP_PARK: int = 2
const STEP_CONTENT: int = 3
const STEP_RULES: int = 4
const STEP_NAME: int = 5
const NEW_BASE: int = 12
## Far ceilings that keep a scenario file inside the loader's limits.
const MAX_RIDES: int = 256
const MAX_STALLS: int = 512
const MAX_STAFF: int = 512
## The loader reads at most this many entries in one list (DefLoader).
const MAX_LIST: int = 2000
const MAX_SCENERY: int = StartingPark.SCENERY_CHUNK * StartingPark.MAX_CHUNKS
## The id a draft that was never saved plays under.
const DRAFT_ID: String = "my_draft"


# Sessions ------------------------------------------------------------------------

## A new, empty session: a flat map w by h at NEW_BASE, no gate, no road,
## no land, default rules.
static func new_session(defs: DefLibrary, w: int, h: int, seed_value: int = 1) -> Park:
	var p: Park = Park.new(defs, seed_value)
	var size: Vector2i = Vector2i(clampi(w, ScenarioEditArea.MIN_MAP, World.MAX_SIZE), clampi(h, ScenarioEditArea.MIN_MAP, World.MAX_SIZE))
	_make_session(p)
	p.world.setup(size.x, size.y, NEW_BASE)
	p.world.set_owned_rect(Rect2i(Vector2i.ZERO, size), true)
	p.world.gate_tile = Vector2i(-1, -1)
	p.world.gate_dir = 0
	p.scenario.draft = ScenarioDraft.make(size.x, size.y)
	return p


## A session to edit an existing scenario: it starts as a player would get
## it (so the pre-built park is placed by the real rules), then becomes a
## session. A campaign scenario opens as a copy: its draft has no id.
static func open(defs: DefLibrary, def: ScenarioDef, seed_value: int = 1) -> Park:
	var p: Park = Park.new(defs, seed_value)
	p.scenario.start(p, def)
	var d: ScenarioDraft = ScenarioDraft.new()
	d.id = def.id if def.custom else ""
	d.name = ScenarioDraft.clean_text(def.name, ScenarioDraft.MAX_NAME)
	d.blurb = ScenarioDraft.clean_text(def.blurb, ScenarioDraft.MAX_BLURB)
	for key: String in ["start_month", "cash", "guest_cash_min", "guest_cash_max", "entrance_fee", "guest_limit", "park_rating",
			"loan", "max_loan", "loan_rate", "difficulty"]:
		var r: Array = ScenarioDraft.rule_range(key)
		d.rules[key] = clampi(int(def.get(key)), int(r[1]), int(r[2]))
	for key: String in ScenarioDraft.BOOL_RULES:
		d.rules[key] = 1 if bool(def.get(key)) else 0
	d.rules["fee_factor"] = SimRead.int_at(def.existing, "fee_factor", 0, StartingPark.MAX_FACTOR, 0)
	d.admission = def.admission if ScenarioDraft.ADMISSIONS.has(def.admission) else "rides"
	d.climate = def.climate if ScenarioDraft.CLIMATES.has(def.climate) else ""
	d.objective = def.objective.duplicate(true)
	for m: Dictionary in def.milestones:
		d.milestones.append(m.duplicate(true))
	d.vip = def.vip.duplicate(true)
	d.available = def.available.duplicate()
	d.research = def.research.duplicate()
	var w: World = p.world
	d.width = w.width
	d.height = w.height
	d.owned = PackedInt32Array()
	d.sale = PackedInt32Array()
	for i: int in w.width * w.height:
		d.owned.append(int(w.owned[i]))
		d.sale.append(0 if w.owned[i] == 1 else w.sale[i])
	for pair: Array in p.scenario.start_rides:
		var entry: Dictionary = pair[1]
		d.rides[int(pair[0])] = {
			"state": SimRead.text_at(entry, "state", "open") if ScenarioDraft.RIDE_STATES.has(SimRead.text_at(entry, "state", "open")) else "open",
			"age_months": SimRead.int_at(entry, "age_months", 0, Ride.MAX_AGE_START, 0),
			"condition": SimRead.int_at(entry, "condition", 0, 100, 100),
			"price_factor": SimRead.int_at(entry, "price_factor", 0, StartingPark.MAX_FACTOR, 0),
		}
	for pair: Array in p.scenario.start_stalls:
		d.stalls[int(pair[0])] = {"price_factor": SimRead.int_at(pair[1], "price_factor", 0, StartingPark.MAX_FACTOR, 0)}
	var litter: Dictionary = SimRead.dict_at(def.existing, "litter")
	d.litter_count = SimRead.int_at(litter, "count", 0, ScenarioDraft.MAX_LITTER, 0)
	d.litter_seed = SimRead.int_at(litter, "seed", 0, 2147483647, 1)
	var crowd: Dictionary = SimRead.dict_at(def.existing, "guests")
	d.guest_count = SimRead.int_at(crowd, "count", 0, StartingPark.MAX_START_GUESTS, 0)
	d.guest_lost = SimRead.int_at(crowd, "lost", 0, 100, 0)
	d.guest_seed = SimRead.int_at(crowd, "seed", 0, 2147483647, 1)
	_make_session(p)
	w.set_owned_rect(Rect2i(0, 0, w.width, w.height), true)
	w.sale.fill(0)
	w.land_version += 1
	p.scenario.draft = d
	return p


static func _make_session(p: Park) -> void:
	p.scenario.def = p.defs.scenario(ScenarioDef.EDITOR_ID)
	p.scenario.outcome = ScenarioState.Outcome.PLAYING
	p.scenario.park_open = false
	p.scenario.milestones_done = []
	p.finance.enabled = false
	# Tunnels may be built while making any scenario. problems() asks for
	# the underground rule when the park has some.
	p.world.underground = true


static func is_session(park: Park) -> bool:
	return park.scenario.def != null and park.scenario.def.editor and park.scenario.draft != null


# Content ----------------------------------------------------------------------------

## The items step 3 offers, sorted: ride and coaster types, stalls, shops
## and facilities, track features (families), scenery themes as one item
## each ("theme_" and the theme, Research.THEME_NAMES), and the scenery and
## path items that belong to no theme.
static func content_ids(defs: DefLibrary) -> PackedStringArray:
	return _content(defs, false)


## content_ids() and every themed scenery piece too: a scenario may name a
## piece on its own (it stays open while its theme is researchable), and
## such a list is read and written back as it is.
static func known_content_ids(defs: DefLibrary) -> PackedStringArray:
	return _content(defs, true)


static func _content(defs: DefLibrary, pieces: bool) -> PackedStringArray:
	var seen: Dictionary[String, bool] = {}
	for table: Dictionary in [defs.rides, defs.stalls]:
		for key: Variant in table.keys():
			seen[str(key)] = true
	for key: Variant in defs.scenery.keys():
		var theme: String = (defs.scenery[key] as SceneryDef).theme
		if Research.THEME_TIERS.has(theme):
			seen[Research.THEME_PREFIX + theme] = true
			if pieces:
				seen[str(key)] = true
		else:
			seen[str(key)] = true
	var ride_ids: Array = defs.rides.keys()
	ride_ids.sort()
	for ride_id: Variant in ride_ids:
		var families: Variant = defs.rides[ride_id].track.get("families")
		if families is Array:
			for f: Variant in families:
				if f is String:
					seen[f] = true
	var out: PackedStringArray = PackedStringArray(seen.keys())
	out.sort()
	return out


# The scenario data -------------------------------------------------------------------

## The session as scenario data, the shape of a data/scenarios/ file. Pure.
static func to_scenario(park: Park) -> Dictionary:
	var d: ScenarioDraft = park.scenario.draft
	var w: World = park.world
	var out: Dictionary = {
		"id": d.id if d.id != "" else DRAFT_ID, "name": d.name, "blurb": d.blurb, "difficulty": d.rule("difficulty"),
		"map_size": [w.width, w.height], "admission": d.admission, "climate": d.climate,
		"available": Array(d.available), "research": Array(d.research),
		"objective": d.objective.duplicate(true), "milestones": d.milestones.duplicate(true),
	}
	for key: String in ["start_month", "cash", "guest_cash_min", "guest_cash_max", "entrance_fee", "guest_limit", "park_rating", "loan", "max_loan", "loan_rate"]:
		out[key] = d.rule(key)
	for key: String in ScenarioDraft.BOOL_RULES:
		out[key] = d.rule(key) == 1
	# Older scenario files have no underground switch: leave it out while off.
	if not bool(out["underground"]):
		out.erase("underground")
	if not d.vip.is_empty():
		out["vip"] = d.vip.duplicate(true)
	out["map"] = _map_data(park)
	out["existing"] = _existing_data(park)
	return out


## The map part of to_scenario(): the grids (corners, water, paint, owned
## and for sale land, rows of SaveCodec.rle), the gate, the road strokes,
## the arrival point and the scenery. For the small map picture. Pure.
static func map_data(park: Park) -> Dictionary:
	return _map_data(park)


static func _map_data(park: Park) -> Dictionary:
	var d: ScenarioDraft = park.scenario.draft
	var w: World = park.world
	var paint_values: PackedInt32Array = PackedInt32Array()
	for i: int in w.width * w.height:
		paint_values.append(int(w.paint[i]))
	var map: Dictionary = {
		"corners": StartingPark.to_rows(w.corners, w.width + 1),
		"water_tiles": StartingPark.to_rows(w.water, w.width),
		"paint_tiles": StartingPark.to_rows(paint_values, w.width),
		"owned_tiles": StartingPark.to_rows(d.owned, w.width),
		"sale_tiles": StartingPark.to_rows(d.sale, w.width),
		"road": _strokes(w, true),
	}
	if w.in_map(w.gate_tile):
		var gate_node: PathNode = w.paths.node(w.gate_node)
		map["gate"] = {"x": w.gate_tile.x, "y": w.gate_tile.y, "dir": w.gate_dir, "z": gate_node.z if gate_node != null else w.tile_low(w.gate_tile)}
	var arrival: PathNode = w.paths.node(w.arrival_node)
	if arrival != null:
		map["arrival"] = [arrival.tile.x, arrival.tile.y]
	var chunks: Array = []
	var chunk: Array = []
	for id: int in w.scenery_ids:
		var s: Dictionary = w.scenery[id]
		var tile: Vector2i = s["tile"]
		var entry: Array = [str(s["def"]), tile.x, tile.y, int(s["rot"]), int(s["z"]), int(s["to"])]
		# An edge piece keeps its side and level, a roof on walls its level
		# (StartingPark.map_scenery). Whole tile items stay six values.
		if s.has("face"):
			entry.append({"side": int(s["edge"]), "level": int(s["level"]), "face": int(s["face"])})
		elif s.has("edge"):
			entry.append({"side": int(s["edge"]), "level": int(s["level"])})
		elif int(s.get("roof", 0)) >= 1:
			entry.append({"roof": int(s["roof"])})
		chunk.append(entry)
		if chunk.size() >= StartingPark.SCENERY_CHUNK:
			chunks.append(chunk)
			chunk = []
	if not chunk.is_empty():
		chunks.append(chunk)
	map["scenery"] = chunks
	return map


## Path pieces as strokes that link them again in order: each link between
## two pieces of the same kind and style is in exactly one stroke as two
## tiles in a row. roads true for the public road, else every other path
## piece but the gate's. Tiles are [x, y, z, slope].
static func _strokes(w: World, roads: bool) -> Array:
	var out: Array = []
	var used: Dictionary[Vector2i, bool] = {}
	var placed: Dictionary[int, bool] = {}
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if not _stroke_node(w, n, roads):
			continue
		for dir: int in 4:
			var next_id: int = n.links[dir]
			if not _joins(w, n, next_id, roads, used):
				continue
			var chain: Array = [_tile_of(n)]
			placed[n.id] = true
			var at: PathNode = n
			while next_id != 0:
				used[Vector2i(mini(at.id, next_id), maxi(at.id, next_id))] = true
				at = w.paths.node(next_id)
				chain.append(_tile_of(at))
				placed[at.id] = true
				next_id = 0
				for d2: int in 4:
					if _joins(w, at, at.links[d2], roads, used):
						next_id = at.links[d2]
						break
			out.append({"tiles": chain, "kind": _kind_name(n), "style": n.style} if not roads else chain)
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if _stroke_node(w, n, roads) and not placed.has(id):
			out.append({"tiles": [_tile_of(n)], "kind": _kind_name(n), "style": n.style} if not roads else [_tile_of(n)])
	return out


## Links between path pieces of another kind or style (a queue that meets
## a path from the side): no stroke can make them, so they are listed.
static func _cross_links(w: World) -> Array:
	var out: Array = []
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if not _stroke_node(w, n, false):
			continue
		for dir: int in 4:
			var m: PathNode = w.paths.node(n.links[dir])
			if m != null and m.id > n.id and _stroke_node(w, m, false) and (m.kind != n.kind or m.style != n.style):
				out.append([[n.tile.x, n.tile.y, n.z], [m.tile.x, m.tile.y, m.z]])
	return out


static func _stroke_node(w: World, n: PathNode, roads: bool) -> bool:
	if n == null or n.id == w.gate_node:
		return false
	return (n.kind == PathNode.KIND_ROAD) == roads


static func _joins(w: World, n: PathNode, other_id: int, roads: bool, used: Dictionary[Vector2i, bool]) -> bool:
	if other_id == 0 or used.has(Vector2i(mini(n.id, other_id), maxi(n.id, other_id))):
		return false
	var m: PathNode = w.paths.node(other_id)
	return _stroke_node(w, m, roads) and m.kind == n.kind and m.style == n.style


static func _tile_of(n: PathNode) -> Array:
	return [n.tile.x, n.tile.y, n.z, n.slope]


static func _kind_name(n: PathNode) -> String:
	return "queue" if n.kind == PathNode.KIND_QUEUE else "path"


static func _existing_data(park: Park) -> Dictionary:
	var d: ScenarioDraft = park.scenario.draft
	var w: World = park.world
	var flat: Array = []
	var tracked: Array = []
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null or r.demolish_pending:
			continue
		var s: Dictionary = d.ride_settings(id)
		var e: Dictionary = {"def": r.def.id, "name": r.name, "state": str(s["state"])}
		if int(s["age_months"]) > 0:
			e["age_months"] = int(s["age_months"])
		if int(s["condition"]) != 100:
			e["condition"] = int(s["condition"])
		if int(s["price_factor"]) > 0:
			e["price_factor"] = int(s["price_factor"])
		elif r.price_set_by_player:
			e["price"] = r.price
		var settings: Dictionary = {}
		if r.track == null:
			if ["timed", "power", "boat_hire"].has(r.def.mode):
				settings["duration_s"] = r.duration_s
			# A timed ride's program (FEATURES F2), only when not Normal, so
			# exports without one stay as they were.
			if r.def.mode == "power" or (r.def.mode == "timed" and r.power != 3):
				settings["power"] = r.power
			if r.boats != null:
				settings["boats"] = r.boats.count()
		else:
			settings["laps"] = r.laps
		settings["min_wait_s"] = r.min_wait_s
		settings["max_wait_s"] = r.max_wait_s
		settings["load_rule"] = r.load_rule
		settings["inspect_days"] = r.inspect_days
		e["settings"] = settings
		for which: String in ["entrance", "exit"]:
			var tile: Vector2i = r.entrance if which == "entrance" else r.exit
			if tile.x >= 0:
				e[which] = [tile.x, tile.y, r.entrance_dir if which == "entrance" else r.exit_dir]
		if r.track == null:
			e["x"] = r.tile.x
			e["y"] = r.tile.y
			e["rot"] = r.rot
			flat.append(e)
			continue
		var t: TrackRide = r.track
		e["x"] = t.station_tile.x
		e["y"] = t.station_tile.y
		e["z"] = t.station_z
		e["dir"] = t.station_dir
		e["station_length"] = t.station_length
		var front: Array = []
		for i: int in range(1, t.front_count + 1):
			front.append(StartingPark.layout_text(t.segments[i].piece, TrackArea.modifier_of(t.segments[i]), t.segments[i].brake_speed))
		var back: Array = []
		for i: int in range(t.segments.size() - 1, t.front_count + t.loose_count, -1):
			back.append(StartingPark.layout_text(t.segments[i].piece, TrackArea.modifier_of(t.segments[i]), t.segments[i].brake_speed))
		# A track with a gap: the stretch beyond it was built forward, so it
		# goes in its own list, in ride order, not mirrored into "back".
		var loose: Array = []
		for i: int in range(t.front_count + 1, t.front_count + t.loose_count + 1):
			loose.append(StartingPark.layout_text(t.segments[i].piece, TrackArea.modifier_of(t.segments[i]), t.segments[i].brake_speed))
		e["pieces"] = front
		if not back.is_empty():
			e["back"] = back
		if not loose.is_empty():
			e["loose"] = loose
		e["trains"] = t.train_count
		e["cars"] = t.cars
		for which: String in ["lift", "launch", "drive"]:
			if TrackArea.speed_limits(r.def, which).y > 0:
				e[which] = TrackArea.speed_of(t, which)
		for key: String in ["excitement", "intensity", "nausea"]:
			var v: int = int(t.get(key))
			if v >= 0 and v <= 5000:
				e[key] = v
		tracked.append(e)
	var stall_list: Array = []
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if st == null:
			continue
		var e: Dictionary = {"def": st.def.id, "x": st.tile.x, "y": st.tile.y, "rot": st.rot, "open": st.open}
		var factor: int = d.stall_factor(id)
		if factor > 0:
			e["price_factor"] = factor
		elif st.price_set_by_player:
			e["price"] = st.price
		stall_list.append(e)
	var items: Array = []
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if n.kind == PathNode.KIND_ROAD:
			continue
		for edge: int in 4:
			if n.items[edge] != "":
				var item: Dictionary = {"x": n.tile.x, "y": n.tile.y, "z": n.z, "edge": edge, "def": n.items[edge]}
				if n.item_broken[edge] != 0:
					item["broken"] = true
				items.append(item)
	var team: Array = []
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.member(id)
		var e: Dictionary = {"kind": m.kind, "level": m.level}
		if not m.zone.is_empty():
			e["zone"] = _zone_rects(m.zone)
		if m.kind == "handyman":
			var on: Array = []
			for i: int in StaffStore.DUTIES.size():
				if m.duties & (1 << i) != 0:
					on.append(StaffStore.DUTIES[i])
			e["duties"] = on
		team.append(e)
	var out: Dictionary = {}
	if not flat.is_empty():
		out["rides"] = flat
	if not tracked.is_empty():
		out["coasters"] = tracked
	if not stall_list.is_empty():
		out["stalls"] = stall_list
	var strokes: Array = _strokes(w, false)
	if not strokes.is_empty():
		out["paths"] = strokes
	var links: Array = _cross_links(w)
	if not links.is_empty():
		out["links"] = links
	if not items.is_empty():
		out["items"] = items
	if not team.is_empty():
		out["staff"] = team
	if d.litter_count > 0:
		out["litter"] = {"count": d.litter_count, "seed": d.litter_seed}
	if d.rule("fee_factor") > 0:
		out["fee_factor"] = d.rule("fee_factor")
	if d.guest_count > 0:
		out["guests"] = {"count": d.guest_count, "lost": d.guest_lost, "seed": d.guest_seed}
	return out


## A patrol zone's cells as tile rectangles, one per run of cells in a row.
static func _zone_rects(zone: PackedInt32Array) -> Array:
	var out: Array = []
	var i: int = 0
	while i < zone.size():
		var cy: int = zone[i] / 32
		var x0: int = zone[i] % 32
		var x1: int = x0
		while i + 1 < zone.size() and zone[i + 1] == cy * 32 + x1 + 1:
			x1 += 1
			i += 1
		var c: int = StaffStore.ZONE_CELL
		out.append([x0 * c, cy * c, x1 * c + c - 1, cy * c + c - 1])
		i += 1
	return out


# Test play ------------------------------------------------------------------------------

## The scenario as a player gets it, without saving: the session's data goes
## through JSON and the same loader and checks as a saved file. {"park": the
## started Park or null, "errors": what refused it or went wrong placing it}.
static func test_play(park: Park, seed_value: int = 1) -> Dictionary:
	return play_data(JSON.parse_string(JSON.stringify(to_scenario(park))), park.defs, seed_value)


## Starts scenario data (already parsed JSON) as a new park.
static func play_data(data: Variant, defs: DefLibrary, seed_value: int = 1) -> Dictionary:
	if not (data is Dictionary):
		return {"park": null, "errors": PackedStringArray(["The scenario is damaged."])}
	var loader: DefLoader = DefLoader.new()
	var def: ScenarioDef = loader.read_scenario(data, defs)
	if def == null:
		return {"park": null, "errors": loader.errors}
	def.custom_data = (data as Dictionary).duplicate(true)
	var p: Park = Park.new(defs, seed_value)
	p.scenario.start(p, def)
	return {"park": p, "errors": p.scenario.start_errors.duplicate()}


# Problems --------------------------------------------------------------------------------

## What blocks saving, each {"step": 1 to 5, "code", "text": a plain
## sentence, "tile": [x, y] when it has a place}. Empty when it can be saved.
## Pure. Placing the pre-built park for real can still find more: test_play()
## gives those.
static func problems(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d: ScenarioDraft = park.scenario.draft
	var w: World = park.world
	if d == null:
		out.append(_problem(STEP_MAP, "no_session", "This park is not a scenario being made."))
		return out
	# Step 1: the map.
	if not w.in_map(w.gate_tile):
		out.append(_problem(STEP_MAP, "no_gate", "Place the park entrance."))
	else:
		var gate_node: PathNode = w.paths.node(w.gate_node)
		var z: int = gate_node.z if gate_node != null else w.tile_low(w.gate_tile)
		var side: Vector2i = World.DIRS[(w.gate_dir + 1) % 4]
		for t: Vector2i in [w.gate_tile - side, w.gate_tile, w.gate_tile + side]:
			if not w.in_map(t) or w.tile_low(t) != z or w.tile_top(t) != z:
				out.append(_problem(STEP_MAP, "gate_not_flat", "The park entrance needs its 3 tiles flat.", t))
				break
	if not d.owned.has(1):
		out.append(_problem(STEP_MAP, "no_land", "Give the park some land of its own."))
	var arrival: PathNode = w.paths.node(w.arrival_node)
	if arrival == null or arrival.kind != PathNode.KIND_ROAD:
		out.append(_problem(STEP_MAP, "no_arrival", "Mark where guests arrive: a road tile at the edge of the map."))
	elif arrival.tile.x != 0 and arrival.tile.y != 0 and arrival.tile.x != w.width - 1 and arrival.tile.y != w.height - 1:
		out.append(_problem(STEP_MAP, "arrival_not_edge", "Guests must arrive at the edge of the map.", arrival.tile))
	elif w.in_map(w.gate_tile) and not _joined(w, w.arrival_node, w.gate_node):
		out.append(_problem(STEP_MAP, "road_not_joined", "The road must join the arrival point to the park entrance.", arrival.tile))
	# Step 2: the pre-built park.
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		for t: Vector2i in _ride_tiles(r):
			if not d.tile_owned(t):
				out.append(_problem(STEP_PARK, "outside", "%s stands on land the park doesn't own." % r.name, t))
				break
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.track != null and not r.demolish_pending and not r.track.is_circuit_complete():
			out.append(_problem(STEP_PARK, "unfinished", "Finish the circuit of %s, or take it away." % r.name, r.track.station_tile))
	for id: int in park.stalls.ids:
		var st: Stall = park.stalls.stall(id)
		if not d.tile_owned(st.tile):
			out.append(_problem(STEP_PARK, "outside", "A %s stands on land the park doesn't own." % st.def.name, st.tile))
	var items: int = 0
	for id: int in w.paths.ids:
		var n: PathNode = w.paths.node(id)
		if n.kind == PathNode.KIND_ROAD:
			if d.tile_owned(n.tile):
				out.append(_problem(STEP_MAP, "road_inside", "The public road must stay outside the park's land.", n.tile))
			continue
		for edge: int in 4:
			items += 1 if n.items[edge] != "" else 0
		if id != w.gate_node and not d.tile_owned(n.tile):
			out.append(_problem(STEP_PARK, "outside", "A path stands on land the park doesn't own.", n.tile))
	if d.rule("underground") == 0:
		var dug: Vector2i = Underground.first_below(park)
		if dug.x >= 0:
			out.append(_problem(STEP_PARK, "underground_off", "Something is built underground. Turn on underground building, or take it away.", dug))
	var counts: Array[Array] = [
		[park.rides.ids.size(), MAX_RIDES, "rides"], [park.stalls.ids.size(), MAX_STALLS, "stalls"],
		[park.staff.ids.size(), MAX_STAFF, "staff"], [_strokes(w, false).size(), MAX_LIST, "separate path lines"],
		[_strokes(w, true).size(), MAX_LIST, "separate road lines"], [items, MAX_LIST, "path items"],
		[w.scenery_ids.size(), MAX_SCENERY, "scenery items"],
	]
	for c: Array in counts:
		if int(c[0]) > int(c[1]):
			out.append(_problem(STEP_PARK, "too_many", "A scenario can hold at most %d %s." % [int(c[1]), str(c[2])]))
	# Step 3: content.
	if not _any_ride(park.defs, d):
		out.append(_problem(STEP_CONTENT, "no_ride", "Make at least one ride available or researchable."))
	# Step 4: the rules and the goal.
	if d.rule("guest_cash_min") > d.rule("guest_cash_max"):
		out.append(_problem(STEP_RULES, "guest_cash", "Guests' lowest cash is more than their highest."))
	if d.rule("loan") > d.rule("max_loan"):
		out.append(_problem(STEP_RULES, "loan", "The starting loan is more than the most the park may borrow."))
	out.append_array(_goal_problems(park.defs, d))
	# Step 5: the name.
	if d.name.is_empty():
		out.append(_problem(STEP_NAME, "no_name", "Give the scenario a name."))
	return out


static func _problem(step: int, code: String, text: String, tile: Variant = null) -> Dictionary:
	var p: Dictionary = {"step": step, "code": code, "text": text}
	if tile is Vector2i:
		p["tile"] = [(tile as Vector2i).x, (tile as Vector2i).y]
	return p


## True when the path graph joins a to b. Pure: a walk over links only.
static func _joined(w: World, a: int, b: int) -> bool:
	var seen: Dictionary[int, bool] = {a: true}
	var todo: PackedInt32Array = PackedInt32Array([a])
	while not todo.is_empty():
		var id: int = todo[todo.size() - 1]
		todo.remove_at(todo.size() - 1)
		if id == b:
			return true
		var n: PathNode = w.paths.node(id)
		if n == null:
			continue
		for dir: int in 4:
			var m: int = n.links[dir]
			if m != 0 and not seen.has(m):
				seen[m] = true
				todo.append(m)
	return false


static func _ride_tiles(r: Ride) -> Array[Vector2i]:
	if r.track == null:
		return r.tiles
	var out: Array[Vector2i] = []
	for seg: TrackSegment in r.track.segments:
		for b: Array in seg.boxes:
			out.append(Vector2i(int(b[0]), int(b[1])))
	return out


static func _any_ride(defs: DefLibrary, d: ScenarioDraft) -> bool:
	if d.available.is_empty():
		return not defs.rides.is_empty()
	for list: PackedStringArray in [d.available, d.research]:
		for item: String in list:
			if defs.rides.has(item):
				return true
	return false


## A ride the park can have now or by research.
static func _can_have(defs: DefLibrary, d: ScenarioDraft, item: String) -> bool:
	return d.content_state(item) != "none" or (d.available.is_empty() and defs.rides.has(item))


## Goals the scenario's own numbers make impossible.
static func _goal_problems(defs: DefLibrary, d: ScenarioDraft) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var o: Dictionary = d.objective
	var limit: int = d.rule("guest_limit")
	var deadline: int = SimRead.int_at(o, "deadline_months", 0, Objectives.MAX_MONTHS, 0)
	if not o.is_empty():
		var kind: String = str(o.get("kind", ""))
		var guests: int = SimRead.int_at(o, "target", 0, Objectives.MAX_COUNT, 0) if kind == "guests" else SimRead.int_at(o, "guests", 0, Objectives.MAX_COUNT, 0)
		if guests > limit:
			out.append(_problem(STEP_RULES, "goal_guests", "The goal asks for %d guests, but the park lets in only %d." % [guests, limit]))
		var months: int = SimRead.int_at(o, "months", 0, Objectives.MAX_MONTHS, 0)
		if deadline > 0 and months > deadline and (kind == "rescue" or kind == "ride_income"):
			out.append(_problem(STEP_RULES, "goal_months", "The goal needs %d months but the deadline is %d months." % [months, deadline]))
		if kind == "coasters":
			var types: int = 0
			var ride_keys: Array = defs.rides.keys()
			ride_keys.sort()
			for item: String in ride_keys:
				if defs.rides[item].category == "coaster" and _can_have(defs, d, item):
					types += 1
			var target: int = SimRead.int_at(o, "target", 0, 1000, 0)
			if types == 0:
				out.append(_problem(STEP_RULES, "goal_coasters", "The goal asks for coasters, but no coaster type is available or researchable."))
			elif o.get("different", false) == true and target > types:
				out.append(_problem(STEP_RULES, "goal_coasters", "The goal asks for %d different coasters, but only %d types can be had." % [target, types]))
		if kind == "repay_loan" and d.rule("loan") == 0:
			out.append(_problem(STEP_RULES, "goal_loan", "The goal is to repay the loan, but the park starts with no loan."))
	for i: int in d.milestones.size():
		var m: Dictionary = d.milestones[i]
		if str(m.get("kind", "")) == "guests" and SimRead.int_at(m, "target", 0, Objectives.MAX_COUNT, 0) > limit:
			out.append(_problem(STEP_RULES, "milestone_guests", "Milestone %d asks for more guests than the park lets in." % (i + 1)))
		for key: String in ["def"]:
			if m.has(key) and str(m["kind"]) in ["open_ride_type", "repair_ride"] and not _can_have(defs, d, str(m[key])):
				out.append(_problem(STEP_RULES, "milestone_ride", "Milestone %d names a ride this scenario doesn't have." % (i + 1)))
	return out
