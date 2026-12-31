# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideArea
extends CommandArea
## Ride, stall and facility commands that are not about track pieces.
## Commands are untrusted (they can come from a replay), so every field is
## checked here before anything changes.
##
## Error codes: unknown_id, bad_value, bad_key, bad_name, not_available,
## off_map, not_owned, not_level, water, blocked, no_cash, not_beside,
## not_closed, not_empty, not_open, undo_blocked, price_fixed, not_tracked,
## not_complete, track_gap, demolishing, not_demolishing, not_crashed, not_paintable, not_counter, has_counter, the dock codes in
## BoatHire.dock_problem() and the open problems in RideStore.open_problem().

@warning_ignore_start("integer_division")

const BAD: int = -2147483648
const NAME_MAX: int = 40
const RIDE_PRICE_MAX: int = 4000
const RESTROOM_FEE_MAX: int = 1000
## A ride's entrance or exit stands level with its station. Over ground up
## to this many meters lower it stands on a plinth (DESIGN 9.1); ground
## higher than the station, or lower still, refuses it with not_level.
const PLINTH_MAX: int = 2
const SET_KEYS: PackedStringArray = ["price", "duration_s", "power", "laps", "min_wait_s", "max_wait_s", "load_rule", "inspect_days", "boats", "music"]


## paint, when given: the colors to build it in, SLOTS ints (ride_paint).
static func ride_place(def_id: String, x: int, y: int, rot: int, paint: Array = []) -> Dictionary:
	var out: Dictionary = {"type": "ride_place", "def": def_id, "x": x, "y": y, "rot": rot}
	if not paint.is_empty():
		out["paint"] = paint
	return out


## Fits an extra on a ride: on a flat ride one of RideStore.EXTRA_IDS that
## its definition lists (FEATURES F4), on a tracked ride a coaster extra
## (F27). RideStore.extra_price_for(), ledger L20, counted in what demolishing
## pays back. Refused with "not_extra" when the ride can not take it,
## "no_photo" for the better ride camera on a track without an on-ride photo
## piece, "has_extra" when fitted, "extras_full" at RideStore.EXTRAS_MAX, or
## "no_cash". No removal and no undo in wave 1.
static func ride_extra(ride_id: int, extra: String) -> Dictionary:
	return {"type": "ride_extra", "ride": ride_id, "extra": extra}


## Sends a ride away for an overhaul (FEATURES F5): RideStore.overhaul_price(),
## ledger L20. It closes at once and comes back after RideStore.OVERHAUL_TICKS
## with condition 100 and the age of a ride 3 months old, still closed.
## Refused with "too_young" under RideStore.OVERHAUL_AGE months, "overhaul"
## while one is under way, the open_problem codes for a ride that is broken,
## testing, crashed, building or being demolished, or "no_cash". No undo.
static func ride_overhaul(ride_id: int) -> Dictionary:
	return {"type": "ride_overhaul", "ride": ride_id}


## Paints a ride: paint is PaintPalette.SLOTS ints, each a color index or -1
## for the model's own color. Free, any state, undoable. Refused with
## "not_paintable" when the ride's definition has no paint slots, or when a
## slot past the ones it names is not -1.
static func ride_paint(ride_id: int, paint: Array) -> Dictionary:
	return {"type": "ride_paint", "ride": ride_id, "paint": paint}


## Picks the cars of a coaster (FEATURES F21): look is one of the ids in the
## "train_styles" list of its definition (train_styles()). Free, any state,
## undoable, looks only. Refused with "not_style" when its list does not hold
## the id (or has none), "bad_value" when it is not a string.
static func ride_train_look(ride_id: int, look: String) -> Dictionary:
	return {"type": "ride_train_look", "ride": ride_id, "look": look}


## The train looks a definition lists for its cars (RideDef.train_styles, the
## first being the usual look). Empty when the type keeps its own cars.
static func train_styles(def: RideDef) -> PackedStringArray:
	return def.train_styles if def != null else PackedStringArray()


## The train look to keep for a ride of def: look when the list holds it,
## else "". The usual look (the first) is kept as "".
static func clean_train_look(def: RideDef, look: Variant) -> String:
	var styles: PackedStringArray = train_styles(def)
	if not (look is String) or styles.size() < 2 or not styles.has(look) or look == styles[0]:
		return ""
	return look


## Paints a stall, shop or facility, as ride_paint.
static func stall_paint(stall_id: int, paint: Array) -> Dictionary:
	return {"type": "stall_paint", "stall": stall_id, "paint": paint}


## which: "entrance" or "exit". dir points away from the ride. station: a
## transport ride's station, 0 for the first (TrackRide.station_count).
static func ride_gate(ride_id: int, which: String, x: int, y: int, dir: int, station: int = 0) -> Dictionary:
	var c: Dictionary = {"type": "ride_gate", "ride": ride_id, "which": which, "x": x, "y": y, "dir": dir}
	if station != 0:
		c["station"] = station
	return c


## Takes away a placed entrance or exit with a full refund. The undo of placing one.
static func ride_gate_remove(ride_id: int, which: String, station: int = 0) -> Dictionary:
	var c: Dictionary = {"type": "ride_gate_remove", "ride": ride_id, "which": which}
	if station != 0:
		c["station"] = station
	return c


static func ride_open(ride_id: int) -> Dictionary:
	return {"type": "ride_open", "ride": ride_id}


static func ride_close(ride_id: int) -> Dictionary:
	return {"type": "ride_close", "ride": ride_id}


static func ride_test(ride_id: int, open_after: bool) -> Dictionary:
	return {"type": "ride_test", "ride": ride_id, "open_after": open_after}


## key: "price", "duration_s", "power", "laps", "min_wait_s", "max_wait_s",
## "load_rule", "inspect_days", "boats", "music".
## "power" is 1 to 5 on a Power ride and 2 to 4 on a Timed ride: the program
## Mild 2, Normal 3, Wild 4 (FEATURES F2). "music" is -1 for none or a tune
## 0 to RideStore.MUSIC_TUNES - 1, on any ride (FEATURES F3).
static func ride_set(ride_id: int, key: String, value: int) -> Dictionary:
	return {"type": "ride_set", "ride": ride_id, "key": key, "value": value}


static func ride_rename(ride_id: int, new_name: String) -> Dictionary:
	return {"type": "ride_rename", "ride": ride_id, "name": new_name}


## undo true is the inverse of placing: a 100% refund in the original ledger
## category, allowed only while the ride has taken no money (DESIGN 21.2).
## An open or busy ride closes and goes by itself once it is empty (DESIGN
## 9.13); the result's data then has "waits": true.
static func ride_demolish(ride_id: int, undo: bool = false) -> Dictionary:
	return {"type": "ride_demolish", "ride": ride_id, "undo": undo}


## Clears a crashed ride (DESIGN 9.12): its destroyed trains are replaced at
## their cost (ledger: repairs) and it is Closed, needing a new test.
static func ride_clear(ride_id: int) -> Dictionary:
	return {"type": "ride_clear", "ride": ride_id}


## Keeps a ride that is waiting to be demolished. It stays closed.
## The undo of a demolish (DESIGN 21.2): puts the ride back as it was and
## charges back the refund, or keeps a ride still waiting to go.
static func ride_undemolish(ride_id: int) -> Dictionary:
	return {"type": "ride_undemolish", "ride": ride_id, "undo": true}


static func stall_undemolish(stall_id: int) -> Dictionary:
	return {"type": "stall_undemolish", "stall": stall_id, "undo": true}


static func ride_demolish_cancel(ride_id: int) -> Dictionary:
	return {"type": "ride_demolish_cancel", "ride": ride_id}


## rot is the side the counter faces. z, when given, is the floor height: a
## stall or facility below the ground of its tile is dug in there (DESIGN
## 5.9) where the scenario allows underground building. Without z it stands
## on the ground, as before.
static func stall_place(def_id: String, x: int, y: int, rot: int, z: int = -1, paint: Array = []) -> Dictionary:
	var out: Dictionary = {"type": "stall_place", "def": def_id, "x": x, "y": y, "rot": rot}
	if z >= 0:
		out["z"] = z
	if not paint.is_empty():
		out["paint"] = paint
	return out


static func stall_price(stall_id: int, cents: int) -> Dictionary:
	return {"type": "stall_price", "stall": stall_id, "price": cents}


## A stall's tune (FEATURES F3): -1 for none, else 0 to
## RideStore.MUSIC_TUNES - 1. Looks and sound only: free, no effect on guests.
static func stall_music(stall_id: int, music: int) -> Dictionary:
	return {"type": "stall_music", "stall": stall_id, "music": music}


## Opens a second counter (FEATURES F8) on a food or drink stall or a shop:
## StallStore.counter_price(), ledger L21, counted in what demolishing pays
## back. Refused with "has_counter" when it has two, "not_counter" for a
## stall that can not take one. No undo in wave 1.
static func stall_counter(stall_id: int) -> Dictionary:
	return {"type": "stall_counter", "stall": stall_id}


## A food or drink stall's recipe (FEATURES F9): one of StallRecipes.IDS
## that its definition offers, "standard" always. Free, undoable. Refused with
## "bad_value" for a recipe it does not offer.
static func stall_recipe(stall_id: int, recipe: String) -> Dictionary:
	return {"type": "stall_recipe", "stall": stall_id, "recipe": recipe}


static func stall_open(stall_id: int, open: bool) -> Dictionary:
	return {"type": "stall_open", "stall": stall_id, "open": open}


static func stall_demolish(stall_id: int, undo: bool = false) -> Dictionary:
	return {"type": "stall_demolish", "stall": stall_id, "undo": undo}


func types() -> PackedStringArray:
	return PackedStringArray(["ride_place", "ride_gate", "ride_gate_remove", "ride_open", "ride_close", "ride_test",
		"ride_set", "ride_rename", "ride_demolish", "ride_demolish_cancel", "ride_clear", "stall_place", "stall_price", "stall_open", "stall_demolish",
		"ride_undemolish", "stall_undemolish", "ride_paint", "stall_paint", "stall_music", "stall_counter", "stall_recipe", "ride_extra", "ride_overhaul", "ride_train_look"])


func check(park: Park, command: Dictionary) -> CommandResult:
	match str(command.get("type", "")):
		"ride_place":
			return _check_place(park, command)
		"ride_gate":
			return _check_gate(park, command)
		"ride_gate_remove":
			return _check_gate_remove(park, command)
		"ride_open":
			var r: Ride = _ride(park, command)
			if r == null:
				return CommandResult.failure("unknown_id")
			# Built track on both sides of an opening (TrackRide.has_gap).
			if r.track != null and r.track.has_gap():
				return CommandResult.failure("track_gap", {"ride": r.id})
			var problem: String = park.rides.open_problem(park, r)
			if problem == "exit_cut_off":
				# Which station's exit leads nowhere, for the words.
				return CommandResult.failure(problem, {"ride": r.id, "station": int(park.rides.exit_problem(park, r).get("station", 0))})
			return CommandResult.success() if problem == "" else CommandResult.failure(problem, {"ride": r.id})
		"ride_close":
			var r: Ride = _ride(park, command)
			if r == null:
				return CommandResult.failure("unknown_id")
			if r.state == Ride.State.OPEN or r.state == Ride.State.TESTING or (r.state == Ride.State.BROKEN and not r.close_after_repair):
				return CommandResult.success()
			return CommandResult.failure("not_open")
		"ride_test":
			return _check_test(park, command)
		"ride_set":
			return _check_set(park, command)
		"ride_rename":
			if _ride(park, command) == null:
				return CommandResult.failure("unknown_id")
			return CommandResult.success() if _clean_name(command) != "" else CommandResult.failure("bad_name")
		"ride_demolish":
			return _check_demolish(park, command)
		"ride_demolish_cancel":
			var r: Ride = _ride(park, command)
			if r == null:
				return CommandResult.failure("unknown_id")
			return CommandResult.success() if r.demolish_pending else CommandResult.failure("not_demolishing", {"ride": r.id})
		"ride_clear":
			var r: Ride = _ride(park, command)
			if r == null:
				return CommandResult.failure("unknown_id")
			if r.state != Ride.State.CRASHED:
				return CommandResult.failure("not_crashed", {"ride": r.id})
			var cost: int = park.rides.clear_cost(r)
			if not park.finance.can_pay(cost):
				return CommandResult.failure("no_cash", {"cost": cost}, cost)
			return CommandResult.success(cost, 0, {"ride": r.id})
		"stall_place":
			return _check_stall_place(park, command)
		"stall_price":
			var s: Stall = _stall(park, command)
			if s == null:
				return CommandResult.failure("unknown_id")
			var top: int = RESTROOM_FEE_MAX if s.def.kind == "restroom" else RIDE_PRICE_MAX
			var cents: int = _int(command, "price", 0, top)
			if cents == BAD or cents % 10 != 0:
				return CommandResult.failure("bad_value")
			return CommandResult.success()
		"stall_open":
			if _stall(park, command) == null:
				return CommandResult.failure("unknown_id")
			return CommandResult.success() if command.get("open") is bool else CommandResult.failure("bad_value")
		"stall_demolish":
			return _check_stall_demolish(park, command)
		"ride_undemolish":
			return _check_undemolish(park, command)
		"stall_undemolish":
			return _check_stall_undemolish(park, command)
		"stall_counter":
			var s: Stall = _stall(park, command)
			if s == null:
				return CommandResult.failure("unknown_id")
			if not StallStore.takes_second_counter(s.def):
				return CommandResult.failure("not_counter", {"stall": s.id})
			if s.counters >= 2:
				return CommandResult.failure("has_counter", {"stall": s.id})
			var cost: int = StallStore.counter_price(s.def)
			if not park.finance.can_pay(cost):
				return CommandResult.failure("no_cash", {"cost": cost}, cost)
			return CommandResult.success(cost, 0, {"stall": s.id})
		"stall_recipe":
			var s: Stall = _stall(park, command)
			if s == null:
				return CommandResult.failure("unknown_id")
			var recipe: Variant = command.get("recipe")
			if not recipe is String or not StallRecipes.offers(s.def, recipe):
				return CommandResult.failure("bad_value", {"stall": s.id})
			return CommandResult.success(0, 0, {"stall": s.id})
		"stall_music":
			if _stall(park, command) == null:
				return CommandResult.failure("unknown_id")
			return CommandResult.success() if _int(command, "music", -1, RideStore.MUSIC_TUNES - 1) != BAD else CommandResult.failure("bad_value")
		"ride_overhaul":
			var r: Ride = _ride(park, command)
			if r == null:
				return CommandResult.failure("unknown_id")
			if r.overhaul_until > 0:
				return CommandResult.failure("overhaul", {"ride": r.id})
			if r.demolish_pending:
				return CommandResult.failure("demolishing", {"ride": r.id})
			match r.state:
				Ride.State.BROKEN:
					return CommandResult.failure("broken", {"ride": r.id})
				Ride.State.TESTING:
					return CommandResult.failure("testing", {"ride": r.id})
				Ride.State.CRASHED:
					return CommandResult.failure("crashed", {"ride": r.id})
				Ride.State.BUILDING:
					return CommandResult.failure("not_complete", {"ride": r.id})
			var age: int = r.age_months(park.clock.tick)
			if age < RideStore.OVERHAUL_AGE:
				return CommandResult.failure("too_young", {"ride": r.id, "age": age, "need": RideStore.OVERHAUL_AGE})
			var price: int = RideStore.overhaul_price(r)
			if not park.finance.can_pay(price):
				return CommandResult.failure("no_cash", {"cost": price}, price)
			return CommandResult.success(price, 0, {"ride": r.id})
		"ride_extra":
			var r: Ride = _ride(park, command)
			if r == null:
				return CommandResult.failure("unknown_id")
			var extra: Variant = command.get("extra")
			if not extra is String or RideStore.extra_bit(extra) == 0:
				return CommandResult.failure("bad_value", {"ride": r.id})
			if RideStore.extras_for(r) & RideStore.extra_bit(extra) == 0:
				return CommandResult.failure("not_extra", {"ride": r.id})
			if extra == "photo_plus" and not RideStore.has_photo_piece(r):
				return CommandResult.failure("no_photo", {"ride": r.id})
			if RideStore.has_extra(r, extra):
				return CommandResult.failure("has_extra", {"ride": r.id})
			if RideStore.extra_count(r) >= RideStore.EXTRAS_MAX:
				return CommandResult.failure("extras_full", {"ride": r.id})
			var price: int = RideStore.extra_price_for(r, extra)
			if not park.finance.can_pay(price):
				return CommandResult.failure("no_cash", {"cost": price}, price)
			return CommandResult.success(price, 0, {"ride": r.id})
		"ride_paint":
			var r: Ride = _ride(park, command)
			if r == null:
				return CommandResult.failure("unknown_id")
			return _check_paint(r.def.paint_slots, command, {"ride": r.id})
		"ride_train_look":
			var r: Ride = _ride(park, command)
			if r == null:
				return CommandResult.failure("unknown_id")
			if not (command.get("look") is String):
				return CommandResult.failure("bad_value", {"ride": r.id})
			if r.track == null or not train_styles(r.def).has(command["look"]):
				return CommandResult.failure("not_style", {"ride": r.id})
			return CommandResult.success(0, 0, {"ride": r.id})
		"stall_paint":
			var s: Stall = _stall(park, command)
			if s == null:
				return CommandResult.failure("unknown_id")
			return _check_paint(s.def.paint_slots, command, {"stall": s.id})
	return CommandResult.failure("unknown_command")


func apply(park: Park, command: Dictionary) -> CommandResult:
	var result: CommandResult = check(park, command)
	if not result.ok:
		return result
	match str(command.get("type", "")):
		"ride_place":
			return _apply_place(park, command, result)
		"ride_gate":
			return _apply_gate(park, command, result)
		"ride_gate_remove":
			var r: Ride = _ride(park, command)
			var which: String = str(command["which"])
			var station: int = _gate_station(command)
			var old_tile: Vector2i = _gate(r, which, station)
			var old_dir: int = _gate_dir(r, which, station)
			park.finance.add(park, "L20", result.refund, r.id)
			r.paid = maxi(0, r.paid - result.refund)
			_set_gate(r, which, station, Vector2i(-1, -1), 0)
			var back: Dictionary = ride_gate(r.id, which, old_tile.x, old_tile.y, old_dir, station)
			back["undo"] = true
			result.inverse = [back]
			park.rides.set_elements(park, r)
			park.rides.refresh_links(park, r)
		"ride_open":
			park.rides.open_ride(park, _ride(park, command))
		"ride_close":
			park.rides.close_ride(park, _ride(park, command))
		"ride_test":
			park.rides.start_test(park, _ride(park, command), bool(command.get("open_after", false)))
		"ride_set":
			_apply_set(park, command)
		"ride_rename":
			_ride(park, command).name = _clean_name(command)
		"ride_demolish":
			var r: Ride = _ride(park, command)
			var undo: bool = bool(command.get("undo", false))
			# The undo of placing has an inverse too, for the roll back of an
			# undo refused part way.
			result.inverse = [ride_undemolish(r.id)]
			if bool(result.data.get("waits", false)):
				var open: bool = r.state == Ride.State.OPEN
				park.rides.demolish_when_empty(park, r)
				if open:
					park.rides.note_was_open(r)
				if park.rides.is_empty(r):
					park.rides.demolish(park, r, ride_refund(r, false), false)
			else:
				park.rides.demolish(park, r, result.refund, undo)
		"ride_undemolish":
			var id: int = int(command["ride"])
			var waiting: Ride = park.rides.ride(id)
			if waiting != null:
				var reopen: bool = park.rides.was_open(id)
				park.rides.cancel_demolish(park, waiting)
				if reopen and waiting.state == Ride.State.CLOSED and not waiting.needs_test and waiting.entrance.x >= 0 and waiting.exit.x >= 0:
					park.rides.open_ride(park, waiting)
			else:
				var rec: Dictionary = park.rides.gone_record(id)
				var refund: int = int(rec["refund"])
				var was_undo: bool = bool(rec.get("undo", false))
				if refund > 0:
					var gone_ride: Ride = rec["ride"]
					park.finance.add(park, "L20" if was_undo and not gone_ride.scenario_placed else "L16", -refund, id)
				var back: Ride = park.rides.restore(park, id)
				if was_undo:
					result.inverse = [ride_demolish(id, true)]
					return result
				# It was open when the player asked for it to go: open again.
				if bool(rec["was_open"]) and back.state == Ride.State.CLOSED and not back.needs_test and back.entrance.x >= 0 and back.exit.x >= 0:
					park.rides.open_ride(park, back)
			result.inverse = [ride_demolish(id)]
		"stall_undemolish":
			var id: int = int(command["stall"])
			var rec: Dictionary = park.stalls.gone_record(id)
			var refund: int = int(rec["refund"])
			var was_undo: bool = bool(rec.get("undo", false))
			if refund > 0:
				var gone_stall: Stall = rec["stall"]
				park.finance.add(park, "L21" if was_undo and not gone_stall.scenario_placed else "L16", -refund, id)
			park.stalls.restore(park, id)
			result.inverse = [stall_demolish(id, was_undo)]
		"ride_demolish_cancel":
			park.rides.cancel_demolish(park, _ride(park, command))
		"ride_clear":
			park.rides.clear_crash(park, _ride(park, command))
		"stall_place":
			return _apply_stall_place(park, command, result)
		"stall_price":
			# On today's special the price waits for the special to end (F22).
			park.stalls.set_price(_stall(park, command), _int(command, "price", 0, RIDE_PRICE_MAX))
		"stall_open":
			park.stalls.set_open(park, _stall(park, command), bool(command["open"]))
		"stall_demolish":
			var s: Stall = _stall(park, command)
			var pos: Vector3 = StallStore.position_of(s)
			park.stalls.remember(park, s, result.refund, bool(command.get("undo", false)))
			result.inverse = [stall_undemolish(s.id)]
			_book_refund(park, s.id, result.refund, bool(command.get("undo", false)) and not s.scenario_placed, "L21")
			park.stalls.remove(park, s.id)
			park.events.push("stall.demolished", {"stall": s.id, "pos": pos})
		"ride_paint":
			var r: Ride = _ride(park, command)
			var back: Dictionary = ride_paint(r.id, PaintPalette.to_save(r.paint))
			back["undo"] = true
			result.inverse = [back]
			set_ride_paint(park, r, PaintPalette.from_command(command["paint"]))
		"ride_train_look":
			var r: Ride = _ride(park, command)
			var styles: PackedStringArray = train_styles(r.def)
			var back: Dictionary = ride_train_look(r.id, r.train_look if r.train_look != "" else styles[0])
			back["undo"] = true
			result.inverse = [back]
			set_ride_train_look(park, r, clean_train_look(r.def, command["look"]))
		"ride_overhaul":
			var r: Ride = _ride(park, command)
			if r.state == Ride.State.OPEN:
				park.rides.close_ride(park, r)
			r.overhaul_until = park.clock.tick + RideStore.OVERHAUL_TICKS
			park.finance.add(park, "L20", -result.cost, r.id)
			var pos: Vector3 = park.rides.position_of(park, r)
			park.events.push("money.spent", {"amount": result.cost, "pos": pos})
			park.events.push("ride.overhaul", {"ride": r.id, "until": r.overhaul_until})
		"ride_extra":
			var r: Ride = _ride(park, command)
			r.extras |= RideStore.extra_bit(str(command["extra"]))
			r.paid += result.cost
			park.finance.add(park, "L20", -result.cost, r.id)
			r.bonus_dirty = true
			# Padded seats change the ratings at once; the bonus follows when
			# RideBonus works it out again.
			if r.track == null:
				park.rides.update_flat_ratings(r)
			else:
				_coaster_extra_fitted(park, r, str(command["extra"]))
			var pos: Vector3 = park.rides.position_of(park, r)
			park.events.push("money.spent", {"amount": result.cost, "pos": pos})
			park.events.push("ride.extra", {"ride": r.id, "extra": str(command["extra"])})
		"stall_counter":
			var s: Stall = _stall(park, command)
			s.counters = 2
			s.paid += result.cost
			park.finance.add(park, "L21", -result.cost, s.id)
			park.events.push("money.spent", {"amount": result.cost, "pos": StallStore.position_of(s)})
			park.events.push("stall.counter", {"stall": s.id, "pos": StallStore.position_of(s)})
		"stall_recipe":
			var s: Stall = _stall(park, command)
			var back: Dictionary = stall_recipe(s.id, s.recipe)
			back["undo"] = true
			result.inverse = [back]
			s.recipe = str(command["recipe"])
			park.events.push("stall.recipe", {"stall": s.id})
		"stall_music":
			var s: Stall = _stall(park, command)
			var back: Dictionary = stall_music(s.id, s.music)
			back["undo"] = true
			result.inverse = [back]
			s.music = _int(command, "music", -1, RideStore.MUSIC_TUNES - 1)
		"stall_paint":
			var s: Stall = _stall(park, command)
			var back: Dictionary = stall_paint(s.id, PaintPalette.to_save(s.paint))
			back["undo"] = true
			result.inverse = [back]
			set_stall_paint(park, s, PaintPalette.from_command(command["paint"]))
	return result


# Rides ---------------------------------------------------------------------------

func _check_place(park: Park, command: Dictionary) -> CommandResult:
	var def: RideDef = park.defs.ride(str(command.get("def", "")))
	if def == null or def.kind != "flat":
		return CommandResult.failure("unknown_id")
	if park.research.is_locked(park, def.id):
		return CommandResult.failure("research", {"name": def.name})
	if not is_available(park, def.id):
		return CommandResult.failure("not_available")
	var x: int = _int(command, "x", -4096, 4096)
	var y: int = _int(command, "y", -4096, 4096)
	var rot: int = _int(command, "rot", 0, 3)
	if x == BAD or y == BAD or rot == BAD:
		return CommandResult.failure("bad_value")
	var paint_problem: String = place_paint_problem(def.paint_slots, command)
	if paint_problem != "":
		return CommandResult.failure(paint_problem, {"field": "paint"})
	var tiles: Array[Vector2i] = RideStore.footprint(def, Vector2i(x, y), rot)
	var site: Dictionary = check_site(park, tiles, def.clearance)
	if site.has("error"):
		return CommandResult.failure(str(site["error"]), site)
	# Never across a wall (DESIGN 18.1a): the question the undo of a demolish
	# asks too (RideStore._wall_problem).
	var wall: int = WorldArea.wall_inside(park, tiles, int(site["z"]), int(site["z"]) + def.clearance)
	if wall != 0:
		return CommandResult.failure("wall", {"tile": SimRead.tile_to(tiles[0]), "blocker": WorldArea._named(park, {"kind": World.EL_SCENERY, "id": wall})})
	var cost: int = def.build_cost
	if def.is_boat_hire():
		var dock: Dictionary = BoatHire.dock_problem(park, tiles, rot, int(site["z"]))
		if dock.has("error"):
			return CommandResult.failure(str(dock["error"]), dock)
		cost = BoatHire.list_cost(def, BoatHire.default_count(def))
	if not park.finance.can_pay(cost):
		return CommandResult.failure("no_cash", {"cost": cost}, cost)
	return CommandResult.success(cost, 0, {"tiles": tiles, "z": site["z"]})


func _apply_place(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var def: RideDef = park.defs.ride(str(command["def"]))
	var tile: Vector2i = Vector2i(_int(command, "x", -4096, 4096), _int(command, "y", -4096, 4096))
	var r: Ride = park.rides.add_flat(park, def, tile, _int(command, "rot", 0, 3), int(result.data["z"]))
	if command.has("paint"):
		r.paint = PaintPalette.from_command(command["paint"])
	r.paid = result.cost
	park.finance.add(park, "L20", -result.cost, r.id)
	var pos: Vector3 = park.rides.position_of(park, r)
	park.events.push("money.spent", {"amount": result.cost, "pos": pos})
	park.events.push("ride.placed", {"ride": r.id, "pos": pos})
	result.data["id"] = r.id
	result.inverse = [ride_demolish(r.id, true)]
	return result


func _check_gate(park: Park, command: Dictionary) -> CommandResult:
	var r: Ride = _ride(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var which: String = str(command.get("which", ""))
	var x: int = _int(command, "x", -4096, 4096)
	var y: int = _int(command, "y", -4096, 4096)
	var dir: int = _int(command, "dir", 0, 3)
	if (which != "entrance" and which != "exit") or x == BAD or y == BAD or dir == BAD:
		return CommandResult.failure("bad_value")
	var station: int = _gate_station(command)
	if station < 0 or (station > 0 and (not r.is_tracked() or station >= r.track.station_count())):
		return CommandResult.failure("bad_value")
	if r.state == Ride.State.OPEN or r.state == Ride.State.BROKEN or r.state == Ride.State.TESTING:
		return CommandResult.failure("not_closed")
	var tile: Vector2i = Vector2i(x, y)
	var body: Array[Vector2i] = r.body_tiles() if station == 0 else r.track.station_tiles(station)
	# Not on a gate of this ride, other than the one being moved.
	var taken: bool = false
	for s: int in park.rides.station_count(r):
		for gate: String in ["entrance", "exit"]:
			if (s != station or gate != which) and _gate(r, gate, s) == tile:
				taken = true
	if body.has(tile) or taken:
		return CommandResult.failure("blocked", {"tile": SimRead.tile_to(tile)})
	if not body.has(tile - World.DIRS[dir]):
		return CommandResult.failure("not_beside", {"tile": SimRead.tile_to(tile)})
	var level: int = r.base_z if station == 0 else r.track.station_ground(station)
	var dug: bool = gate_dug(park, tile, level)
	var site: Dictionary = gate_site(park, tile, level, r.id, dug)
	if site.has("error"):
		return CommandResult.failure(str(site["error"]), site)
	if int(site["z"]) != level:
		return CommandResult.failure("not_level", {"tile": SimRead.tile_to(tile), "ground": site["z"], "needed": level})
	var front: Dictionary = gate_front_problem(park, tile, dir, level, which, r.id)
	if not front.is_empty():
		return CommandResult.failure(str(front["error"]), front["data"])
	var placed: bool = _gate(r, which, station).x >= 0
	var cost: int = 0
	if not placed:
		cost = gate_price(park, which, dug)
	# Putting a gate back in the roll back of an undo is not a purchase.
	var rolled_back: bool = CommandInput.get_bool(command, "undo") and WorldArea.sum_checked(command)
	if not rolled_back and not park.finance.can_pay(cost):
		return CommandResult.failure("no_cash", {"cost": cost}, cost)
	return CommandResult.success(cost)


## Underground building (DESIGN 5.9): true when a gate at this level on
## tile is below the ground there, so it is dug out instead of standing on
## the ground. Pure.
static func gate_dug(park: Park, tile: Vector2i, level: int) -> bool:
	return park.world.underground and park.world.in_map(tile) and level >= 0 and level < park.world.tile_top(tile)


## The site check of a gate on tile at this level: on the ground or on a
## plinth (plinth_site), or dug out when dug (gate_dug). {"z", "from"} or
## {"error", ...}, "from" being where its box starts. Pure.
static func gate_site(park: Park, tile: Vector2i, level: int, ride_id: int, dug: bool) -> Dictionary:
	if dug:
		var site: Dictionary = dug_site(park, tile, level, 4, World.EL_RIDE, ride_id)
		if not site.has("error"):
			site["from"] = level
		return site
	return plinth_site(park, tile, level, 4, World.EL_RIDE, ride_id)


## A gate at level on tile, over ground that is no higher than level and at
## most PLINTH_MAX lower at any corner, flat or sloped (DESIGN 9.1). Its box
## runs from the ground's lowest corner up, so nothing is built or dug in the
## space under it later: a path, another ride, a tunnel or trench that ends
## above that corner, or a change of the ground (LandArea refuses one under
## a box that starts at the ground). Pure.
## {"z": level, "from": int} or {"error", "tile", ...}.
static func plinth_site(park: Park, tile: Vector2i, level: int, clearance: int, ignore_kind: int = -1, ignore_id: int = 0) -> Dictionary:
	var w: World = park.world
	if not w.in_map(tile):
		return {"error": "off_map", "tile": SimRead.tile_to(tile)}
	if not w.is_owned(tile):
		return {"error": "not_owned", "tile": SimRead.tile_to(tile)}
	var low: int = w.tile_low(tile)
	var top: int = w.tile_top(tile)
	if top > level or level - low > PLINTH_MAX:
		return {"error": "not_level", "tile": SimRead.tile_to(tile), "ground": top if top > level else low, "needed": level, "low": low, "top": top, "most": PLINTH_MAX}
	if w.water.size() == w.width * w.height and w.water[tile.y * w.width + tile.x] > low:
		return {"error": "water", "tile": SimRead.tile_to(tile)}
	# The ground was tested above; only what is built may block the box.
	var blocker: Dictionary = w.element_blocker(tile, low, level + clearance, ignore_kind, ignore_id)
	if not blocker.is_empty():
		return {"error": "blocked", "tile": SimRead.tile_to(tile), "blocker": blocker}
	return {"z": level, "from": low}


## Where a placed gate's box starts: the ground's lowest corner under a
## plinth, else its level (on the ground, or dug out below it). Pure.
static func gate_from(park: Park, tile: Vector2i, level: int) -> int:
	if not park.world.in_map(tile) or gate_dug(park, tile, level):
		return level
	return mini(level, park.world.tile_low(tile))


## What a new gate costs: its own price, plus the dig when dug. A plinth
## costs nothing more (DESIGN 9.1). Pure.
static func gate_price(park: Park, which: String, dug: bool) -> int:
	var cost: int = RideStore.ENTRANCE_COST if which == "entrance" else RideStore.EXIT_COST
	if dug:
		cost += Underground.balance(park, "underground_entrance_extra", Underground.GATE_EXTRA)
	return cost


## What a gate on tile, facing dir, at this level, would open onto that it
## must not: {} when nothing, else {"error", "data"}. A wall on its front
## edge (DESIGN 18.1a), or for an entrance a piece of another ride's line
## (review 2026-12-23 second, L1). ride_id is the gate's own ride, 0 for one
## not built yet (DesignArea's check of a ready made coaster). Pure.
static func gate_front_problem(park: Park, tile: Vector2i, dir: int, level: int, which: String, ride_id: int) -> Dictionary:
	var wall: int = WorldArea.wall_between(park, tile, dir, level, level + PathNode.CLEARANCE)
	if wall != 0:
		return {"error": "wall", "data": {"why": "gate", "tile": SimRead.tile_to(tile), "blocker": WorldArea._named(park, {"kind": World.EL_SCENERY, "id": wall})}}
	if which == "entrance":
		var theirs: Ride = WorldArea.line_in_front(park, tile, dir, level, ride_id)
		if theirs != null:
			return {"error": "other_queue", "data": {"tile": SimRead.tile_to(tile + World.DIRS[dir]), "name": theirs.name}}
	return {}


func _apply_gate(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var r: Ride = _ride(park, command)
	var which: String = str(command["which"])
	var tile: Vector2i = Vector2i(_int(command, "x", -4096, 4096), _int(command, "y", -4096, 4096))
	var dir: int = _int(command, "dir", 0, 3)
	var station: int = _gate_station(command)
	park.rides.sync_platforms(park, r)
	var old_tile: Vector2i = _gate(r, which, station)
	var old_dir: int = _gate_dir(r, which, station)
	_set_gate(r, which, station, tile, dir)
	park.rides.set_elements(park, r)
	park.rides.refresh_links(park, r)
	if result.cost > 0:
		r.paid += result.cost
		park.finance.add(park, "L20", -result.cost, r.id)
		park.events.push("money.spent", {"amount": result.cost, "pos": RideStore.gate_center(tile, r.base_z)})
	if old_tile.x >= 0:
		var back: Dictionary = ride_gate(r.id, which, old_tile.x, old_tile.y, old_dir, station)
		back["undo"] = true
		result.inverse = [back]
	else:
		var remove: Dictionary = ride_gate_remove(r.id, which, station)
		remove["refund"] = result.cost
		# Riders so far: guests who rode before the gate went in don't keep it.
		remove["riders"] = r.riders_total
		result.inverse = [remove]
	return result


## The station a gate command names: 0 when it names none, -1 when it is bad.
static func _gate_station(command: Dictionary) -> int:
	if not command.has("station"):
		return 0
	return CommandInput.get_int(command, "station", 1, 3, -1)


## A gate of station s: the ride's own for 0, else its platform's. (-1, -1)
## while not placed or when the ride has no such station yet.
static func _gate(r: Ride, which: String, s: int) -> Vector2i:
	if s > 0:
		if s > r.platforms.size():
			return Vector2i(-1, -1)
		return r.platforms[s - 1].entrance if which == "entrance" else r.platforms[s - 1].exit
	return r.entrance if which == "entrance" else r.exit


static func _gate_dir(r: Ride, which: String, s: int) -> int:
	if s > 0:
		if s > r.platforms.size():
			return 0
		return r.platforms[s - 1].entrance_dir if which == "entrance" else r.platforms[s - 1].exit_dir
	return r.entrance_dir if which == "entrance" else r.exit_dir


static func _set_gate(r: Ride, which: String, s: int, tile: Vector2i, dir: int) -> void:
	if s > 0:
		if s > r.platforms.size():
			return
		var st: TrackStation = r.platforms[s - 1]
		if which == "entrance":
			st.entrance = tile
			st.entrance_dir = dir
		else:
			st.exit = tile
			st.exit_dir = dir
		return
	if which == "entrance":
		r.entrance = tile
		r.entrance_dir = dir
	else:
		r.exit = tile
		r.exit_dir = dir


func _check_gate_remove(park: Park, command: Dictionary) -> CommandResult:
	var r: Ride = _ride(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var which: String = str(command.get("which", ""))
	if which != "entrance" and which != "exit":
		return CommandResult.failure("bad_value")
	var station: int = _gate_station(command)
	if station < 0:
		return CommandResult.failure("bad_value")
	if _gate(r, which, station).x < 0:
		return CommandResult.failure("unknown_id")
	if r.state == Ride.State.OPEN or r.state == Ride.State.BROKEN or r.state == Ride.State.TESTING:
		return CommandResult.failure("not_closed")
	if command.has("riders") and not CommandInput.has_int(command, "riders", 0, r.riders_total):
		return CommandResult.failure("bad_value", {"field": "riders"})
	if r.riders_total > TrackArea.riders_at(command):
		return CommandResult.failure("undo_blocked")
	var refund: int = RideStore.ENTRANCE_COST if which == "entrance" else RideStore.EXIT_COST
	# The undo of placing a gate pays back what it cost, an underground one's
	# extra included, never more.
	if command.has("refund"):
		if not CommandInput.has_int(command, "refund", 0, 1000000000):
			return CommandResult.failure("bad_value", {"field": "refund"})
		var tile: Vector2i = _gate(r, which, station)
		var level: int = r.base_z if station == 0 else r.track.station_ground(station)
		if gate_dug(park, tile, level):
			refund += Underground.balance(park, "underground_entrance_extra", Underground.GATE_EXTRA)
		refund = mini(refund, int(command["refund"]))
	return CommandResult.success(0, refund)


func _check_test(park: Park, command: Dictionary) -> CommandResult:
	var r: Ride = _ride(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	if not r.is_tracked():
		return CommandResult.failure("not_tracked")
	if not (command.get("open_after", false) is bool):
		return CommandResult.failure("bad_value")
	# Built track on both sides of an opening (TrackRide.has_gap).
	if r.track.has_gap():
		return CommandResult.failure("track_gap")
	if r.state == Ride.State.BUILDING or not r.track.is_circuit_complete():
		return CommandResult.failure("not_complete")
	if r.state != Ride.State.CLOSED:
		return CommandResult.failure("not_closed")
	if r.overhaul_until > 0:
		return CommandResult.failure("overhaul")
	if r.rider_count() > 0:
		return CommandResult.failure("not_empty")
	return CommandResult.success()


func _check_set(park: Park, command: Dictionary) -> CommandResult:
	var r: Ride = _ride(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var key: String = str(command.get("key", ""))
	if not SET_KEYS.has(key):
		return CommandResult.failure("bad_key")
	var value: int = _int(command, "value", -1, 100000)
	if value == BAD:
		return CommandResult.failure("bad_value")
	var ok: bool = false
	match key:
		"price":
			if park.finance.admission == "entrance":
				return CommandResult.failure("price_fixed")
			ok = value >= 0 and value <= RIDE_PRICE_MAX and value % 10 == 0
		"duration_s":
			if r.is_tracked() or (r.def.mode != "timed" and r.def.mode != "power" and r.def.mode != "boat_hire"):
				return CommandResult.failure("bad_key")
			ok = value >= r.def.duration_min and value <= r.def.duration_max
		"boats":
			return _check_boats(park, r, value)
		"power":
			if not RideStore.has_programs(r):
				return CommandResult.failure("bad_key")
			ok = (value >= 1 and value <= 5) if r.def.mode == "power" else (value >= 2 and value <= 4)
		"music":
			ok = value >= -1 and value < RideStore.MUSIC_TUNES
		"laps":
			if not r.is_tracked():
				return CommandResult.failure("bad_key")
			if r.state != Ride.State.CLOSED and r.state != Ride.State.BUILDING:
				return CommandResult.failure("not_closed")
			# A tracked ride's duration range counts laps: 1 to 3 for coasters,
			# up to 8 for karts. The save holds at most 8, so a range in seconds
			# falls back to 1 to 3.
			var laps_ok: bool = r.def.duration_max <= 8
			ok = value >= (maxi(1, r.def.duration_min) if laps_ok else 1) and value <= (r.def.duration_max if laps_ok else 3)
		"min_wait_s":
			ok = value >= 0 and value <= 60 and value % 5 == 0
		"max_wait_s":
			ok = value == 0 or (value >= 10 and value <= 120 and value % 10 == 0)
		"load_rule":
			ok = value >= 0 and value <= 4
		"inspect_days":
			ok = RideStore.INSPECT_CHOICES.has(value)
	return CommandResult.success() if ok else CommandResult.failure("bad_value")


func _apply_set(park: Park, command: Dictionary) -> void:
	var r: Ride = _ride(park, command)
	var value: int = _int(command, "value", -1, 100000)
	match str(command["key"]):
		"price":
			r.price = value
			r.price_set_by_player = true
		"duration_s":
			r.duration_s = value
			update_after_setting(park, r)
		"power":
			r.power = value
			update_after_setting(park, r)
		"laps":
			if r.laps != value:
				r.laps = value
				r.needs_test = true
		"min_wait_s":
			r.min_wait_s = value
		"max_wait_s":
			r.max_wait_s = value
		"load_rule":
			r.load_rule = value
		"inspect_days":
			r.inspect_days = value
		"boats":
			_apply_boats(park, r, value)
		"music":
			r.music = value


## Adding or taking away boats (ROSTER 6): only while closed with every boat
## tied up and empty. New boats are paid for (ledger L20); boats taken away
## are refunded like a demolish (ECONOMY 3): all of it if the ride never
## opened, else half, and a quarter on a scenario's own ride (ECONOMY 2.6).
func _check_boats(park: Park, r: Ride, value: int) -> CommandResult:
	if r.boats == null:
		return CommandResult.failure("bad_key")
	var allowed: Vector2i = BoatHire.count_range(r.def)
	if value < allowed.x or value > allowed.y:
		return CommandResult.failure("bad_value")
	if r.state != Ride.State.CLOSED or r.demolish_pending:
		return CommandResult.failure("not_closed", {"ride": r.id})
	if not r.boats.all_home(r):
		return CommandResult.failure("not_empty", {"ride": r.id})
	var change: int = value - r.boats.count()
	if change >= 0:
		var cost: int = change * r.def.boat_price
		if not park.finance.can_pay(cost):
			return CommandResult.failure("no_cash", {"cost": cost}, cost)
		return CommandResult.success(cost)
	var paid_back: int = -change * r.def.boat_price
	if r.scenario_placed:
		return CommandResult.success(0, paid_back / 4)
	return CommandResult.success(0, paid_back if r.opened_tick < 0 else paid_back / 2)


func _apply_boats(park: Park, r: Ride, value: int) -> void:
	var result: CommandResult = _check_boats(park, r, value)
	var change: int = value - r.boats.count()
	if result.cost > 0:
		park.finance.add(park, "L20", -result.cost, r.id)
	if result.refund > 0:
		park.finance.add(park, "L16", result.refund, r.id)
	r.paid = maxi(0, r.paid + change * r.def.boat_price)
	r.boats.set_count(value)
	r.riders = PackedInt32Array()
	r.riders.resize(r.boats.count() * maxi(0, r.def.seats))
	r.intervals = PackedInt32Array()


## Flat ride ratings follow their settings (RATINGS 12). The capacity changes
## with the duration, so the measured intervals start again.
func update_after_setting(park: Park, r: Ride) -> void:
	park.rides.update_flat_ratings(r)
	r.intervals = PackedInt32Array()


func _check_demolish(park: Park, command: Dictionary) -> CommandResult:
	var r: Ride = _ride(park, command)
	if r == null:
		return CommandResult.failure("unknown_id")
	var undo: Variant = command.get("undo", false)
	if not (undo is bool):
		return CommandResult.failure("bad_value")
	if r.demolish_pending:
		return CommandResult.failure("demolishing", {"ride": r.id})
	if undo:
		# The undo of placing: only a closed, empty ride that took no money.
		if r.state != Ride.State.CLOSED and r.state != Ride.State.BUILDING:
			return CommandResult.failure("not_closed", {"ride": r.id})
		if not park.rides.is_empty(r):
			return CommandResult.failure("not_empty", {"ride": r.id})
		if r.riders_total > 0:
			return CommandResult.failure("undo_blocked")
		return CommandResult.success(0, ride_refund(r, true), {"ride": r.id, "waits": false})
	var waits: bool = false
	match r.state:
		Ride.State.OPEN, Ride.State.TESTING:
			waits = true
		Ride.State.CLOSED, Ride.State.BUILDING:
			waits = not park.rides.is_empty(r)
	# A broken or crashed ride goes at once: staff help the riders off, so it
	# never waits for a mechanic who may not come.
	return CommandResult.success(0, ride_refund(r, false), {"ride": r.id, "waits": waits})


## The undo of a demolish: the ride must have been demolished in this
## session (or still be waiting to go), its land unchanged, its space free,
## and the cash must cover the refund it paid. Pure.
func _check_undemolish(park: Park, command: Dictionary) -> CommandResult:
	if not (command.get("undo") is bool and bool(command["undo"])) or not CommandInput.has_int(command, "ride", 1, 2147483647):
		return CommandResult.failure("bad_value")
	var id: int = int(command["ride"])
	var waiting: Ride = park.rides.ride(id)
	if waiting != null:
		return CommandResult.success() if waiting.demolish_pending else CommandResult.failure("not_demolishing", {"ride": id})
	var problem: Dictionary = park.rides.restore_problem(park, id)
	if not problem.is_empty():
		var code: String = str(problem["error"])
		problem.erase("error")
		if problem.has("blocker"):
			problem["blocker"] = WorldArea._named(park, problem["blocker"])
		return CommandResult.failure(code, problem)
	var cost: int = int(park.rides.gone_record(id)["refund"])
	if cost > 0 and not WorldArea.sum_checked(command) and not park.finance.can_pay(cost):
		return CommandResult.failure("no_cash", {"cost": cost}, cost)
	return CommandResult.success(cost, 0, {"ride": id})


func _check_stall_undemolish(park: Park, command: Dictionary) -> CommandResult:
	if not (command.get("undo") is bool and bool(command["undo"])) or not CommandInput.has_int(command, "stall", 1, 2147483647):
		return CommandResult.failure("bad_value")
	var id: int = int(command["stall"])
	var problem: Dictionary = park.stalls.restore_problem(park, id)
	if not problem.is_empty():
		var code: String = str(problem["error"])
		problem.erase("error")
		if problem.has("blocker"):
			problem["blocker"] = WorldArea._named(park, problem["blocker"])
		return CommandResult.failure(code, problem)
	var cost: int = int(park.stalls.gone_record(id)["refund"])
	if cost > 0 and not WorldArea.sum_checked(command) and not park.finance.can_pay(cost):
		return CommandResult.failure("no_cash", {"cost": cost}, cost)
	return CommandResult.success(cost, 0, {"stall": id})


## What demolishing pays back (ECONOMY 3, 2.6). The undo flag never pays
## out a scenario item in full: the player did not pay for it.
static func ride_refund(r: Ride, undo: bool) -> int:
	if r.scenario_placed:
		if r.boats != null:
			return BoatHire.list_cost(r.def, r.boats.count()) / 4
		return (r.def.build_cost if not r.is_tracked() else r.paid) / 4
	if undo or r.opened_tick < 0:
		return r.paid
	return r.paid / 2


## An undo reverses the original entry in its own category; a demolish is a
## refund (DESIGN 13.2, 21.2).
func _book_refund(park: Park, source: int, cents: int, undo: bool, build_category: String) -> void:
	if cents > 0:
		park.finance.add(park, build_category if undo else "L16", cents, source)


# Stalls --------------------------------------------------------------------------

func _check_stall_place(park: Park, command: Dictionary) -> CommandResult:
	var def: StallDef = park.defs.stall(str(command.get("def", "")))
	if def == null:
		return CommandResult.failure("unknown_id")
	if park.research.is_locked(park, def.id):
		return CommandResult.failure("research", {"name": def.name})
	if not is_available(park, def.id):
		return CommandResult.failure("not_available")
	var x: int = _int(command, "x", -4096, 4096)
	var y: int = _int(command, "y", -4096, 4096)
	var rot: int = _int(command, "rot", 0, 3)
	if x == BAD or y == BAD or rot == BAD:
		return CommandResult.failure("bad_value")
	var paint_problem: String = place_paint_problem(def.paint_slots, command)
	if paint_problem != "":
		return CommandResult.failure(paint_problem, {"field": "paint"})
	var tile: Vector2i = Vector2i(x, y)
	var z: int = -1
	if command.has("z"):
		z = _int(command, "z", 0, World.MAX_HEIGHT)
		if z == BAD:
			return CommandResult.failure("bad_value")
	# Underground (DESIGN 5.9, ECONOMY 2.4): a floor below the tile's ground,
	# dug out like a ride gate, for +$300.
	var dug: bool = z >= 0 and park.world.underground and park.world.in_map(tile) and z < park.world.tile_top(tile)
	var site: Dictionary = check_site(park, [tile], def.clearance) if not dug else dug_site(park, tile, z, def.clearance)
	if site.has("error"):
		return CommandResult.failure(str(site["error"]), site)
	if z >= 0 and int(site["z"]) != z:
		return CommandResult.failure("not_level", {"tile": SimRead.tile_to(tile), "ground": site["z"], "needed": z})
	# A stall does not serve onto a wall on its front edge (DESIGN 18.1a).
	var wall: int = WorldArea.wall_between(park, tile, rot, int(site["z"]), int(site["z"]) + PathNode.CLEARANCE)
	if wall != 0:
		return CommandResult.failure("wall", {"why": "counter", "tile": SimRead.tile_to(tile), "blocker": WorldArea._named(park, {"kind": World.EL_SCENERY, "id": wall})})
	var cost: int = def.build_cost
	if dug:
		cost += Underground.balance(park, "underground_stall_extra", Underground.STALL_EXTRA)
	if not park.finance.can_pay(cost):
		return CommandResult.failure("no_cash", {"cost": cost}, cost)
	return CommandResult.success(cost, 0, {"tiles": [tile], "z": site["z"], "underground": dug})


func _apply_stall_place(park: Park, command: Dictionary, result: CommandResult) -> CommandResult:
	var def: StallDef = park.defs.stall(str(command["def"]))
	var tile: Vector2i = Vector2i(_int(command, "x", -4096, 4096), _int(command, "y", -4096, 4096))
	var s: Stall = park.stalls.add(park, def, tile, _int(command, "rot", 0, 3), int(result.data["z"]))
	if command.has("paint"):
		s.paint = PaintPalette.from_command(command["paint"])
	s.paid = result.cost
	park.finance.add(park, "L21", -result.cost, s.id)
	park.events.push("money.spent", {"amount": result.cost, "pos": StallStore.position_of(s)})
	park.events.push("stall.placed", {"stall": s.id, "pos": StallStore.position_of(s)})
	result.data["id"] = s.id
	result.inverse = [stall_demolish(s.id, true)]
	return result


func _check_stall_demolish(park: Park, command: Dictionary) -> CommandResult:
	var s: Stall = _stall(park, command)
	if s == null:
		return CommandResult.failure("unknown_id")
	var undo: Variant = command.get("undo", false)
	if not (undo is bool):
		return CommandResult.failure("bad_value")
	if undo and s.sold_total > 0:
		return CommandResult.failure("undo_blocked")
	var refund: int = s.paid / 2
	if s.scenario_placed:
		refund = s.def.build_cost / 4
	elif undo or s.sold_total == 0:
		refund = s.paid
	return CommandResult.success(0, refund)


# Paint ---------------------------------------------------------------------------

## The check of a paint command for a thing with these slot names. Free in
## every state. Pure.
static func _check_paint(slots: PackedStringArray, command: Dictionary, data: Dictionary) -> CommandResult:
	if slots.is_empty():
		return CommandResult.failure("not_paintable", data)
	var problem: String = PaintPalette.problem(command.get("paint"), slots.size())
	if problem != "":
		return CommandResult.failure(problem, data)
	return CommandResult.success(0, 0, data)


## Why the optional "paint" of a place command is refused, or "". A thing
## with no slots may still be given all -1. Pure.
static func place_paint_problem(slots: PackedStringArray, command: Dictionary) -> String:
	if not command.has("paint"):
		return ""
	return PaintPalette.problem(command["paint"], slots.size())


## Sets a ride's colors and tells the view: Ride.paint_version goes up and a
## "ride.painted" event names the ride.
static func set_ride_paint(park: Park, r: Ride, paint: PackedInt32Array) -> void:
	r.paint = paint
	r.paint_version += 1
	park.events.push("ride.painted", {"ride": r.id})


## Sets a coaster's cars and tells the view the way set_ride_paint does:
## Ride.paint_version goes up and "ride.painted" names the ride.
static func set_ride_train_look(park: Park, r: Ride, look: String) -> void:
	r.train_look = look
	r.paint_version += 1
	park.events.push("ride.painted", {"ride": r.id})


## Sets a stall's colors and tells the view, as set_ride_paint
## ("stall.painted").
static func set_stall_paint(park: Park, s: Stall, paint: PackedInt32Array) -> void:
	s.paint = paint
	s.paint_version += 1
	park.events.push("stall.painted", {"stall": s.id})


# Shared --------------------------------------------------------------------------

## Whether the scenario lets the player build this definition now. A park
## with no scenario, or a scenario with an empty list, allows everything. An
## id the scenario lists as research is allowed once researched, and never
## before (Research.is_locked, DESIGN 15).
static func is_available(park: Park, def_id: String) -> bool:
	var scenario: ScenarioDef = park.scenario.def
	if scenario == null:
		return true
	if park.research.is_locked(park, def_id):
		return false
	if scenario.available.is_empty() or park.research.is_open(park, def_id):
		return true
	return scenario.available.has(def_id)


## Checks tiles for a ground level object: on the map, owned, flat at one
## height, dry, and clear for its clearance. Pure. Returns {"z": height} or
## {"error": code, "tile": [x, y], ...}.
static func check_site(park: Park, tiles: Array[Vector2i], clearance: int, ignore_kind: int = -1, ignore_id: int = 0) -> Dictionary:
	var w: World = park.world
	var z: int = -1
	for t: Vector2i in tiles:
		if not w.in_map(t):
			return {"error": "off_map", "tile": SimRead.tile_to(t)}
		if not w.is_owned(t):
			return {"error": "not_owned", "tile": SimRead.tile_to(t)}
		var low: int = w.tile_low(t)
		var top: int = w.tile_top(t)
		if low != top or (z >= 0 and low != z):
			return {"error": "not_level", "tile": SimRead.tile_to(t), "low": low, "top": top}
		z = low
		if w.water.size() == w.width * w.height and w.water[t.y * w.width + t.x] > low:
			return {"error": "water", "tile": SimRead.tile_to(t)}
	for t: Vector2i in tiles:
		var blocker: Dictionary = w.blocker(t, z, z + clearance, ignore_kind, ignore_id)
		if not blocker.is_empty():
			var reason: String = str(blocker.get("reason", "blocked")) if int(blocker.get("kind", 0)) < 0 else "blocked"
			return {"error": reason, "tile": SimRead.tile_to(t), "blocker": blocker}
	return {"z": z}


## check_site() for an object at height z below the ground of one tile
## (underground building, DESIGN 5.9): on the map, owned, and its box clear
## of other objects and of water above it. Pure. Returns {"z": z} or
## {"error": code, "tile": [x, y], ...}.
static func dug_site(park: Park, t: Vector2i, z: int, clearance: int, ignore_kind: int = -1, ignore_id: int = 0) -> Dictionary:
	var w: World = park.world
	if not w.in_map(t):
		return {"error": "off_map", "tile": SimRead.tile_to(t)}
	if not w.is_owned(t):
		return {"error": "not_owned", "tile": SimRead.tile_to(t)}
	var blocker: Dictionary = w.blocker(t, z, z + clearance, ignore_kind, ignore_id)
	if not blocker.is_empty():
		var reason: String = str(blocker.get("reason", "blocked")) if int(blocker.get("kind", 0)) < 0 else "blocked"
		return {"error": reason, "tile": SimRead.tile_to(t), "blocker": blocker}
	return {"z": z}


static func _int(command: Dictionary, key: String, lo: int, hi: int) -> int:
	var value: Variant = command.get(key)
	return int(value) if SimRead.is_int_in(value, lo, hi) else BAD


static func _ride(park: Park, command: Dictionary) -> Ride:
	var id: int = _int(command, "ride", 1, 2147483647)
	return park.rides.ride(id) if id != BAD else null


## A coaster extra was fitted (FEATURES F27): track lights light the paths
## near the track from now on, and the view is told what to draw.
static func _coaster_extra_fitted(park: Park, r: Ride, extra: String) -> void:
	if extra == "track_lights":
		park.day_night.mark_dirty()
	park.events.push("ride.extra", {"ride": r.id, "extra": extra})


static func _stall(park: Park, command: Dictionary) -> Stall:
	var id: int = _int(command, "stall", 1, 2147483647)
	return park.stalls.stall(id) if id != BAD else null


static func _clean_name(command: Dictionary) -> String:
	var value: Variant = command.get("name")
	if not (value is String):
		return ""
	if (value as String).strip_edges().length() > NAME_MAX:
		return ""
	# Line breaks become spaces; control, direction and invisible marks go
	# (review 2026-12-24 L8). The entrance sign shows the name (FEATURES F6).
	return CommandInput.clean_text(value, NAME_MAX)
