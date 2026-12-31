# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ScenarioState
extends RefCounted
## The objective, its deadline and the milestones (DESIGN 20), and the start of
## a new park from a scenario's map recipe (SCENARIOS 24.1).
##
## Objective: {"kind", ..., "deadline_months": int, "text": String}, or {}
## for no objective (no win, no loss). deadline_months counts the start month
## as month 1. Milestones: {"kind", "target", "text", ...}. Objectives (in
## src/sim/park/objectives.gd) lists every kind and does the checks.

@warning_ignore_start("integer_division")

enum Outcome { PLAYING, WON, LOST }

const MONTH_NAMES: PackedStringArray = [
	"January", "February", "March", "April", "May", "June",
	"July", "August", "September", "October", "November", "December",
]
## Cash below zero at this many month ends in a row loses (DESIGN 20.5).
const BANKRUPT_MONTHS: int = 3
## A park rating under LOW_RATING at this many month ends in a row loses,
## counting only month ends after the first LOW_RATING_GRACE months, when the
## rating is live (DESIGN 20.5).
const LOW_RATING: int = 150
const LOW_RATING_MONTHS: int = 4
const LOW_RATING_GRACE: int = 6
## Height of the gate's clearance box.
const GATE_HEIGHT: int = 6

var def: ScenarioDef
var outcome: Outcome = Outcome.PLAYING
var park_open: bool = false
## One flag per milestone, in the definition's order. Once done, stays done.
var milestones_done: Array[bool] = []
## Tick of the win or loss, -1 while playing.
var end_tick: int = -1
## "deadline", "cash" or "rating" after a loss.
var lost_reason: String = ""
## Company value at the win (DESIGN 20.7).
var won_value: int = 0
## Rescue objective: month ends in a row that met all its conditions.
var rescue_streak: int = 0
## Month ends in a row, past the grace months, with the rating under 150.
var low_rating_months: int = 0
## What went wrong placing the starting park, one line each. Empty for a
## good scenario; a test checks every file in data/. Not saved.
var start_errors: PackedStringArray = PackedStringArray()
## The starting rides and stalls that were placed, as [id, the file's entry],
## so the scenario editor knows which entry made which. Not saved.
var start_rides: Array = []
var start_stalls: Array = []
## The scenario being made, in an editing session (DESIGN 4.3), else null.
var draft: ScenarioDraft


## Builds the starting park from the definition: terrain, trees, gate, road,
## start path, cash. Called once on a new Park.
func start(park: Park, scenario: ScenarioDef) -> void:
	def = scenario
	outcome = Outcome.PLAYING
	end_tick = -1
	lost_reason = ""
	park.world.underground = scenario.underground
	if scenario.designer:
		_start_designer(park, scenario)
		return
	park.park_name = scenario.name if scenario.name != "" else park.park_name
	park.clock.start_month = clampi(scenario.start_month, 0, 11)
	fill_sandbox_research(park.defs, scenario)
	var recipe: Dictionary = scenario.map
	var w: World = park.world
	var map_errors: PackedStringArray = PackedStringArray()
	if recipe.has("corners"):
		map_errors = _explicit_map(park, scenario)
	else:
		map_errors = _recipe_map(park, scenario)
	# Money and admission.
	var f: Finance = park.finance
	# Money off (DESIGN 4.2): no ledger, nothing costs anything.
	f.enabled = scenario.money
	f.admission = scenario.admission if ["rides", "entrance", "both"].has(scenario.admission) else "rides"
	f.opening_cash = scenario.cash
	f.add(park, "L01", scenario.cash)
	# The starting loan is already in the starting cash, so it has no entry.
	f.max_loan = maxi(0, scenario.max_loan)
	f.loan = clampi(scenario.loan, 0, maxi(scenario.loan, f.max_loan))
	f.loan_rate = clampi(scenario.loan_rate, 0, Finance.MAX_RATE)
	park_open = true
	rescue_streak = 0
	low_rating_months = 0
	milestones_done = []
	for i: int in scenario.milestones.size():
		milestones_done.append(false)
	park.day_night.start(scenario)
	park.weather.start(park, scenario.climate)
	park.research.start(park)
	park.rating.start(park, scenario)
	park.staff.start(park, scenario)
	park.grounds.start(park, scenario)
	# The park that is already there (SCENARIOS 1.1), placed with the real
	# commands, before the fee so its open rides count in the fair value.
	var placed: Dictionary = StartingPark.place_all(park, scenario.existing)
	start_errors = map_errors
	start_errors.append_array(placed["errors"])
	start_rides = placed["rides"]
	start_stalls = placed["stalls"]
	park.rides.entry_value = park.rides.compute_entry_value(park)
	var fee_factor: int = SimRead.int_at(scenario.existing, "fee_factor", 0, StartingPark.MAX_FACTOR, 0)
	if f.admission == "rides":
		f.entrance_fee = 0
	elif fee_factor > 0:
		# A multiple of the fair entrance value, rounded down to $0.50.
		f.entrance_fee = clampi(park.rides.entry_value * fee_factor / 100 / 50 * 50, 0, 10000)
	elif scenario.entrance_fee > 0:
		f.entrance_fee = clampi(scenario.entrance_fee, 0, 10000)
	else:
		f.entrance_fee = RideMath.suggested(park.rides.entry_value, 50)
	# Guests already in the park (DESIGN 4.3 step 2), after the fee.
	var crowd: Dictionary = SimRead.dict_at(scenario.existing, "guests")
	var crowd_count: int = SimRead.int_at(crowd, "count", 0, StartingPark.MAX_START_GUESTS, 0)
	if crowd_count > 0 and not scenario.editor and not scenario.designer:
		park.guests.place_at_start(park, crowd_count, SimRead.int_at(crowd, "lost", 0, 100, 0), SimRead.int_at(crowd, "seed", 0, 2147483647, 1))


## Every rule a sandbox plays by, for its save: ScenarioRules.snapshot and
## the rules make_sandbox sets in code. Pure.
static func sandbox_rules(d: ScenarioDef) -> Dictionary:
	var out: Dictionary = ScenarioRules.snapshot(d)
	out.merge(SaveCodec.whole_numbers({
		"night": d.night, "vandalism": d.vandalism, "live_rating": d.live_rating, "loan_rate": d.loan_rate,
		"climate": d.climate, "admission": d.admission, "money": d.money, "max_loan": d.max_loan,
		"start_month": d.start_month, "research_scratch": d.research_scratch,
	}))
	return out


## Puts a sandbox's saved rules back exactly: each checked, a bad or
## missing one leaves what the choices gave.
static func put_sandbox_rules(d: ScenarioDef, rules: Dictionary) -> void:
	for key: String in ["groups", "no_loss", "underground", "night", "vandalism", "live_rating", "money", "research_scratch"]:
		if rules.get(key) is bool:
			d.set(key, rules[key])
	for pair: Array in [["guest_limit", 0, 2000], ["guest_cash_min", 0, ScenarioRules.MAX_GUEST_CASH], ["guest_cash_max", 0, ScenarioRules.MAX_GUEST_CASH],
			["loan_rate", 0, 5000], ["max_loan", 0, ScenarioDef.SANDBOX_MAX_LOAN], ["start_month", 0, 11]]:
		if SimRead.is_int_in(rules.get(pair[0]), pair[1], pair[2]):
			d.set(pair[0], int(rules[pair[0]]))
	if d.guest_cash_max < d.guest_cash_min:
		d.guest_cash_max = d.guest_cash_min
	if rules.get("climate") is String and ScenarioDef.SANDBOX_CLIMATES.has(rules["climate"]):
		d.climate = rules["climate"]
	if rules.get("admission") is String and ScenarioDef.SANDBOX_ADMISSIONS.has(rules["admission"]):
		d.admission = rules["admission"]
	# The research lists as they were: from scratch they are filled once and
	# then kept, so new definitions in a later version do not reorder them.
	if rules.get("research") is Array and rules.get("available") is Array:
		var research: PackedStringArray = ScenarioRules._ids(rules["research"])
		var available: PackedStringArray = ScenarioRules._ids(rules["available"])
		if research.size() == (rules["research"] as Array).size() and available.size() == (rules["available"] as Array).size():
			d.research = research
			d.available = available


## Research from scratch in a sandbox (ScenarioDef.research_scratch, DESIGN
## 15.5): every ride, every stall but the restrooms, every scenery theme and
## every track feature is researched, by tier, then by category (15.2),
## then by id; everything else is open from the start. Does nothing for any
## other scenario or when the lists are filled already.
static func fill_sandbox_research(defs: DefLibrary, d: ScenarioDef) -> void:
	if d == null or not d.research_scratch or not d.research.is_empty():
		return
	var rows: Array = []
	var ids: Array = defs.rides.keys()
	ids.sort()
	for id: String in ids:
		var ride: RideDef = defs.rides[id]
		var cat: String = "gentle"
		match ride.category:
			"coaster":
				cat = "coasters"
			"thrill", "transport", "water":
				cat = ride.category
		rows.append([clampi(ride.research_tier, 1, 4), Research.CATEGORIES.find(cat), id])
	ids = defs.stalls.keys()
	ids.sort()
	for id: String in ids:
		var stall: StallDef = defs.stalls[id]
		if stall.kind != "restroom":
			rows.append([clampi(stall.research_tier, 1, 4), Research.CATEGORIES.find("shops"), id])
	var themes: Array = Research.THEME_TIERS.keys()
	themes.sort()
	for key: String in themes:
		rows.append([int(Research.THEME_TIERS[key]), Research.CATEGORIES.find("scenery"), Research.THEME_PREFIX + key])
	var features: Array = Research.FEATURES.keys()
	features.sort()
	for key: String in features:
		rows.append([int(Research.FEATURES[key]), Research.CATEGORIES.find("coasters"), key])
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		if a[0] != b[0]:
			return a[0] < b[0]
		if a[1] != b[1]:
			return a[1] < b[1]
		return str(a[2]) < str(b[2]))
	var research: PackedStringArray = PackedStringArray()
	for row: Array in rows:
		research.append(row[2])
	var available: PackedStringArray = PackedStringArray()
	for table: Dictionary in [defs.rides, defs.stalls, defs.scenery]:
		var keys: Array = table.keys()
		keys.sort()
		for id: String in keys:
			if not research.has(id):
				available.append(id)
	d.research = research
	d.available = available


## The hills recipe of a data file (SCENARIOS 24.1): terrain, owned land,
## land for sale, the gate, the road, the start path, water, paint, trees.
## Returns a line for each edge piece of a scatter entry with a side that
## the edge rules refused (_scatter_areas).
func _recipe_map(park: Park, scenario: ScenarioDef) -> PackedStringArray:
	var recipe: Dictionary = scenario.map
	var w: World = park.world
	var base: int = clampi(SimRead.int_at(recipe, "base", 0, World.MAX_HEIGHT, 12), 0, World.MAX_HEIGHT)
	w.setup(scenario.map_size.x, scenario.map_size.y, base)
	_add_hills(w, SimRead.array_at(recipe, "hills", 256))
	_add_terraces(w, recipe)
	_smooth(w)
	# One owned rectangle [x0, y0, x1, y1], or a list of them.
	for o: PackedInt32Array in StartingPark.rects(recipe.get("owned")):
		w.set_owned_rect(Rect2i(o[0], o[1], o[2] - o[0] + 1, o[3] - o[1] + 1), true)
	# Land for sale (DESIGN 5.5), optional: [{"rect": [x0, y0, x1, y1],
	# "price": cents per tile}, ...]. Owned tiles in a rectangle stay owned.
	for item: Variant in SimRead.array_at(recipe, "for_sale", 256):
		if not (item is Dictionary):
			continue
		var rect: Variant = SimRead.ints((item as Dictionary).get("rect"), 0, World.MAX_SIZE, 4)
		var price: int = SimRead.int_at(item, "price", 0, World.MAX_LAND_PRICE, 0)
		if rect != null and (rect as PackedInt32Array).size() == 4 and price > 0:
			var r: PackedInt32Array = rect
			w.set_sale_rect(Rect2i(r[0], r[1], r[2] - r[0] + 1, r[3] - r[1] + 1), price)
	var gate: Dictionary = SimRead.dict_at(recipe, "gate")
	var gate_tile: Vector2i = Vector2i(SimRead.int_at(gate, "x", 0, w.width - 1, w.width / 2), SimRead.int_at(gate, "y", 0, w.height - 1, w.height - 2))
	var gate_dir: int = SimRead.int_at(gate, "dir", 0, 3, 2)
	var side: Vector2i = World.DIRS[(gate_dir + 1) % 4]
	var gate_tiles: Array[Vector2i] = [gate_tile - side, gate_tile, gate_tile + side]
	var from_value: Variant = SimRead.tile(recipe.get("road_from"))
	var road_from: Vector2i = from_value if from_value != null else gate_tile + World.DIRS[gate_dir] * 2
	var road: Array[Vector2i] = road_tiles(road_from, gate_tile)
	var level_tiles: Array[Vector2i] = gate_tiles.duplicate()
	level_tiles.append_array(road)
	_level(w, level_tiles, base)
	_add_water(w, SimRead.array_at(recipe, "water", 256), recipe)
	StartingPark.paint(w, SimRead.array_at(recipe, "paint", 256), recipe)
	# Gate, road and the starting path, linked in one stroke order.
	w.gate_tile = gate_tile
	w.gate_dir = gate_dir
	for t: Vector2i in gate_tiles:
		w.add_element(t, World.EL_GATE, 1, base, base + GATE_HEIGHT)
	var order: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in road:
		order.append(w.add_path(t, base, -1, PathNode.KIND_ROAD, "road").id)
	w.arrival_node = order[0] if order.size() > 0 else 0
	var gate_node: PathNode = w.add_path(gate_tile, base, -1, PathNode.KIND_PATH, "paved")
	w.gate_node = gate_node.id
	if order.is_empty():
		w.arrival_node = gate_node.id
	order.append(gate_node.id)
	var reserved: Dictionary[Vector2i, bool] = {}
	for t: Vector2i in level_tiles:
		reserved[t] = true
	for item: Variant in SimRead.array_at(recipe, "start_path", 4096):
		var t_value: Variant = SimRead.tile(item)
		if t_value == null:
			continue
		var t: Vector2i = t_value
		var piece: Vector2i = w.ground_piece(t)
		if piece.x < 0 or not w.in_map(t) or not w.paths.ids_at(t).is_empty():
			continue
		order.append(w.add_path(t, piece.x, piece.y, PathNode.KIND_PATH, "paved").id)
		reserved[t] = true
	w.link_paths(order)
	_scatter_trees(park, SimRead.array_at(recipe, "trees", 256), reserved)
	return _scatter_areas(park, recipe, reserved)


## The trees and other scenery a scenario's map puts down, the same the game
## places at the start (the "trees" and "scatter" lists of a recipe, or the
## "scenery" of a drawn map), in placing order: [{"def": id, "x", "y",
## "size": tiles across}]. Not the starting park's scenery. For the small
## campaign maps (UiMapArt). Builds the map in a park of its own, so it is
## pure but costs about as much as starting the scenario's map.
static func map_scenery(defs: DefLibrary, scenario: ScenarioDef) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if scenario == null or scenario.designer:
		return out
	var p: Park = Park.new(defs, 1)
	var state: ScenarioState = p.scenario
	state.def = scenario
	p.world.underground = scenario.underground
	if scenario.map.has("corners"):
		state._explicit_map(p, scenario)
	else:
		state._recipe_map(p, scenario)
	for id: int in p.world.scenery_ids:
		var s: Dictionary = p.world.scenery[id]
		var tile: Vector2i = s["tile"]
		out.append({"def": str(s["def"]), "x": tile.x, "y": tile.y, "size": int(s.get("size", 1))})
	return out


## A map drawn tile by tile in the scenario editor (StartingPark explains
## the keys). Every grid was checked by the loader; one that still does not
## read leaves the map flat. Returns a line for each thing that could not go.
func _explicit_map(park: Park, scenario: ScenarioDef) -> PackedStringArray:
	var recipe: Dictionary = scenario.map
	var w: World = park.world
	var cols: int = scenario.map_size.x
	var lines: int = scenario.map_size.y
	w.setup(cols, lines, 0)
	var c: PackedInt32Array = StartingPark.rows(recipe.get("corners"), lines + 1, cols + 1, 0, World.MAX_HEIGHT)
	if c.size() == w.corners.size():
		w.corners = c
	var water: PackedInt32Array = StartingPark.rows(recipe.get("water_tiles"), lines, cols, 0, World.MAX_HEIGHT)
	if water.size() == w.water.size():
		w.water = water
	var paint_values: PackedInt32Array = StartingPark.rows(recipe.get("paint_tiles"), lines, cols, 0, StartingPark.PAINTS.size() - 1)
	var owned_values: PackedInt32Array = StartingPark.rows(recipe.get("owned_tiles"), lines, cols, 0, 1)
	var sale_values: PackedInt32Array = StartingPark.rows(recipe.get("sale_tiles"), lines, cols, 0, World.MAX_LAND_PRICE)
	for i: int in cols * lines:
		if paint_values.size() == cols * lines:
			w.paint[i] = paint_values[i]
		if owned_values.size() == cols * lines:
			w.owned[i] = owned_values[i]
		if sale_values.size() == cols * lines and (owned_values.size() != cols * lines or owned_values[i] == 0):
			w.sale[i] = sale_values[i]
	w.land_version += 1
	# The gate and its path piece, then the road strokes, which link to it.
	var gate: Dictionary = SimRead.dict_at(recipe, "gate")
	var order: PackedInt32Array = PackedInt32Array()
	w.gate_tile = Vector2i(-1, -1)
	if gate.has("x") and gate.has("y"):
		var tile: Vector2i = Vector2i(SimRead.int_at(gate, "x", 0, cols - 1, 0), SimRead.int_at(gate, "y", 0, lines - 1, 0))
		var dir: int = SimRead.int_at(gate, "dir", 0, 3, 2)
		var z: int = SimRead.int_at(gate, "z", 0, World.MAX_HEIGHT, w.tile_low(tile))
		place_gate(w, tile, dir, z)
	for stroke: Variant in SimRead.array_at(recipe, "road", StartingPark.MAX_STROKES):
		order = PackedInt32Array()
		if not (stroke is Array):
			continue
		for value: Variant in stroke:
			var t: Array = StartingPark._path_tile(value)
			if t.size() == 4 and w.in_map(Vector2i(t[0], t[1])):
				order.append(w.add_path(Vector2i(t[0], t[1]), int(t[2]), int(t[3]), PathNode.KIND_ROAD, "road").id)
		w.link_paths(order)
	var arrival: Variant = SimRead.tile(recipe.get("arrival"))
	w.arrival_node = 0
	if arrival != null:
		for n: PathNode in w.paths.nodes_at(arrival):
			if n.kind == PathNode.KIND_ROAD:
				w.arrival_node = n.id
				break
	return StartingPark.place_map_scenery(park, SimRead.array_at(recipe, "scenery", StartingPark.MAX_CHUNKS))


## Puts the park gate on the map: its 3 tiles across the way out, their
## element from z up, and the path piece on the middle tile, linked to any
## path beside it. Replaces nothing: the caller takes an old gate away first.
static func place_gate(w: World, tile: Vector2i, dir: int, z: int) -> void:
	w.gate_tile = tile
	w.gate_dir = dir
	var side: Vector2i = World.DIRS[(dir + 1) % 4]
	for t: Vector2i in [tile - side, tile, tile + side]:
		if w.in_map(t):
			w.add_element(t, World.EL_GATE, 1, z, z + GATE_HEIGHT)
	var n: PathNode = w.add_path(tile, z, -1, PathNode.KIND_PATH, "paved")
	w.gate_node = n.id
	w.link_paths(PackedInt32Array([n.id]))


## The track designer's field (DESIGN 4.4, UX 11.1): flat, all owned, no
## gate and so no guests, money off, everything available, no goal. The
## terrain and water tools work as anywhere, free of charge.
func _start_designer(park: Park, scenario: ScenarioDef) -> void:
	park.park_name = scenario.name
	park.clock.start_month = clampi(scenario.start_month, 0, 11)
	var w: World = park.world
	w.setup(scenario.map_size.x, scenario.map_size.y, SimRead.int_at(scenario.map, "base", 0, World.MAX_HEIGHT, ScenarioDef.DESIGNER_BASE))
	w.set_owned_rect(Rect2i(Vector2i.ZERO, scenario.map_size), true)
	w.gate_tile = Vector2i(-1, -1)
	park.finance.enabled = false
	park.finance.admission = "rides"
	park_open = false
	rescue_streak = 0
	low_rating_months = 0
	milestones_done = []
	park.day_night.start(scenario)
	park.weather.start(park, scenario.climate)
	park.research.start(park)
	park.rating.start(park, scenario)
	park.staff.start(park, scenario)
	park.grounds.start(park, scenario)
	start_errors = PackedStringArray()


## The straight road from the arrival point up to (not including) the gate's
## middle tile. Arrival point first. If the two do not share a row or a column,
## the road goes along x first, then y.
static func road_tiles(from: Vector2i, gate_tile: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var at: Vector2i = from
	var guard: int = 0
	while at != gate_tile and guard < 1024:
		out.append(at)
		if at.x != gate_tile.x:
			at.x += signi(gate_tile.x - at.x)
		else:
			at.y += signi(gate_tile.y - at.y)
		guard += 1
	return out


## Hills and hollows: h * q * q / r^4 with q = r*r - d*d, rounded to the
## nearest meter, halves away from zero (SCENARIOS 24.1).
static func hill_height(h: int, r: int, d2: int) -> int:
	if r <= 0 or d2 >= r * r:
		return 0
	var q: int = r * r - d2
	var num: int = h * q * q
	var den: int = r * r * r * r
	var value: int = (2 * absi(num) + den) / (2 * den)
	return value if num >= 0 else -value


func _add_hills(w: World, hills: Array) -> void:
	for item: Variant in hills:
		if not (item is Dictionary):
			continue
		var x0: int = SimRead.int_at(item, "x", -256, 512, 0)
		var y0: int = SimRead.int_at(item, "y", -256, 512, 0)
		var r: int = SimRead.int_at(item, "r", 0, 128, 0)
		var h: int = SimRead.int_at(item, "h", -64, 64, 0)
		if r == 0 or h == 0:
			continue
		for y: int in range(maxi(0, y0 - r), mini(w.height, y0 + r) + 1):
			for x: int in range(maxi(0, x0 - r), mini(w.width, x0 + r) + 1):
				var add: int = hill_height(h, r, (x - x0) * (x - x0) + (y - y0) * (y - y0))
				if add != 0:
					w.set_corner(x, y, w.corner(x, y) + add)


## Raises the lower corner of any pair closer than one tile that differ by more
## than 4 m, until none do (SCENARIOS 1.1, DESIGN 5.2).
static func _smooth(w: World) -> void:
	var cols: int = w.width + 1
	var rows: int = w.height + 1
	var heights: PackedInt32Array = w.corners.duplicate()
	var changed: bool = true
	var passes: int = 0
	while changed and passes < 200:
		changed = false
		passes += 1
		for pass_index: int in 2:
			for k: int in cols * rows:
				var i: int = k if pass_index == 0 else cols * rows - 1 - k
				var x: int = i % cols
				var y: int = i / cols
				var best: int = heights[i]
				for dy: int in range(-1, 2):
					for dx: int in range(-1, 2):
						var nx: int = x + dx
						var ny: int = y + dy
						if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
							continue
						best = maxi(best, heights[ny * cols + nx] - 4)
				if best != heights[i]:
					heights[i] = best
					changed = true
	_write_corners(w, heights)


## Sets the corners of the given tiles to height, then pulls every other corner
## into reach: at most 4 m per corner step from the nearest leveled corner.
## That keeps the 4 m rule, because both limits and the smoothed ground change
## by at most 4 m per step.
static func _level(w: World, tiles: Array[Vector2i], height: int) -> void:
	var cols: int = w.width + 1
	var rows: int = w.height + 1
	var steps: PackedInt32Array = PackedInt32Array()
	steps.resize(cols * rows)
	steps.fill(-1)
	var frontier: PackedInt32Array = PackedInt32Array()
	for t: Vector2i in tiles:
		if not w.in_map(t):
			continue
		for c: Vector2i in [t, t + Vector2i(1, 0), t + Vector2i(0, 1), t + Vector2i(1, 1)]:
			var i: int = c.y * cols + c.x
			if steps[i] < 0:
				steps[i] = 0
				frontier.append(i)
	if frontier.is_empty():
		return
	var head: int = 0
	while head < frontier.size():
		var i: int = frontier[head]
		head += 1
		var x: int = i % cols
		var y: int = i / cols
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var nx: int = x + dx
				var ny: int = y + dy
				if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
					continue
				var j: int = ny * cols + nx
				if steps[j] < 0:
					steps[j] = steps[i] + 1
					frontier.append(j)
	var heights: PackedInt32Array = w.corners.duplicate()
	for i: int in heights.size():
		var reach: int = 4 * steps[i]
		heights[i] = clampi(heights[i], height - reach, height + reach)
	_write_corners(w, heights)


static func _write_corners(w: World, heights: PackedInt32Array) -> void:
	var cols: int = w.width + 1
	for i: int in heights.size():
		if heights[i] != w.corners[i]:
			w.set_corner(i % cols, i / cols, heights[i])


## Water: [{"level": int, and a shape (MapShapes): "area": [x0, y0, x1,
## y1], "ellipse" or "line"}]. A tile gets the level only where the level is
## above its lowest corner (SCENARIOS 1.1).
static func _add_water(w: World, list: Array, map: Dictionary = {}) -> void:
	for item: Variant in list:
		if not (item is Dictionary):
			continue
		var level: int = SimRead.int_at(item, "level", 0, World.MAX_HEIGHT, 0)
		var shape: Dictionary = MapShapes.read(item, map)
		if level == 0 or int(shape["kind"]) == MapShapes.Kind.NONE:
			continue
		var mask: PackedByteArray = MapShapes.tile_mask(shape, w.width, w.height)
		for i: int in mask.size():
			var t: Vector2i = Vector2i(i % w.width, i / w.width)
			if mask[i] == 1 and level > w.tile_low(t):
				w.water[i] = level
				w.mark_dirty(World.LAYER_TERRAIN, t)


## Terraces (SCENARIOS 27): [{"z": height, a shape, "slope": tiles}]. Each
## makes a level shelf at z with the ground blended back over slope tiles
## around it, in order, after the hills and before the smoothing.
static func _add_terraces(w: World, map: Dictionary) -> void:
	if map.has("terraces"):
		_write_corners(w, MapShapes.apply_terraces(w.corners, w.width, w.height, map))


## Scatters trees with each entry's own seed over free tiles, never on or next
## to the gate, the road or the start path. They count as scenario placed.
func _scatter_trees(park: Park, list: Array, reserved: Dictionary[Vector2i, bool]) -> void:
	var w: World = park.world
	var blocked: Dictionary[Vector2i, bool] = {}
	var keys: Array = reserved.keys()
	keys.sort()
	for t: Vector2i in keys:
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				blocked[t + Vector2i(dx, dy)] = true
	for item: Variant in list:
		if not (item is Dictionary):
			continue
		var tree: SceneryDef = park.defs.scenery_item(SimRead.text_at(item, "def", ""))
		if tree == null or tree.kind != "scenery":
			continue
		var count: int = SimRead.int_at(item, "count", 0, 4096, 0)
		var inside: bool = SimRead.bool_at(item, "inside_owned", false)
		var size: int = WorldArea.scenery_size(tree)
		var free: Array[Vector2i] = []
		for y: int in w.height - size + 1:
			for x: int in w.width - size + 1:
				var t: Vector2i = Vector2i(x, y)
				if _tree_fits(w, t, size, inside, blocked):
					free.append(t)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = SimRead.int_at(item, "seed", 0, 2147483647, 1)
		var placed: int = 0
		while placed < count and not free.is_empty():
			var pick: int = rng.randi_range(0, free.size() - 1)
			var t: Vector2i = free[pick]
			free.remove_at(pick)
			if not _tree_fits(w, t, size, inside, blocked):
				continue
			var low: int = World.MAX_HEIGHT
			var high: int = 0
			for f: Vector2i in w.footprint_tiles(t, size):
				low = mini(low, w.tile_low(f))
				high = maxi(high, w.tile_top(f))
			# Paid 0: the player never paid for scenario trees, so no refund
			# path (an undo included) can pay them out.
			w.add_scenery(tree.id, t, size, rng.randi_range(0, 3), low, high + maxi(1, tree.clearance), tree.value, 0, 0, true)
			placed += 1


## Scenery in an area (SCENARIOS 27): [{"def" or "mix": [[def, weight],
## ...], a shape, "density": percent of the free tiles, "path_gap": tiles
## kept clear of the gate, the road and the start path (default 1),
## "water_gap": tiles kept clear of water (default 0), "seed"}]. Owned land
## or not makes no difference. Tiles are tried row by row; each takes one draw
## for density, and a tile that passes one for the kind and one for the turn.
## "side" (0 to 3) stands the walls, fences and hedges of the entry on that
## side of their tiles as edge pieces at level 0 (DESIGN 18.1a), all facing
## the same way; the turn is still drawn, so the other kinds land as before.
## Without it they are whole tile items turned at random, as before. Returns
## a line for each such edge piece the edge rules refused on a tile clear of
## the gaps (a tree on its tile does not stop it), so none is dropped
## without a word.
func _scatter_areas(park: Park, map: Dictionary, reserved: Dictionary[Vector2i, bool]) -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	var w: World = park.world
	var entries: Array = SimRead.array_at(map, "scatter", StartingPark.MAX_SCATTER)
	for index: int in entries.size():
		var item: Variant = entries[index]
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var shape: Dictionary = MapShapes.read(d, map)
		var kinds: Array[SceneryDef] = []
		var weights: PackedInt32Array = PackedInt32Array()
		for pair: Array in StartingPark.scatter_mix(d):
			var def_read: SceneryDef = park.defs.scenery_item(str(pair[0]))
			if def_read != null and def_read.kind == "scenery":
				kinds.append(def_read)
				weights.append(int(pair[1]))
		if int(shape["kind"]) == MapShapes.Kind.NONE or kinds.is_empty():
			continue
		var total: int = 0
		for v: int in weights:
			total += v
		var density: int = SimRead.int_at(d, "density", 1, 100, 30)
		var path_gap: int = SimRead.int_at(d, "path_gap", 0, StartingPark.MAX_GAP, 1)
		var water_gap: int = SimRead.int_at(d, "water_gap", 0, StartingPark.MAX_GAP, 0)
		var side: int = SimRead.int_at(d, "side", 0, 3, -1)
		var blocked: Dictionary[Vector2i, bool] = {}
		var keys: Array = reserved.keys()
		keys.sort()
		for t: Vector2i in keys:
			for dy: int in range(-path_gap, path_gap + 1):
				for dx: int in range(-path_gap, path_gap + 1):
					blocked[t + Vector2i(dx, dy)] = true
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = int(shape["seed"])
		var mask: PackedByteArray = MapShapes.tile_mask(shape, w.width, w.height)
		for i: int in mask.size():
			if mask[i] == 0:
				continue
			var t: Vector2i = Vector2i(i % w.width, i / w.width)
			if rng.randi_range(0, 99) >= density:
				continue
			var roll: int = rng.randi_range(0, total - 1)
			var k: int = 0
			while roll >= weights[k]:
				roll -= weights[k]
				k += 1
			var rot: int = rng.randi_range(0, 3)
			var item_def: SceneryDef = kinds[k]
			var size: int = WorldArea.scenery_size(item_def)
			# An edge piece takes no tile, so a tree on its tile does not stop it.
			var on_edge: bool = side >= 0 and WorldArea.is_edge_def(item_def)
			if not _area_fits(w, t, size, blocked, water_gap, not on_edge):
				continue
			if on_edge:
				var band: Vector2i = w.edge_band(t, side, 0)
				var why: Dictionary = WorldArea.edge_problem(park, t, side, band.x, band.y, item_def.role == "gate")
				if w.edge_piece(t, side, 0) != 0:
					why = {"error": "occupied"}
				if why.is_empty():
					w.add_edge_scenery(item_def.id, t, side, 0, item_def.value, 0, 0, true)
				else:
					errors.append("map scatter[%d] %s at %s side %d: in the way (%s)" % [index, item_def.id, str(t), side, str(why["error"])])
				continue
			var low: int = World.MAX_HEIGHT
			var high: int = 0
			for f: Vector2i in w.footprint_tiles(t, size):
				low = mini(low, w.tile_low(f))
				high = maxi(high, w.tile_top(f))
			# Paid 0, as for the trees above.
			w.add_scenery(item_def.id, t, size, rot, low, high + maxi(1, item_def.clearance), item_def.value, 0, 0, true)
	return errors


## True when an item of size fits at t: on the map, clear of the blocked
## tiles, other things (free false looks past them) and water within
## water_gap tiles.
static func _area_fits(w: World, t: Vector2i, size: int, blocked: Dictionary[Vector2i, bool], water_gap: int, free: bool = true) -> bool:
	for f: Vector2i in w.footprint_tiles(t, size):
		if not w.in_map(f) or blocked.has(f) or (free and w.has_elements(f)):
			return false
		for dy: int in range(-water_gap, water_gap + 1):
			for dx: int in range(-water_gap, water_gap + 1):
				var n: Vector2i = f + Vector2i(dx, dy)
				if w.in_map(n) and w.is_water(n):
					return false
	return true


static func _tree_fits(w: World, t: Vector2i, size: int, inside: bool, blocked: Dictionary[Vector2i, bool]) -> bool:
	for f: Vector2i in w.footprint_tiles(t, size):
		if not w.in_map(f) or w.is_owned(f) != inside or blocked.has(f) or w.is_water(f) or w.has_elements(f):
			return false
	return true


# Checks ---------------------------------------------------------------------

func has_objective() -> bool:
	return def != null and not def.objective.is_empty()


## True while cash below zero at BANKRUPT_MONTHS month ends in a row would
## lose this park (DESIGN 20.5): a scenario with a goal, still being played,
## that may be lost. A sandbox only warns. Pure.
func cash_rule_applies() -> bool:
	return has_objective() and outcome == Outcome.PLAYING and not def.no_loss


func end_day(park: Park) -> void:
	if def == null:
		return
	var value: int = -1
	for i: int in mini(def.milestones.size(), milestones_done.size()):
		if milestones_done[i]:
			continue
		var m: Dictionary = def.milestones[i]
		if str(m.get("kind", "")) == "park_value" and value < 0:
			value = ParkHistory.park_value(park)
		if Objectives.is_met(Objectives.milestone_part(park, def, m, value)):
			milestones_done[i] = true
			park.events.push("scenario.milestone", {"index": i, "text": _milestone_text(m)})
	if outcome == Outcome.PLAYING and has_objective() and Objectives.objective_met_today(park, def, def.objective):
		_win(park)


## Month end (DESIGN 20.1, 20.2, 20.5): the month kinds' win checks first,
## then the losses, so a win on the last day or the last month end of the
## deadline month counts.
func end_month(park: Park) -> void:
	if outcome != Outcome.PLAYING or not has_objective():
		return
	var o: Dictionary = def.objective
	match str(o.get("kind", "")):
		"rescue":
			rescue_streak = rescue_streak + 1 if Objectives.rescue_holds(park, o) else 0
			if rescue_streak >= maxi(1, SimRead.int_at(o, "months", 1, 24, 1)):
				_win(park)
		"ride_income":
			if Objectives.income_met(park, o, park.clock.month_count()):
				_win(park)
	if outcome != Outcome.PLAYING or def.no_loss:
		return
	if park.rating.live and park.clock.month_count() >= LOW_RATING_GRACE:
		low_rating_months = low_rating_months + 1 if park.rating.goal_value(park) < LOW_RATING else 0
	var deadline: int = SimRead.int_at(o, "deadline_months", 1, 10000, 0)
	if park.finance.enabled and park.finance.negative_month_ends >= BANKRUPT_MONTHS:
		_lose(park, "cash", "Cash was below zero at the end of three months in a row.")
	elif low_rating_months >= LOW_RATING_MONTHS:
		_lose(park, "rating", "The park rating was below 150 at the end of four months in a row.")
	elif deadline > 0 and park.clock.month_count() + 1 >= deadline:
		_lose(park, "deadline", "The deadline passed before the goal was met.")


func _win(park: Park) -> void:
	outcome = Outcome.WON
	end_tick = park.clock.tick
	# Company value at the win (DESIGN 20.7).
	won_value = ParkHistory.company_value(park)
	park.events.push("scenario.won", {"text": objective_text()})


func _lose(park: Park, reason: String, text: String) -> void:
	outcome = Outcome.LOST
	end_tick = park.clock.tick
	lost_reason = reason
	park.events.push("scenario.lost", {"reason": reason, "text": text})


static func _target(item: Dictionary) -> int:
	return SimRead.int_at(item, "target", 0, Objectives.MAX_CENTS, 1)


## The objective's own text from the file, or "". The UI words a goal that
## has none (UiCampaignBook.goal_long).
func objective_text() -> String:
	if not has_objective():
		return ""
	return SimRead.text_at(def.objective, "text", "", 400)


static func _milestone_text(m: Dictionary) -> String:
	return SimRead.text_at(m, "text", "", 400)


## For the tracker, ready to show. Pure.
## {"text", "kind", "now": int, "target": int, "unit": String, "parts":
## [part, ...] (Objectives), "progress": thousandths, "deadline": String,
## "months_left": int}. now, target and unit are the first part's.
func objective(park: Park) -> Dictionary:
	if not has_objective():
		return {}
	var parts: Array[Dictionary] = Objectives.objective_parts(park, def, def.objective, rescue_streak)
	var first: Dictionary = parts[0] if not parts.is_empty() else {"now": 0, "target": 1, "unit": "count", "lower": false}
	var deadline: int = SimRead.int_at(def.objective, "deadline_months", 1, 10000, 0)
	var out: Dictionary = {"text": objective_text(), "kind": str(def.objective.get("kind", "")),
		"now": int(first["now"]), "target": int(first["target"]), "unit": str(first["unit"]),
		"parts": parts, "progress": 1000 if outcome == Outcome.WON else Objectives.progress(parts),
		"deadline": "", "months_left": -1}
	if deadline > 0:
		var last: int = park.clock.start_month + deadline - 1
		out["deadline"] = "End of %s, Year %d" % [MONTH_NAMES[last % 12], last / 12 + 1]
		out["months_left"] = maxi(0, deadline - park.clock.month_count())
	return out


## One per milestone: {"text", "kind", "done": bool, "now": int, "target":
## int, "unit": String, "lower": bool, "data": the milestone from the file}.
## A done milestone shows its target. Pure.
func milestones(park: Park) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if def == null:
		return out
	var value: int = -1
	for i: int in def.milestones.size():
		var m: Dictionary = def.milestones[i]
		var done: bool = i < milestones_done.size() and milestones_done[i]
		if not done and str(m.get("kind", "")) == "park_value" and value < 0:
			value = ParkHistory.park_value(park)
		var part: Dictionary = Objectives.milestone_part(park, def, m, value)
		var target: int = int(part["target"])
		var lower: bool = bool(part["lower"])
		var now: int = int(part["now"])
		if done:
			now = target
		elif not lower:
			now = mini(now, target)
		out.append({"text": _milestone_text(m), "kind": str(m.get("kind", "")), "done": done, "now": now,
			"target": target, "unit": str(part["unit"]), "lower": lower, "data": m})
	return out


# Saving -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	var out: Dictionary = {
		"def": def.id if def != null else "", "outcome": int(outcome), "park_open": park_open,
		"milestones_done": milestones_done.duplicate(), "end_tick": end_tick, "lost_reason": lost_reason,
		"won_value": won_value, "rescue_streak": rescue_streak, "low_rating_months": low_rating_months,
	}
	# A player's scenario travels with the park, so the park keeps loading
	# after the scenario is edited or deleted.
	# Whole numbers as ints, so the park hashes the same before and after a
	# save and load (the copy comes back from JSON with floats).
	if def != null and def.custom:
		out["custom"] = SaveCodec.whole_numbers(def.custom_data)
	elif def != null and not def.sandbox_options.is_empty():
		# A sandbox made from choices has no file: the choices rebuild it,
		# and its rules are kept so a later version can not change them.
		out["sandbox"] = SaveCodec.whole_numbers(def.sandbox_options)
		out["rules"] = sandbox_rules(def)
	elif def != null and not def.editor and not def.designer:
		# The rules this park plays by, so a later version of the scenario
		# file can not make its goal harder (ScenarioRules).
		out["rules"] = ScenarioRules.snapshot(def)
	if draft != null:
		out["draft"] = draft.to_dict()
	return out


## The scenario a save names: one of ours by id, or a player's scenario
## read again from the copy the save carries (section is the save's
## scenario part), through the same loader and checks. Null when neither.
static func saved_def(defs: DefLibrary, id: String, section: Variant) -> ScenarioDef:
	if id == ScenarioDef.SANDBOX_ID:
		# Rebuilt from the saved choices; bad or missing ones are defaults. A
		# park saved before choices had a generator number was made by 1.
		var options: Variant = section.get("sandbox") if section is Dictionary else null
		var choices: Dictionary = (options as Dictionary).duplicate() if options is Dictionary else {}
		if not choices.has("generator"):
			choices["generator"] = 1
		var made: ScenarioDef = ScenarioDef.make_sandbox(choices)
		var kept: Variant = (section as Dictionary).get("rules") if section is Dictionary else null
		if kept is Dictionary:
			put_sandbox_rules(made, kept)
		fill_sandbox_research(defs, made)
		return made
	if not id.begins_with(ScenarioDef.PLAYER_PREFIX):
		# One of ours: today's file, with the rules the park started with
		# put back unless today's only help (ScenarioRules).
		var file_def: ScenarioDef = defs.scenario(id)
		if file_def == null or file_def.editor or file_def.designer:
			return file_def
		var rules: Variant = ScenarioRules.saved_rules(id, section)
		return ScenarioRules.merged(file_def, rules) if rules is Dictionary else file_def
	var custom: Variant = (section as Dictionary).get("custom") if section is Dictionary else null
	if not (custom is Dictionary) or (custom as Dictionary).get("id") != id:
		return null
	var def_read: ScenarioDef = DefLoader.new().read_scenario(custom, defs)
	if def_read != null:
		def_read.custom_data = (custom as Dictionary).duplicate(true)
	return def_read


## Older saves have no rescue_streak or low_rating_months: both start at 0.
func from_dict(park: Park, data: Dictionary) -> bool:
	var id: String = SimRead.text_at(data, "def", "")
	def = null
	if id != "":
		# SaveStore may have read a player's scenario already.
		var known: ScenarioDef = park.scenario.def if park.scenario != null else null
		def = known if known != null and known.id == id else saved_def(park.defs, id, data)
	if id != "" and def == null:
		return false
	# The designer's field has no gate; the world saves none it can read.
	if def != null and def.designer:
		park.world.gate_tile = Vector2i(-1, -1)
	outcome = SimRead.int_at(data, "outcome", 0, Outcome.LOST, 0) as Outcome
	park_open = SimRead.bool_at(data, "park_open", true)
	milestones_done = []
	var count: int = def.milestones.size() if def != null else 0
	var done: Array = SimRead.array_at(data, "milestones_done", 64)
	for i: int in count:
		milestones_done.append(i < done.size() and done[i] is bool and bool(done[i]))
	end_tick = SimRead.int_at(data, "end_tick", -1, 2147483647, -1)
	lost_reason = SimRead.text_at(data, "lost_reason", "")
	won_value = SimRead.int_at(data, "won_value", -SimRead.MAX_CENTS, SimRead.MAX_CENTS, 0)
	rescue_streak = SimRead.int_at(data, "rescue_streak", 0, Objectives.MAX_MONTHS, 0)
	low_rating_months = SimRead.int_at(data, "low_rating_months", 0, Objectives.MAX_MONTHS, 0)
	start_errors = PackedStringArray()
	draft = null
	# Underground building comes from the scenario's rules (ScenarioRules). An
	# editing session may always dig (ScenarioEditor).
	park.world.underground = def != null and (def.underground or def.editor)
	if def != null and def.editor and park.world.gate_node == 0:
		# A session with no gate yet: the world saves none it can read.
		park.world.gate_tile = Vector2i(-1, -1)
		park.world.gate_dir = 0
	if def != null and def.editor:
		var draft_data: Variant = data.get("draft")
		draft = ScenarioDraft.from_dict(draft_data, park.world.width, park.world.height) if draft_data is Dictionary else null
		if draft == null:
			return false
	return true
