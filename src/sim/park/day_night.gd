# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name DayNight
extends RefCounted
## The light cycle (DESIGN 16.6) and the night rules that hang on it.
##
## The cycle is a pure function of the park's tick, so every park has dusk,
## night and dawn in the picture. The rules (f_night on arrivals, guests
## unhappy on unlit paths, T39) only run when the scenario turns the "night"
## switch on (ScenarioDef.night). With the switch off this class draws no
## random number and changes no number, so older parks play on exactly as
## they did.
##
## The lit path count (7.22) is a stored count of light sources per tile. It
## is built from the world, the rides and the stalls, so it is not saved: it is
## marked dirty when something that lights a tile may have changed and rebuilt
## at the start of the next tick. A loaded park rebuilds it at its first tick,
## from the same state, so it gets the same count.

enum Phase { DAY, DUSK, NIGHT, DAWN }

## DESIGN 16.6, in ticks from the start of a cycle.
const CYCLE_TICKS: int = 12000
const DUSK_START: int = 6600
const NIGHT_START: int = 7200
const DAWN_START: int = 11400
const PHASE_IDS: PackedStringArray = ["day", "dusk", "night", "dawn"]
const PHASE_NAMES: PackedStringArray = ["Day", "Dusk", "Night", "Dawn"]
## Reduce motion (DESIGN 21.5): each change of light also takes this many
## ticks of the day phase next to it, so dusk and dawn last twice as long in
## the picture. Rules never use it.
const SOFT_TICKS: int = 600
## A path tile is lit with a light source within this many tiles (16.6).
const LIGHT_RADIUS: int = 2
## f_night in thousandths during the night phase (7.4), and on a night with
## a fireworks show scheduled.
const F_NIGHT: int = 800
const F_NIGHT_SHOW: int = 900
## Happiness lost per second on an unlit path at night, thousandths (7.6).
const UNLIT_LOSS: int = 300
## Chance per second of T39 on an unlit path at night, percent (8.2).
const T39_PERCENT: int = 2

## The scenario's switch. Saved.
var enabled: bool = false
## The park's fireworks shows (DESIGN 19). They run in the night phase
## whether or not the switch is on. Saved in this section, and only when the
## park has a show, so parks without one save as before.
var fireworks: Fireworks = Fireworks.new()
## Light sources within LIGHT_RADIUS of each tile, y * width + x. Rebuilt,
## never saved.
var _count: PackedInt32Array = PackedInt32Array()
var _width: int = 0
var _height: int = 0
var _dirty: bool = true
## What the count was built from, so a command that moves no light source
## (a tree, a price, a hire, a plain path) costs no rebuild: the path item
## version (a lamp goes with its piece through World.clear_item), the map
## size, and a hash of every ride's and stall's lit tiles.
var _key: PackedInt64Array = PackedInt64Array()
## Scratch for a rebuild: the last source that lit each tile. Packed arrays
## are copied on write when passed, so it is a member, not a parameter.
var _stamp: PackedInt32Array = PackedInt32Array()
## Path items that broke or work again since the last build, in order, each
## [items version before, items version after, tile x, tile y, change]:
## change is -1 for a lamp that broke, 1 for one that works again, 0 for
## anything else. When nothing else changed, refresh() applies these to the
## count instead of building it all again; the count comes out the same.
## Never saved.
var _switched: Array[PackedInt64Array] = []
## Most switches kept before refresh() builds everything anyway.
const SWITCHED_MAX: int = 64
## Whole builds of the count so far, for tests. Never saved.
var builds: int = 0


# The cycle, pure -----------------------------------------------------------------

## Ticks since the current cycle began, 0 to 11,999.
static func position_at(tick: int) -> int:
	return posmod(tick, CYCLE_TICKS)


## Whole cycles since the park began.
static func cycle_at(tick: int) -> int:
	@warning_ignore("integer_division")
	return maxi(0, tick) / CYCLE_TICKS


static func phase_at(tick: int) -> Phase:
	var p: int = position_at(tick)
	if p < DUSK_START:
		return Phase.DAY
	if p < NIGHT_START:
		return Phase.DUSK
	if p < DAWN_START:
		return Phase.NIGHT
	return Phase.DAWN


## Every night rule uses the night phase only (16.6).
static func is_night_at(tick: int) -> bool:
	return phase_at(tick) == Phase.NIGHT


## How dark the picture is, 0 for full day to 1 for full night. fraction is
## how far the clock is into the next tick, for smooth drawing between ticks.
## soft is the reduce motion setting. Dusk and dawn ease in and out.
static func darkness(tick: int, fraction: float = 0.0, soft: bool = false) -> float:
	var p: float = float(position_at(tick)) + clampf(fraction, 0.0, 1.0)
	var lead: float = float(SOFT_TICKS) if soft else 0.0
	var dusk_from: float = float(DUSK_START) - lead
	var dusk_len: float = float(NIGHT_START - DUSK_START) + lead
	var dawn_len: float = float(CYCLE_TICKS - DAWN_START) + lead
	if p >= dusk_from and p < float(NIGHT_START):
		return _ease((p - dusk_from) / dusk_len)
	if p >= float(NIGHT_START) and p < float(DAWN_START):
		return 1.0
	if p >= float(DAWN_START):
		return 1.0 - _ease((p - float(DAWN_START)) / dawn_len)
	# Soft dawn runs on into the first ticks of the next day.
	if soft and p < lead:
		return 1.0 - _ease((p + float(CYCLE_TICKS - DAWN_START)) / dawn_len)
	return 0.0


static func phase_id(phase: Phase) -> String:
	return PHASE_IDS[int(phase)]


static func phase_name(phase: Phase) -> String:
	return PHASE_NAMES[int(phase)]


## Ticks until the next phase starts, for a HUD hint.
static func ticks_to_next_phase(tick: int) -> int:
	var p: int = position_at(tick)
	for edge: int in [DUSK_START, NIGHT_START, DAWN_START, CYCLE_TICKS]:
		if p < edge:
			return edge - p
	return CYCLE_TICKS - p


static func _ease(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


# The rules -----------------------------------------------------------------------

## A new park: the switch as the scenario says.
func start(def: ScenarioDef) -> void:
	enabled = def != null and def.night
	_dirty = true


## True in the night phase of a park with the switch on. Pure.
func is_night(park: Park) -> bool:
	return enabled and is_night_at(park.clock.tick)


## f_night in thousandths (7.4). 1000 with the switch off, so the arrival
## rate is the same integer as before. 900 on a night with a fireworks show
## scheduled (19.4). Pure.
func f_night(park: Park) -> int:
	if not is_night(park):
		return 1000
	return F_NIGHT_SHOW if fireworks.show_tonight(park, park.clock.tick) else F_NIGHT


## Something that may light a tile changed: a lamp, ride, stall, shop or
## facility was built, removed, broken or repaired, or a command ran.
func mark_dirty() -> void:
	_dirty = true


## A path item on edge of piece n broke or works again, and the world has
## counted it (World.items_version is past version_before). Marks the count
## stale, as mark_dirty() does, and notes the change for refresh().
func item_switched(park: Park, n: PathNode, edge: int, version_before: int) -> void:
	_dirty = true
	if park.world.items_version == version_before:
		# Nothing changed in the world: nothing to note.
		return
	if _switched.size() >= SWITCHED_MAX:
		# The chain below breaks, so refresh() builds everything.
		_switched.clear()
		return
	var def: SceneryDef = park.defs.scenery_item(n.items[edge])
	var change: int = 0
	if def != null and def.role == "lamp":
		change = 1 if n.item_broken[edge] == 0 else -1
	_switched.append(PackedInt64Array([version_before, park.world.items_version, n.tile.x, n.tile.y, change]))


## Rebuilds the count if it is stale. Called at the start of each tick, after
## the commands, so it runs inside a tick step (ARCHITECTURE 5.4). Does
## nothing with the switch off. Runs the fireworks first, whatever the switch.
func refresh(park: Park) -> void:
	fireworks.tick(park)
	build_count(park)


## Brings the lit tile count up to date when it is stale: the part of
## refresh() that is not the fireworks. Park.after_load calls it, so a
## loader on a worker thread builds the count and the first tick does not.
## The count is the same whenever it is built: it follows only the park.
func build_count(park: Park) -> void:
	if not enabled or not _dirty:
		return
	_dirty = false
	var key: PackedInt64Array = _sources_key(park)
	if key == _key:
		_switched.clear()
		return
	if _only_switched(key):
		# Only path items broke or were repaired since the last build: each
		# lamp is one source, so its square counts one less or one more.
		for s: PackedInt64Array in _switched:
			if s[4] != 0:
				_light_change(Vector2i(int(s[2]), int(s[3])), int(s[4]))
		_switched.clear()
		_key = key
		return
	_switched.clear()
	_key = key
	_rebuild(park)


## True when the count was built for _key and the only change since is the
## items noted in _switched, one after the other with nothing in between.
func _only_switched(key: PackedInt64Array) -> bool:
	if _switched.is_empty() or _key.size() != key.size() or key.is_empty() or _count.size() != _width * _height:
		return false
	for i: int in range(1, key.size()):
		if key[i] != _key[i]:
			return false
	var version: int = _key[0]
	for s: PackedInt64Array in _switched:
		if s[0] != version:
			return false
		version = s[1]
	return version == key[0]


## One source on this tile went (change -1) or came (change 1): the tiles
## within LIGHT_RADIUS count it, as _light() does.
func _light_change(tile: Vector2i, change: int) -> void:
	for y: int in range(maxi(0, tile.y - LIGHT_RADIUS), mini(_height, tile.y + LIGHT_RADIUS + 1)):
		for x: int in range(maxi(0, tile.x - LIGHT_RADIUS), mini(_width, tile.x + LIGHT_RADIUS + 1)):
			_count[y * _width + x] += change


## Everything _rebuild() reads, folded into a few numbers. Pure.
func _sources_key(park: Park) -> PackedInt64Array:
	var w: World = park.world
	var h: int = 17
	for ride_id: int in park.rides.ids:
		var r: Ride = park.rides.ride(ride_id)
		h = h * 31 + ride_id
		h = h * 31 + r.entrance.x * 4099 + r.entrance.y
		h = h * 31 + r.exit.x * 4099 + r.exit.y
		h = h * 31 + r.tile.x * 4099 + r.tile.y
		h = h * 31 + r.rot
		h = h * 31 + r.tiles.size()
		if r.track != null:
			h = h * 31 + r.track.station_tile.x * 4099 + r.track.station_tile.y
			h = h * 31 + r.track.station_dir * 64 + r.track.station_length
			# Track lights (FEATURES F27) light along the whole track.
			if r.extras & RideStore.extra_bit("track_lights") != 0:
				h = h * 31 + r.track.version + 1
	for stall_id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(stall_id)
		h = h * 31 + stall_id
		h = h * 31 + s.tile.x * 4099 + s.tile.y
	return PackedInt64Array([w.items_version, w.width, w.height, park.rides.ids.size(), park.stalls.ids.size(), h, w.face_version])


## Working light sources within 2 tiles of a tile. 0 off the map or before the
## first build. Pure.
func light_count(tile: Vector2i) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= _width or tile.y >= _height:
		return 0
	var i: int = tile.y * _width + tile.x
	return _count[i] if i < _count.size() else 0


func is_lit(tile: Vector2i) -> bool:
	return light_count(tile) > 0


## True when a guest on this tile now loses happiness for the dark (7.6).
## Pure.
func is_dark_here(park: Park, tile: Vector2i) -> bool:
	return is_night(park) and not is_lit(tile)


func _rebuild(park: Park) -> void:
	builds += 1
	var w: World = park.world
	_width = maxi(0, w.width)
	_height = maxi(0, w.height)
	_count = PackedInt32Array()
	_count.resize(_width * _height)
	if _count.is_empty():
		return
	# Each source counts once per tile, however many of its tiles are near.
	_stamp = PackedInt32Array()
	_stamp.resize(_count.size())
	_stamp.fill(0)
	var source: int = 0
	var lamps: Dictionary[String, bool] = {}
	for node_id: int in w.paths.ids:
		var n: PathNode = w.paths.node(node_id)
		if n == null:
			continue
		for edge: int in 4:
			var item: String = n.items[edge]
			if item == "" or n.item_broken[edge] != 0:
				continue
			if not lamps.has(item):
				var def: SceneryDef = park.defs.scenery_item(item)
				lamps[item] = def != null and def.role == "lamp"
			if lamps[item]:
				source += 1
				_light(n.tile, source)
	# A neon sign on a wall (FEATURES F26) lights the tile it faces.
	for face_id: int in w.face_ids():
		var sign: SceneryDef = park.defs.scenery_item(str(w.scenery_item(face_id).get("def", "")))
		var faced: Vector2i = w.faced_tile(face_id)
		if sign != null and sign.role == "neon" and w.in_map(faced):
			source += 1
			_light(faced, source)
	for ride_id: int in park.rides.ids:
		var r: Ride = park.rides.ride(ride_id)
		source += 1
		for t: Vector2i in r.body_tiles():
			_light(t, source)
		for gate: Vector2i in [r.entrance, r.exit]:
			if gate.x >= 0:
				_light(gate, source)
		for t: Vector2i in RideStore.track_light_tiles(r):
			_light(t, source)
	for stall_id: int in park.stalls.ids:
		source += 1
		_light(park.stalls.stall(stall_id).tile, source)


func _light(tile: Vector2i, source: int) -> void:
	for y: int in range(maxi(0, tile.y - LIGHT_RADIUS), mini(_height, tile.y + LIGHT_RADIUS + 1)):
		for x: int in range(maxi(0, tile.x - LIGHT_RADIUS), mini(_width, tile.x + LIGHT_RADIUS + 1)):
			var i: int = y * _width + x
			if _stamp[i] != source:
				_stamp[i] = source
				_count[i] += 1


# Saving --------------------------------------------------------------------------

func to_dict() -> Dictionary:
	var out: Dictionary = {"night": enabled}
	if fireworks.has_data():
		out["fireworks"] = fireworks.to_dict()
	return out


## Older saves have no section or no field: the switch stays off.
func from_dict(park: Park, data: Dictionary) -> bool:
	enabled = SimRead.bool_at(data, "night", false)
	fireworks = Fireworks.new()
	fireworks.from_dict(park, SimRead.dict_at(data, "fireworks"))
	_dirty = true
	_key = PackedInt64Array()
	_switched.clear()
	return true
