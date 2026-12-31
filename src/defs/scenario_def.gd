# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ScenarioDef
extends RefCounted
## One scenario (SCENARIOS). JSON in data/scenarios/.

var id: String = ""
var name: String = ""
var blurb: String = ""
var difficulty: int = 1
var map_size: Vector2i = Vector2i(48, 48)
## Terrain recipe, trees, owned area, gate and road, as the game-designer
## writes them. ScenarioState.start() reads it.
var map: Dictionary = {}
var start_month: int = 2
var cash: int = 0
var guest_cash_min: int = 6000
var guest_cash_max: int = 14000
var admission: String = "rides"
var entrance_fee: int = 0
var guest_limit: int = 2000
var park_rating: int = 500
## Def ids the player may build, of every kind.
var available: PackedStringArray = PackedStringArray()
## {"kind": "guests", "target": 250, "deadline_months": 10}
var objective: Dictionary = {}
var milestones: Array[Dictionary] = []
## The park already there at the start (SCENARIOS 1.1, 26): rides, coasters,
## stalls, paths, items, scenery, staff and litter. StartingPark places it.
## Empty for an empty park.
var existing: Dictionary = {}
## VIP visits the scenario sets (DESIGN 7.19, VipVisit): {"months": [N, ...]}.
var vip: Dictionary = {}
## Climate for weather (DESIGN 16.1): "temperate", "warm_coast", "highland"
## or "dry_heat". Empty keeps the Phase 2 rule: no weather, 20 C, season 1.0.
var climate: String = ""
## Loans (DESIGN 13.5): the starting balance, the most the park may owe, and
## the annual rate in basis points (600 is 6%). A maximum of 0 means no loans.
var loan: int = 0
var max_loan: int = 0
var loan_rate: int = 0
## Ids that start locked and unlock by research, highest priority first
## (DESIGN 15.4). An id that is also in "available" is open from the start.
var research: PackedStringArray = PackedStringArray()
## The research funding a new park starts with (DESIGN 15.1): "none", "low",
## "normal" or "high". Empty keeps the rule of Research.start(). Read only
## when a park starts, never on a load.
var research_funding: String = ""
## True: the park rating is worked out each day (DESIGN 17.1) and yearly
## awards are judged (17.3). False: the Phase 2 rule, the rating stays at
## park_rating and there are no awards.
var live_rating: bool = false
## True: unhappy guests break path items (DESIGN 7.16) and security guards
## can be hired (12.4). False: the Phase 2 rule, no vandalism and no guards.
var vandalism: bool = false
## True: the night rules of DESIGN 16.6 apply in the night phase of the light
## cycle: fewer arrivals (f_night, 7.4) and guests unhappy on unlit paths
## (7.6, T39). False: the light cycle is only in the picture and no rule
## changes, so older scenarios play as before.
var night: bool = false
## True: garden beds dry out and wilt unless handymen water them, and grass
## grows long unless they mow it (DESIGN 11.8, 12.2). False: beds stay fresh
## and grass stays short, as in older scenarios.
var gardens: bool = false
## True: guests come in groups, couples, families and teens, who choose,
## ride and leave together (DESIGN 7.18). False: every guest comes alone, as
## in older scenarios.
var groups: bool = false
## True: this park can't be lost, only won. For the tutorial.
var no_loss: bool = false
## True: paths, queues, track, stations and ride gates may be built below
## the terrain surface (DESIGN 5.9). False: the terrain is in the way, as in
## older scenarios.
var underground: bool = false
## True only for the track designer's field (DESIGN 4.4), which no data
## file can ask for. ScenarioState.start() then makes the flat field.
var designer: bool = false
## True only for a scenario editing session (DESIGN 4.3): building and
## terrain are free, time stands still, everything can be placed, and
## ScenarioState.draft holds the scenario being made. No file can ask for it.
var editor: bool = false
## True for a scenario a player made (ScenarioStore). custom_data then holds
## the file's data, which a park save keeps so the park still loads after
## the scenario is edited or deleted. No file can ask for either.
var custom: bool = false
var custom_data: Dictionary = {}
## True for a sandbox park (DESIGN 4.2): no goal, no loss, its manual saves
## go with the sandbox ones (SaveStore.mode_of).
var sandbox: bool = false
## False: money off (DESIGN 4.2). No ledger, building and running cost
## nothing, guests pay nothing and never refuse for price.
var money: bool = true
## True: research from scratch. ScenarioState fills research and available
## from the definitions at the start and after a load (DESIGN 15.5). Code only.
var research_scratch: bool = false
## The checked choices a sandbox was made from (make_sandbox). A save keeps
## them, so the park loads again with the same rules. Code only.
var sandbox_options: Dictionary = {}

## Fields only code may set. The loader refuses them in a file.
const CODE_ONLY: PackedStringArray = ["designer", "editor", "custom", "custom_data", "research_scratch", "sandbox_options"]
## The id of a sandbox made from the player's choices. No file may use it.
const SANDBOX_ID: String = "sandbox_custom"
## Sandbox choices (DESIGN 4.2).
const SANDBOX_SIZES: PackedInt32Array = [32, 48, 64, 80, 96, 128]
const SANDBOX_TERRAINS: PackedStringArray = ["flat", "hills", "lake", "valley", "island", "mountain"]
const SANDBOX_CLIMATES: PackedStringArray = ["temperate", "warm_coast", "highland", "dry_heat"]
const SANDBOX_ADMISSIONS: PackedStringArray = ["rides", "entrance", "both"]
const SANDBOX_RESEARCH: PackedStringArray = ["open", "scratch"]
## Far ceilings on the money choices, in cents ($10,000,000 each).
const SANDBOX_MAX_CASH: int = 1000000000
const SANDBOX_MAX_LOAN: int = 1000000000
## The map generator's version. The same choices and seed give the same map
## for as long as a generator version is kept; a changed generator gets a
## new number and the old one stays for parks made with it.
const SANDBOX_GENERATOR: int = 1
const SANDBOX_DEFAULTS: Dictionary = {
	"size": 64, "terrain": "hills", "seed": 1, "climate": "temperate", "money": true,
	"research": "open", "admission": "rides", "cash": 20000000, "max_loan": 5000000,
	"generator": SANDBOX_GENERATOR,
}
## The id of a scenario editing session. No file in data/ may use it.
const EDITOR_ID: String = "scenario_editor"
## Every player made scenario's id starts with this. No file in data/ may
## use it, and a win in such a park never counts for the campaign.
const PLAYER_PREFIX: String = "my_"

## The id of the track designer's field. No file in data/ may use it.
const DESIGNER_ID: String = "track_designer"
## Height of the designer's flat field, so there is room to dig a lake.
const DESIGNER_BASE: int = 12


## The track designer's field: a flat 64 by 64 map (48 by 48 before 2026-12-24; sessions saved then keep their size) at DESIGNER_BASE, all
## owned, money off, no guests, everything available, no goal.
static func make_designer() -> ScenarioDef:
	var d: ScenarioDef = ScenarioDef.new()
	d.id = DESIGNER_ID
	d.name = "Track designer"
	d.map_size = Vector2i(64, 64)
	d.map = {"base": DESIGNER_BASE}
	d.guest_limit = 0
	d.no_loss = true
	d.designer = true
	d.underground = true
	return d


## The scenario of an editing session: everything can be placed, no goal, no
## loss. The map is whatever the session holds.
static func make_editor() -> ScenarioDef:
	var d: ScenarioDef = ScenarioDef.new()
	d.id = EDITOR_ID
	d.name = "Scenario editor"
	d.guest_limit = 0
	d.no_loss = true
	d.editor = true
	return d


## A copy that shares nothing with this one: every field, lists and
## dictionaries deep. For a running park whose rules differ from the file's
## (ScenarioRules).
func copy() -> ScenarioDef:
	var d: ScenarioDef = ScenarioDef.new()
	for prop: Dictionary in get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var key: StringName = prop["name"]
		var value: Variant = get(key)
		if value is Dictionary:
			d.set(key, (value as Dictionary).duplicate(true))
		elif value is Array:
			d.set(key, (value as Array).duplicate(true))
		elif value is PackedStringArray:
			d.set(key, (value as PackedStringArray).duplicate())
		else:
			d.set(key, value)
	return d



## The sandbox choices, checked: every key of SANDBOX_DEFAULTS, a bad or
## missing value replaced by its default, a number clamped into its range,
## a size moved to the nearest allowed one. Unknown keys are dropped. Pure.
static func sandbox_choices(options: Dictionary) -> Dictionary:
	var out: Dictionary = SANDBOX_DEFAULTS.duplicate()
	var size: Variant = options.get("size")
	if _whole(size):
		var best: int = SANDBOX_SIZES[0]
		for allowed: int in SANDBOX_SIZES:
			if absi(allowed - int(size)) < absi(best - int(size)):
				best = allowed
		out["size"] = best
	for pair: Array in [["terrain", SANDBOX_TERRAINS], ["climate", SANDBOX_CLIMATES], ["admission", SANDBOX_ADMISSIONS], ["research", SANDBOX_RESEARCH]]:
		var v: Variant = options.get(pair[0])
		if v is String and (pair[1] as PackedStringArray).has(v):
			out[pair[0]] = v
	if options.get("money") is bool:
		out["money"] = options["money"]
	var seed_value: Variant = options.get("seed")
	if _whole(seed_value):
		out["seed"] = clampi(int(seed_value), 0, 2147483647)
	if _whole(options.get("cash")):
		out["cash"] = clampi(int(options["cash"]), 0, SANDBOX_MAX_CASH)
	if _whole(options.get("max_loan")):
		out["max_loan"] = clampi(int(options["max_loan"]), 0, SANDBOX_MAX_LOAN)
	if _whole(options.get("generator")) and int(options["generator"]) >= 1 and int(options["generator"]) <= SANDBOX_GENERATOR:
		out["generator"] = int(options["generator"])
	return out


static func _whole(v: Variant) -> bool:
	if v is int:
		return absi(v) < 4000000000000000
	return v is float and is_finite(v) and absf(v) < 4.0e15 and floorf(v) == v


## A sandbox made from the player's choices (DESIGN 4.2, sandbox_choices):
## a map recipe for ScenarioState.start() from the terrain preset and the
## seed, all land owned, the gate on the south edge with a flat square
## around it, no goal and no loss. The same choices give the same scenario.
## Research from scratch is filled in by ScenarioState, which has the
## definitions. Pure.
static func make_sandbox(options: Dictionary) -> ScenarioDef:
	var c: Dictionary = sandbox_choices(options)
	var d: ScenarioDef = ScenarioDef.new()
	d.id = SANDBOX_ID
	d.name = "Sandbox"
	d.blurb = "A park of your own. No goal. Build what you like."
	var n: int = int(c["size"])
	d.map_size = Vector2i(n, n)
	d.start_month = 2
	d.climate = c["climate"]
	d.money = c["money"]
	d.cash = int(c["cash"]) if d.money else 0
	d.max_loan = int(c["max_loan"]) if d.money else 0
	d.loan_rate = 600
	d.admission = c["admission"]
	d.guest_limit = 2000
	d.live_rating = true
	d.vandalism = true
	d.night = true
	# Beds dry, grass grows, handymen water and mow (DESIGN 11.8, 12.2). A
	# sandbox saved before this keeps its grounds off: the grounds record in
	# its save says so (Grounds.from_dict).
	d.gardens = true
	d.groups = true
	d.underground = true
	d.no_loss = true
	d.sandbox = true
	d.research_scratch = str(c["research"]) == "scratch"
	d.sandbox_options = c
	# Only generator 1 exists today.
	d.map = sandbox_map(n, str(c["terrain"]), int(c["seed"]))
	return d


## The map recipe of a sandbox: size n, a terrain preset, a seed. Pure.
static func sandbox_map(n: int, terrain: String, seed_value: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var base: int = 12
	var gx: int = n / 2
	var start_path: Array = []
	for y: int in range(n - 4, n - 12, -1):
		start_path.append([gx, y])
	var hills: Array = []
	var terraces: Array = []
	var water: Array = []
	match terrain:
		"hills":
			for i: int in maxi(4, n * n / 300):
				var h: int = rng.randi_range(-3, 6)
				hills.append({"x": rng.randi_range(0, n), "y": rng.randi_range(0, n - 14), "r": rng.randi_range(3, maxi(4, n / 8)), "h": h if h != 0 else 4})
		"lake":
			var cx: int = rng.randi_range(n / 3, 2 * n / 3)
			var cy: int = rng.randi_range(n / 4, n / 2)
			var rx: int = rng.randi_range(n / 7, n / 5)
			var ry: int = rng.randi_range(n / 8, n / 6)
			terraces.append({"z": base - 4, "ellipse": [cx, cy, rx, ry], "slope": 3, "wander": 2, "seed": seed_value})
			water.append({"level": base - 1, "ellipse": [cx, cy, rx + 1, ry + 1], "wander": 2, "seed": seed_value})
			for i: int in maxi(2, n * n / 1200):
				hills.append({"x": rng.randi_range(0, n), "y": rng.randi_range(0, n - 14), "r": rng.randi_range(3, 6), "h": rng.randi_range(2, 5)})
		"valley":
			var y0: int = rng.randi_range(n / 5, n / 2)
			var y1: int = rng.randi_range(n / 5, n / 2)
			var ym: int = rng.randi_range(n / 5, n / 2)
			var width: int = rng.randi_range(3, 5)
			var line: Array = [[-2, y0, width + 4], [n / 2, ym, width + 4], [n + 2, y1, width + 4]]
			terraces.append({"z": base - 5, "line": line, "slope": 6, "wander": 1, "seed": seed_value})
			water.append({"level": base - 3, "line": [[-2, y0, width], [n / 2, ym, width], [n + 2, y1, width]], "wander": 1, "seed": seed_value})
			for i: int in maxi(3, n * n / 600):
				var hx: int = rng.randi_range(0, n)
				var hy: int = rng.randi_range(0, n - 14)
				hills.append({"x": hx, "y": hy, "r": rng.randi_range(3, maxi(4, n / 10)), "h": rng.randi_range(3, 7)})
		"island":
			var band: int = maxi(4, n / 8)
			var gap: int = 5
			var low: int = base - 6
			for area: Array in [[0, 0, n - 1, band], [0, 0, band, n - 1], [n - 1 - band, 0, n - 1, n - 1],
					[0, n - 1 - band, gx - gap, n - 1], [gx + gap, n - 1 - band, n - 1, n - 1]]:
				terraces.append({"z": low, "area": area, "slope": 4, "wander": 3, "seed": seed_value})
			water.append({"level": base - 1, "area": [0, 0, n - 1, n - 1]})
			for i: int in maxi(2, n * n / 1200):
				hills.append({"x": rng.randi_range(band + 4, n - band - 4), "y": rng.randi_range(band + 4, n - band - 14), "r": rng.randi_range(3, 6), "h": rng.randi_range(2, 5)})
		"mountain":
			var mx: int = n / 2 + rng.randi_range(-n / 8, n / 8)
			var my: int = n / 3 + rng.randi_range(-n / 10, n / 10)
			hills.append({"x": mx, "y": my, "r": maxi(6, n / 3), "h": 14})
			hills.append({"x": mx + rng.randi_range(-3, 3), "y": my + rng.randi_range(-3, 3), "r": maxi(4, n / 5), "h": 12})
			hills.append({"x": mx + rng.randi_range(-2, 2), "y": my + rng.randi_range(-2, 2), "r": maxi(3, n / 9), "h": 8})
	# Flat land around the gate, whatever the preset.
	terraces.append({"z": base, "area": [gx - 6, n - 12, gx + 6, n - 3], "slope": 3})
	return {
		"base": base, "hills": hills, "terraces": terraces, "water": water,
		"owned": [0, 0, n - 1, n - 3], "gate": {"x": gx, "y": n - 3, "dir": 2}, "road_from": [gx, n - 1],
		"start_path": start_path, "seed": seed_value,
		"trees": [
			{"def": "tree_oak", "count": n * n / 300, "seed": seed_value % 1000000000 + 1, "inside_owned": true},
			{"def": "tree_pine", "count": n * n / 400, "seed": seed_value % 1000000000 + 2, "inside_owned": true},
		],
	}
