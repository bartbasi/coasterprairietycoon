# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name Fireworks
extends RefCounted
## Fireworks shows (DESIGN 19, ECONOMY 12): the park's shows and the one that
## is running. The light cycle owns it (DayNight.fireworks) and runs it from
## DayNight.refresh() at the start of every tick, after the commands.
##
## A show is a music track, a schedule and up to 200 cues. A cue is a time in
## milliseconds from the start of the music, a launch pad (a scenery item id),
## an effect, a color and a height. It fires on tick start + ms / 50, which is
## the cue time times 20, rounded down (19.4).
##
## A show due on a night starts at phase position 7,500 of the light cycle and
## lasts its track's length. At its start it charges the sum of its cue costs
## to L34 and records the tiles of the pads it uses; guests within 40 tiles of
## one of them stop and watch (GuestStore). Cues on a pad that is gone are
## skipped and not charged.
##
## With no show in the park this class draws no random number, changes no
## number and saves nothing, so parks without shows play and hash as before.
##
## Events for the view and the sound:
## "fireworks.started" {"slot", "name", "track", "start", "end", "cost", "cues"}
## "fireworks.cue" {"slot", "cue", "effect", "color", "height", "height_m",
##     "pos": Vector3, "size", "seed", "tick"}
## "fireworks.ended" {"slot", "name", "tick"}
## "fireworks.cancelled" {"slot", "name", "cost", "text"}: not enough cash.

## DESIGN 19.2, in the order the view uses (fireworks_view.gd KINDS).
const EFFECTS: PackedStringArray = ["peony", "ring", "willow", "crackle", "comet", "palm", "strobe", "fountain"]
const EFFECT_NAMES: PackedStringArray = ["Peony", "Ring", "Willow", "Crackle", "Comet", "Palm", "Strobe", "Fountain"]
## ECONOMY 12, cents per cue per run, by effect.
const CUE_COSTS: PackedInt32Array = [300, 400, 400, 300, 200, 400, 300, 100]
const HEIGHTS: PackedStringArray = ["ground", "low", "mid", "high"]
const HEIGHT_NAMES: PackedStringArray = ["Ground", "Low", "Mid", "High"]
## Burst height above the pad in meters, by height.
const HEIGHT_M: PackedInt32Array = [0, 20, 40, 60]
## The heights each effect allows (19.2), bits over HEIGHTS: ground 1, low 2,
## mid 4, high 8.
const EFFECT_HEIGHTS: PackedInt32Array = [14, 12, 12, 6, 14, 12, 6, 1]
## Burst radius in meters by height, for the picture.
const BURST_SIZE: PackedFloat32Array = [5.0, 9.0, 13.0, 17.0]
const COLORS: PackedStringArray = ["red", "gold", "green", "blue", "violet", "white"]
const COLOR_NAMES: PackedStringArray = ["Red", "Gold", "Green", "Blue", "Violet", "White"]
## Schedules (19.4): off, every night, every 2nd night (cycle number even),
## every 4th night (cycle number a multiple of 4).
const SCHEDULES: PackedStringArray = ["off", "every", "second", "fourth"]
const SCHEDULE_NAMES: PackedStringArray = ["Off", "Every night", "Every 2nd night", "Every 4th night"]

const MAX_SHOWS: int = 5
const MAX_CUES: int = 200
const MAX_PADS: int = 16
const MAX_NAME: int = 32
## Guests within this many tiles of a pad the show uses watch (19.4). The
## distance is the larger of the x and y steps, like the other "within n
## tiles" rules (7.22).
const WATCH_RADIUS: int = 40
## Happiness at the end of a show: 2 per cue, at most 150 (thousandths).
const WATCH_GAIN_PER_CUE: int = 2000
const WATCH_GAIN_MAX: int = 150000
## A show starts here in the light cycle and ends by LATEST_END (19.4).
const START_POSITION: int = 7500
const LATEST_END: int = 11100
const LEDGER: String = "L34"
## Milliseconds per tick: a cue at ms fires ms / 50 ticks after the start.
const MS_PER_TICK: int = 50
const LAUNCH_PAD: String = "launch_pad"


## One show. Cues are kept sorted by time, then by id.
class Show:
	extends RefCounted
	var name: String = ""
	var track: String = ""
	var schedule: int = 0
	## {"id", "ms", "pad", "effect", "color", "height"}: ints and id strings.
	var cues: Array[Dictionary] = []
	var next_cue: int = 1

	func cue_index(id: int) -> int:
		for i: int in cues.size():
			if int(cues[i]["id"]) == id:
				return i
		return -1

	func sort_cues() -> void:
		cues.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["ms"]) != int(b["ms"]):
				return int(a["ms"]) < int(b["ms"])
			return int(a["id"]) < int(b["id"]))

	func to_dict() -> Dictionary:
		var list: Array = []
		for c: Dictionary in cues:
			list.append([int(c["id"]), int(c["ms"]), int(c["pad"]), str(c["effect"]), str(c["color"]), str(c["height"])])
		return {"name": name, "track": track, "schedule": SCHEDULES[schedule], "next_cue": next_cue, "cues": list}


## Slots 1 to 5 are shows[0] to shows[4]; null is an empty slot.
var shows: Array[Show] = []
## The show running now: its slot (0 for none), start and end ticks, the
## tiles of the pads it uses, how many cues it charged, and what it cost.
var run_slot: int = 0
var run_start: int = 0
var run_end: int = 0
var run_pads: Array[Vector2i] = []
var run_cues: int = 0
var run_cost: int = 0
## Shows run so far, and the cycle of the last one (-1 for none). VIP visits
## and scenario goals can read them.
var runs_total: int = 0
var last_run_cycle: int = -1
## The next cue of the running show to look at. Rebuilt from the tick, never
## saved.
var _cursor: int = 0


func _init() -> void:
	shows.resize(MAX_SHOWS)


# Reads, all pure -------------------------------------------------------------

func show_at(slot: int) -> Show:
	if slot < 1 or slot > MAX_SHOWS:
		return null
	return shows[slot - 1]


## Slots that hold a show, lowest first.
func slots() -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in MAX_SHOWS:
		if shows[i] != null:
			out.append(i + 1)
	return out


## The lowest free slot, 0 when all 5 are taken.
func free_slot() -> int:
	for i: int in MAX_SHOWS:
		if shows[i] == null:
			return i + 1
	return 0


## True when the park has anything to save.
func has_data() -> bool:
	return not slots().is_empty() or run_slot != 0 or runs_total > 0


static func effect_index(effect: String) -> int:
	return EFFECTS.find(effect)


## True when the effect can burst at that height (19.2).
static func effect_allows(effect: String, height: String) -> bool:
	var e: int = EFFECTS.find(effect)
	var h: int = HEIGHTS.find(height)
	return e >= 0 and h >= 0 and (EFFECT_HEIGHTS[e] & (1 << h)) != 0


## Cents one cue costs per run (ECONOMY 12). The balance data may override
## each with firework_<effect>_cost.
static func cue_cost(park: Park, effect: String) -> int:
	var e: int = EFFECTS.find(effect)
	if e < 0:
		return 0
	return park.defs.balance_int("firework_%s_cost" % effect, CUE_COSTS[e]) if park != null else CUE_COSTS[e]


static func cue_tick(cue: Dictionary) -> int:
	return int(cue["ms"]) / MS_PER_TICK


## The show's length in ticks, 0 when its track is missing.
static func length_ticks(park: Park, s: Show) -> int:
	var track: ShowTrackDef = park.defs.show_track(s.track)
	return track.length_ticks() if track != null else 0


## True when the show's schedule is due on light cycle n (19.4).
static func schedule_due(schedule: int, cycle: int) -> bool:
	match schedule:
		1:
			return true
		2:
			return cycle % 2 == 0
		3:
			return cycle % 4 == 0
	return false


## The slot of the show due on cycle n: the lowest numbered one whose
## schedule is due and that has a cue and a track. 0 for none.
func due_slot(park: Park, cycle: int) -> int:
	for i: int in MAX_SHOWS:
		var s: Show = shows[i]
		if s != null and not s.cues.is_empty() and schedule_due(s.schedule, cycle) and length_ticks(park, s) > 0:
			return i + 1
	return 0


## True when a show is due on the night of the cycle this tick is in. Used
## for f_night (7.4).
func show_tonight(park: Park, tick: int) -> bool:
	return due_slot(park, DayNight.cycle_at(tick)) != 0


## True when a show is due on a night that starts (phase position 7,200)
## at a tick from from_tick up to but not including to_tick. For VIP demands
## (7.19).
func show_due_between(park: Park, from_tick: int, to_tick: int) -> bool:
	if to_tick <= from_tick or slots().is_empty():
		return false
	var cycle: int = DayNight.cycle_at(maxi(0, from_tick))
	var last: int = DayNight.cycle_at(maxi(0, to_tick - 1))
	for n: int in range(cycle, mini(last, cycle + 1000) + 1):
		var night: int = n * DayNight.CYCLE_TICKS + DayNight.NIGHT_START
		if night >= from_tick and night < to_tick and due_slot(park, n) != 0:
			return true
	return false


## True when a show is running at this tick (from its start to its end).
func is_running(tick: int) -> bool:
	return run_slot != 0 and tick >= run_start and tick <= run_end


## The end tick of the running show when a guest on this tile at this tick
## would watch it, else -1 (19.4).
func watch_end(tile: Vector2i, tick: int) -> int:
	if run_slot == 0 or tick < run_start or tick >= run_end:
		return -1
	for pad: Vector2i in run_pads:
		if absi(tile.x - pad.x) <= WATCH_RADIUS and absi(tile.y - pad.y) <= WATCH_RADIUS:
			return run_end
	return -1


## Happiness a watching guest gains at the end of the running show.
func watch_gain() -> int:
	return mini(WATCH_GAIN_MAX, WATCH_GAIN_PER_CUE * run_cues)


## The scenery record of a launch pad, or {} when the id is not one.
static func pad_item(park: Park, pad_id: int) -> Dictionary:
	var item: Dictionary = park.world.scenery_item(pad_id)
	if item.is_empty():
		return {}
	var def: SceneryDef = park.defs.scenery_item(str(item.get("def", "")))
	if def == null or def.role != LAUNCH_PAD:
		return {}
	return item


## Every launch pad in the park, by id order.
static func pad_ids(park: Park) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var roles: Dictionary[String, bool] = {}
	for id: int in park.world.scenery_ids:
		var def_id: String = str(park.world.scenery_item(id).get("def", ""))
		if not roles.has(def_id):
			var def: SceneryDef = park.defs.scenery_item(def_id)
			roles[def_id] = def != null and def.role == LAUNCH_PAD
		if roles[def_id]:
			out.append(id)
	return out


## The cost of one run of the show now: cues on pads that exist (ECONOMY 12).
func run_cost_of(park: Park, s: Show) -> int:
	var total: int = 0
	for c: Dictionary in s.cues:
		if not pad_item(park, int(c["pad"])).is_empty():
			total += cue_cost(park, str(c["effect"]))
	return total


## The launch event of one cue, as the sim fires it: where it bursts, how big,
## its colors and its seed. {} when its pad is gone. start_tick is the show's
## start, so the preview can use 0.
static func cue_launch(park: Park, slot: int, cue: Dictionary, start_tick: int) -> Dictionary:
	var item: Dictionary = pad_item(park, int(cue["pad"]))
	if item.is_empty():
		return {}
	var tile: Vector2i = item["tile"]
	var h: int = maxi(0, HEIGHTS.find(str(cue["height"])))
	var ground: float = float(int(item["z"]))
	var tick: int = start_tick + cue_tick(cue)
	return {
		"slot": slot, "cue": int(cue["id"]), "effect": str(cue["effect"]), "color": str(cue["color"]),
		"height": str(cue["height"]), "height_m": HEIGHT_M[h],
		"pos": Vector3(tile.x * World.TILE + World.TILE * 0.5, ground + float(HEIGHT_M[h]), tile.y * World.TILE + World.TILE * 0.5),
		"size": BURST_SIZE[h], "seed": cue_seed(park.park_seed, DayNight.cycle_at(start_tick), slot, int(cue["id"])),
		"tick": tick,
	}


## A seed for one cue's picture, from the park seed, the night, the show and
## the cue. Draws nothing from the park's random streams.
static func cue_seed(park_seed: int, cycle: int, slot: int, cue_id: int) -> int:
	var h: int = (park_seed & 0x7fffffff) ^ 0x5bd1e995
	for part: int in [cycle, slot, cue_id]:
		h = (h * 31 + part) & 0x7fffffff
		h ^= h >> 13
		h = (h * 0x5bd1e995) & 0x7fffffff
		h ^= h >> 15
	return h


## The launches of a show's cues that fire from from_tick up to but not
## including to_tick, for a show that starts at start_tick. The running show
## uses it to fire, a view loaded in the middle of a show uses it to put the
## last few seconds of bursts back in the sky, and the editor's preview uses
## it with start_tick 0. Pure.
func launches(park: Park, slot: int, start_tick: int, from_tick: int, to_tick: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var s: Show = show_at(slot)
	if s == null:
		return out
	for c: Dictionary in s.cues:
		var t: int = start_tick + cue_tick(c)
		if t < from_tick:
			continue
		if t >= to_tick:
			break
		var launch: Dictionary = cue_launch(park, slot, c, start_tick)
		if not launch.is_empty():
			out.append(launch)
	return out


## The show's state at a tick, for the view, the sound and a load in the
## middle of a show: {"running": false} or {"running": true, "slot", "name",
## "track", "start", "end", "elapsed", "music_s", "fired", "cues"}. elapsed is
## ticks since the start; music_s the music position in seconds; fired how
## many cues have fired before this tick. Pure.
func state_at(tick: int) -> Dictionary:
	if not is_running(tick):
		return {"running": false}
	var s: Show = show_at(run_slot)
	var elapsed: int = tick - run_start
	var fired: int = 0
	var total: int = 0
	if s != null:
		total = s.cues.size()
		for c: Dictionary in s.cues:
			if cue_tick(c) < elapsed:
				fired += 1
	return {
		"running": true, "slot": run_slot, "name": s.name if s != null else "",
		"track": s.track if s != null else "", "start": run_start, "end": run_end,
		"elapsed": elapsed, "music_s": float(elapsed) / float(SimClock.TICKS_PER_SECOND),
		"fired": fired, "cues": total,
	}


# The tick ------------------------------------------------------------------

## Starts a due show at 7,500, fires the cues of the running one, and ends it.
## Runs inside a tick step (DayNight.refresh).
func tick(park: Park) -> void:
	var now: int = park.clock.tick
	if run_slot != 0:
		if now > run_end:
			_clear_run()
		else:
			_fire(park, now)
			if now == run_end:
				var s: Show = show_at(run_slot)
				park.events.push("fireworks.ended", {"slot": run_slot, "name": s.name if s != null else "", "tick": now})
			return
	if DayNight.position_at(now) != START_POSITION:
		return
	var cycle: int = DayNight.cycle_at(now)
	var slot: int = due_slot(park, cycle)
	if slot != 0:
		_start(park, slot, now, cycle)


func _start(park: Park, slot: int, now: int, cycle: int) -> void:
	var s: Show = show_at(slot)
	var cost: int = 0
	var count: int = 0
	var pads: Array[Vector2i] = []
	for c: Dictionary in s.cues:
		var item: Dictionary = pad_item(park, int(c["pad"]))
		if item.is_empty():
			continue
		cost += cue_cost(park, str(c["effect"]))
		count += 1
		var tile: Vector2i = item["tile"]
		if not pads.has(tile):
			pads.append(tile)
	if count == 0:
		return
	if not park.finance.can_pay(cost):
		park.events.push("fireworks.cancelled", {"slot": slot, "name": s.name, "cost": cost,
				"text": "%s did not go up tonight. It costs %s and the park has %s." % [s.name, Thoughts.money(cost), Thoughts.money(park.finance.cash)]})
		return
	park.finance.add(park, LEDGER, -cost)
	run_slot = slot
	run_start = now
	run_end = mini(now + length_ticks(park, s), now - DayNight.position_at(now) + LATEST_END)
	run_pads = pads
	run_cues = count
	run_cost = cost
	runs_total += 1
	last_run_cycle = cycle
	_cursor = 0
	park.events.push("fireworks.started", {"slot": slot, "name": s.name, "track": s.track, "start": run_start,
			"end": run_end, "cost": cost, "cues": count})
	_fire(park, now)


func _fire(park: Park, now: int) -> void:
	var s: Show = show_at(run_slot)
	if s == null:
		return
	var elapsed: int = now - run_start
	while _cursor < s.cues.size():
		var c: Dictionary = s.cues[_cursor]
		var t: int = cue_tick(c)
		if t > elapsed:
			break
		_cursor += 1
		if t < elapsed:
			continue
		var launch: Dictionary = cue_launch(park, run_slot, c, run_start)
		if not launch.is_empty():
			park.events.push("fireworks.cue", launch)


func _clear_run() -> void:
	run_slot = 0
	run_start = 0
	run_end = 0
	run_pads = []
	run_cues = 0
	run_cost = 0
	_cursor = 0


## Puts the cue cursor where it belongs at this tick: the first cue not fired
## yet. A loaded park and a running show edited while it runs both need it.
func _seek_cursor(tick: int) -> void:
	_cursor = 0
	var s: Show = show_at(run_slot)
	if s == null:
		return
	var elapsed: int = tick - run_start
	while _cursor < s.cues.size() and cue_tick(s.cues[_cursor]) < elapsed:
		_cursor += 1


# Saving ----------------------------------------------------------------------

func to_dict() -> Dictionary:
	var list: Array = []
	for i: int in MAX_SHOWS:
		list.append(shows[i].to_dict() if shows[i] != null else null)
	var out: Dictionary = {"shows": list, "runs": runs_total, "last_cycle": last_run_cycle}
	if run_slot != 0:
		var pads: Array = []
		for t: Vector2i in run_pads:
			pads.append([t.x, t.y])
		out["run"] = {"slot": run_slot, "start": SaveCodec.int_text(run_start), "end": SaveCodec.int_text(run_end),
				"pads": pads, "cues": run_cues, "cost": run_cost}
	return out


## Reads the saved shows. A bad show or cue is dropped, a bad run is dropped;
## nothing here fails the load.
func from_dict(park: Park, data: Dictionary) -> void:
	shows.clear()
	shows.resize(MAX_SHOWS)
	_clear_run()
	runs_total = SimRead.int_at(data, "runs", 0, 1000000000, 0)
	last_run_cycle = SimRead.int_at(data, "last_cycle", -1, 1000000000, -1)
	var list: Array = SimRead.array_at(data, "shows", MAX_SHOWS)
	for i: int in list.size():
		if list[i] is Dictionary:
			shows[i] = show_from_dict(park, list[i])
	var run: Dictionary = SimRead.dict_at(data, "run")
	if run.is_empty():
		return
	var ok: Array = [true]
	var slot: int = SimRead.int_at(run, "slot", 1, MAX_SHOWS, 0)
	var start: int = SaveCodec.text_int(run.get("start"), ok)
	var end: int = SaveCodec.text_int(run.get("end"), ok)
	if not ok[0] or slot == 0 or show_at(slot) == null or start < 0 or end < start or end - start > LATEST_END - START_POSITION:
		return
	var pads: Array[Vector2i] = []
	for raw: Variant in SimRead.array_at(run, "pads", MAX_CUES):
		var t: Variant = SimRead.tile(raw)
		if t is Vector2i and not pads.has(t):
			pads.append(t)
	run_slot = slot
	run_start = start
	run_end = end
	run_pads = pads
	run_cues = SimRead.int_at(run, "cues", 0, MAX_CUES, 0)
	run_cost = SimRead.int_at(run, "cost", 0, 1000000000, 0)
	_seek_cursor(park.clock.tick)


## A show from saved or command data, or null when it is not valid. Cues that
## are not valid are dropped. Pads are not checked: a pad may be gone.
static func show_from_dict(park: Park, d: Dictionary) -> Show:
	var s: Show = Show.new()
	s.name = clean_name(SimRead.text_at(d, "name", "", MAX_NAME * 4))
	s.track = SimRead.text_at(d, "track", "", 64)
	var track: ShowTrackDef = park.defs.show_track(s.track)
	if track == null:
		return null
	if s.name.is_empty():
		s.name = track.name
	s.schedule = maxi(0, SCHEDULES.find(SimRead.text_at(d, "schedule", "off", 16)))
	var length_ms: int = track.length_s * 1000
	var ids: Dictionary[int, bool] = {}
	var top: int = 0
	for raw: Variant in SimRead.array_at(d, "cues", MAX_CUES):
		if not (raw is Array) or (raw as Array).size() != 6:
			continue
		var a: Array = raw
		var cue: Dictionary = {}
		if SimRead.is_int_in(a[0], 1, 1000000000) and SimRead.is_int_in(a[1], 0, length_ms - 1) and SimRead.is_int_in(a[2], 1, 2147483647) \
				and a[3] is String and a[4] is String and a[5] is String:
			cue = make_cue(int(a[0]), int(a[1]), int(a[2]), a[3], a[4], a[5])
		if cue.is_empty() or ids.has(int(cue["id"])):
			continue
		ids[int(cue["id"])] = true
		top = maxi(top, int(cue["id"]))
		s.cues.append(cue)
	s.next_cue = maxi(top + 1, SimRead.int_at(d, "next_cue", 1, 1000000000, 1))
	s.sort_cues()
	return s


## A cue, or {} when the effect, color or height is not valid together.
static func make_cue(id: int, ms: int, pad: int, effect: String, color: String, height: String) -> Dictionary:
	if not EFFECTS.has(effect) or not COLORS.has(color) or not effect_allows(effect, height):
		return {}
	return {"id": id, "ms": ms, "pad": pad, "effect": effect, "color": color, "height": height}


## A show name the player typed: trimmed, without control characters, at
## most 32 characters.
static func clean_name(text: String) -> String:
	var out: String = ""
	for i: int in text.length():
		var c: int = text.unicode_at(i)
		if c >= 32 and c != 127:
			out += char(c)
	return out.strip_edges().left(MAX_NAME)
