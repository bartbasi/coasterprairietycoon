# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Every ride definition in data/ within clear limits: prices, running costs,
## wear, reliability, research tier, extras, and a flat ride that does not
## pay for itself in a few days. The payback model is the plain one of
## ECONOMY 14: a full month of motion (480 s) at the suggested price of a new
## ride, less the running cost. Rides outside the softer limits are printed
## as a table for the designer and do not fail the test.

## Hard limits, in cents where it is money.
const BUILD_MIN: int = 100000
const BUILD_MAX: int = 10000000
const BUILD_PER_RUN_MIN: int = 50
const BUILD_PER_RUN_MAX: int = 400
const CYCLE_MIN_S: int = 30
const CYCLE_MAX_S: int = 300
const WEAR_MIN: int = 1
const WEAR_MAX: int = 5
const RELIABILITY_MIN: int = 75
const RELIABILITY_MAX: int = 99
## A flat ride may not pay for itself in less than this many months (3
## months is 24 game days) even when full every minute.
const PAYBACK_MIN_MONTHS: int = 3
const TRACK_PRICE_MIN: int = 1000
const TRACK_PRICE_MAX: int = 10000
const CAR_PRICE_MIN: int = 10000
const CAR_PRICE_MAX: int = 200000
## Soft limits for the table: slower than this, or fewer riders a month.
const PAYBACK_SOFT_MONTHS: int = 60
const CAPACITY_SOFT: int = 40
const MOTION_S_PER_MONTH: int = 480

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = DefLoader.new().load_all()
	return _lib


func _ids() -> Array:
	var ids: Array = _defs().rides.keys()
	ids.sort()
	return ids


## Riders a month when full, for a flat ride that is not boat hire.
static func capacity(def: RideDef) -> int:
	return def.seats * MOTION_S_PER_MONTH / maxi(1, def.cycle_s)


## Suggested price of a new ride in pay per ride parks (age 1.10).
static func new_price(def: RideDef) -> int:
	var appeal: int = RideMath.appeal(def.excitement, 0)
	return RideMath.suggested(RideMath.fair_ride_price(appeal, "rides"), 10)


## Net cents a month when full; payback in tenths of a month, -1 for never.
static func payback_tenths(def: RideDef) -> int:
	var net: int = capacity(def) * new_price(def) - def.run_cost
	return def.build_cost * 10 / net if net > 0 else -1


func test_every_ride_is_within_the_limits() -> void:
	var checked: int = 0
	for id: String in _ids():
		var def: RideDef = _defs().ride(id)
		checked += 1
		assert_true(def.run_cost > 0, "%s runs for free" % id)
		assert_true(def.wear >= WEAR_MIN and def.wear <= WEAR_MAX, "%s wear %d" % [id, def.wear])
		assert_true(def.reliability >= RELIABILITY_MIN and def.reliability <= RELIABILITY_MAX, "%s reliability %d" % [id, def.reliability])
		assert_true(def.research_tier >= 1 and def.research_tier <= 4, "%s research tier %d" % [id, def.research_tier])
		if def.kind == "tracked":
			var t: Dictionary = def.track
			var track_price: int = int(t.get("track_price", 0))
			var car_price: int = int(t.get("car_price", 0))
			assert_true(track_price >= TRACK_PRICE_MIN and track_price <= TRACK_PRICE_MAX, "%s track price %d" % [id, track_price])
			assert_true(car_price >= CAR_PRICE_MIN and car_price <= CAR_PRICE_MAX, "%s car price %d" % [id, car_price])
			assert_true(int(t.get("run_cost_per_car", 0)) > 0, "%s cars run for free" % id)
			assert_true(int(t.get("seats_per_car", 0)) >= 1, "%s has no seats" % id)
			assert_true(def.extras.is_empty(), "%s: tracked rides take no extras in wave 1" % id)
			continue
		assert_true(def.build_cost >= BUILD_MIN and def.build_cost <= BUILD_MAX, "%s build %d" % [id, def.build_cost])
		assert_true(def.excitement >= 50 and def.excitement <= 1000, "%s excitement %d" % [id, def.excitement])
		assert_false(def.extras.is_empty(), "%s takes no extras" % id)
		for extra: String in def.extras:
			var ok: bool
			if def.mode == "walkthrough" or def.mode == "show":
				ok = extra == "lights" or extra == "effects"
			elif def.category == "water":
				ok = extra == "lights" or extra == "seats" or extra == "splash"
			else:
				ok = extra == "lights" or extra == "effects" or extra == "seats"
			assert_true(ok, "%s (%s, %s) takes %s" % [id, def.mode, def.category, extra])
		if def.is_boat_hire():
			continue
		var per_run: int = def.build_cost / def.run_cost
		assert_true(per_run >= BUILD_PER_RUN_MIN and per_run <= BUILD_PER_RUN_MAX, "%s build is %d months of running" % [id, per_run])
		assert_true(def.seats >= 1, "%s has no seats" % id)
		assert_true(def.cycle_s >= CYCLE_MIN_S and def.cycle_s <= CYCLE_MAX_S, "%s cycle %d s" % [id, def.cycle_s])
		var tenths: int = payback_tenths(def)
		assert_true(tenths < 0 or tenths >= PAYBACK_MIN_MONTHS * 10, "%s pays for itself in %d.%d months" % [id, tenths / 10, tenths % 10])
	assert_true(checked > 100, "all definitions read: %d" % checked)


func test_a_table_of_outliers_for_the_designer() -> void:
	var lines: PackedStringArray = PackedStringArray()
	for id: String in _ids():
		var def: RideDef = _defs().ride(id)
		if def.kind == "tracked" or def.is_boat_hire():
			continue
		var tenths: int = payback_tenths(def)
		var cap: int = capacity(def)
		if tenths < 0 or tenths > PAYBACK_SOFT_MONTHS * 10 or cap < CAPACITY_SOFT:
			lines.append("%s | build $%d | run $%d/mo | %d riders/mo | price $%d.%02d | payback %s" % [id, def.build_cost / 100,
				def.run_cost / 100, cap, new_price(def) / 100, new_price(def) % 100,
				"never" if tenths < 0 else "%d.%d mo" % [tenths / 10, tenths % 10]])
	for line: String in lines:
		print("OUTLIER " + line)
	assert_true(true)
