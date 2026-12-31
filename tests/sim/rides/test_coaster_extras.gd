# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Coaster extras (FEATURES F27): track lights, the themed station and the
## better ride camera. Prices, refusals, B, the night appeal, lit paths, the
## station's scenery and theme, the photo chance, running cost, refunds,
## save and load.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const LIGHTS: int = 16
const FRONT: int = 32
const PHOTO: int = 64


## A coaster on a 64 tile park, with an on-ride photo piece or without.
func _coaster(p: Park, photo: bool = true) -> Ride:
	var ids: Array = Fx.hill(6)
	ids.append_array(["straight:photo" if photo else "straight", "straight"])
	ids.append_array(["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"])
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	var r: Ride = Fx.layout(p, 6, 40, 0, ids)
	assert_not_null(r, "a finished coaster")
	return r


func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), p.defs)
	assert_not_null(q, SaveStore.last_error)
	return q


func test_prices() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var meters: int = roundi(r.track.length())
	assert_eq(RideStore.extra_price_for(r, "track_lights"), maxi(50000, meters * 400), "$4 a meter, at least $500")
	r.track._total = 400.0
	assert_eq(RideStore.extra_price_for(r, "track_lights"), 160000, "400 m cost $1,600")
	r.track._total = 60.0
	assert_eq(RideStore.extra_price_for(r, "track_lights"), 50000, "at least $500")
	assert_eq(RideStore.extra_price_for(r, "station_front"), 150000)
	assert_eq(RideStore.extra_price_for(r, "photo_plus"), 80000)


func test_fitting_track_lights() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var price: int = RideStore.extra_price_for(r, "track_lights")
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var refund: int = RideArea.ride_refund(r, false)
	var run: int = p.rides.monthly_cost(r)
	var bonus: int = int(RideBonus.compute(p, r)["total"])
	var result: CommandResult = p.execute(RideArea.ride_extra(r.id, "track_lights"))
	assert_true(result.ok, result.error)
	assert_eq(p.finance.cash, cash - price)
	assert_eq(r.paid, paid + price, "joins what the ride cost")
	assert_eq(RideArea.ride_refund(r, false), refund + price, "and what demolishing pays back")
	assert_eq(r.extras, LIGHTS)
	assert_eq(p.rides.monthly_cost(r), run + 500, "$5 a month")
	assert_eq(int(RideBonus.compute(p, r)["total"]), mini(RideBonus.CAP_TRACKED, bonus + 10), "B + 0.10")
	assert_true(r.bonus_dirty)
	assert_eq(p.check(RideArea.ride_extra(r.id, "track_lights")).error, "has_extra")
	# Building more track later does not charge again.
	cash = p.finance.cash
	r.track._total += 100.0
	assert_eq(p.finance.cash, cash)
	assert_eq(p.finance.ledger_sum(), p.finance.cash)


func test_what_each_ride_takes() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _coaster(p, false)
	if r == null:
		return
	for extra: String in ["lights", "effects", "seats", "splash"]:
		assert_eq(p.check(RideArea.ride_extra(r.id, extra)).error, "not_extra", "a flat ride's %s" % extra)
	assert_eq(p.check(RideArea.ride_extra(r.id, "photo_plus")).error, "no_photo", "needs an on-ride photo piece")
	assert_true(p.execute(RideArea.ride_extra(r.id, "track_lights")).ok)
	assert_true(p.execute(RideArea.ride_extra(r.id, "station_front")).ok)
	assert_eq(RideStore.extra_count(r), 2)
	var q: Park = Fakes.park()
	(q.defs.rides["carousel"] as RideDef).extras = PackedStringArray(["lights", "effects", "seats"])
	var placed: CommandResult = q.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(placed.ok, placed.error)
	var flat: int = int(placed.data.get("id", 0))
	for extra: String in ["track_lights", "station_front", "photo_plus"]:
		assert_eq(q.check(RideArea.ride_extra(flat, extra)).error, "not_extra", "a coaster's %s" % extra)
	var poor: Park = Fx.park(64)
	var s: Ride = _coaster(poor)
	if s == null:
		return
	poor.finance.add(poor, "L16", -poor.finance.cash)
	assert_eq(poor.check(RideArea.ride_extra(s.id, "station_front")).error, "no_cash")
	assert_eq(s.extras, 0, "checks change nothing")


func test_track_lights_lift_the_appeal_only_at_night() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _coaster(p)
	if r == null:
		return
	r.excitement = 600
	p.day_night.enabled = true
	for t: int in [1000, 8000]:
		p.clock.tick = t
		r.extras = 0
		var plain: int = p.rides.appeal(p, r)
		r.extras = LIGHTS
		var lit: int = p.rides.appeal(p, r)
		if DayNight.is_night_at(t):
			assert_eq(lit, plain * 1100 / 1000, "× 1.10 at night")
		else:
			assert_eq(lit, plain, "the same by day")
	assert_true(DayNight.is_night_at(8000), "8000 is a night tick")


func test_track_lights_light_the_paths_near_the_track() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _coaster(p)
	if r == null:
		return
	p.day_night.enabled = true
	p.day_night.mark_dirty()
	p.day_night.refresh(p)
	r.extras = LIGHTS
	var along: Array[Vector2i] = RideStore.track_light_tiles(r)
	r.extras = 0
	assert_true(along.size() > r.track.station_length, "the whole track, not only the station")
	var dark: Vector2i = Vector2i(-1, -1)
	for t: Vector2i in along:
		if p.day_night.light_count(t) == 0:
			dark = t
			break
	assert_ne(dark, Vector2i(-1, -1), "some track tile is dark without the lights")
	assert_true(p.execute(RideArea.ride_extra(r.id, "track_lights")).ok)
	p.day_night.refresh(p)
	assert_true(p.day_night.is_lit(dark), "lit once the lights are on")
	assert_true(p.day_night.is_lit(dark + Vector2i(2, 0)) or dark.x + 2 >= p.world.width, "2 tiles away too")


func test_the_themed_station_counts_as_scenery_with_the_theme_near_it() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var before: Dictionary = RideBonus.compute(p, r)
	assert_true(p.execute(RideArea.ride_extra(r.id, "station_front")).ok)
	var bare: Dictionary = RideBonus.compute(p, r)
	assert_true(int(bare["parts"][0]) > int(before["parts"][0]), "value 12 on the station's middle tile")
	assert_eq(str(bare["front_theme"]), "", "no theme near it")
	# Fairground scenery beside the station tags the facade.
	var mid: Vector2i = RideStore.station_front_tile(r)
	assert_true(mid.x >= 0)
	var placed: int = 0
	for dx: int in range(-2, 3):
		for dy: int in [2, -2]:
			if p.execute(WorldArea.scenery_place("fair_booth", mid.x + dx, mid.y + dy, 0)).ok:
				placed += 1
	assert_true(placed > 0, "some fairground scenery stands near the station")
	var themed: Dictionary = RideBonus.compute(p, r)
	assert_eq(str(themed["front_theme"]), "fairground")
	# The view reads it from the ride once the bonus is worked out.
	r.bonus_dirty = true
	for i: int in SimClock.TICKS_PER_SECOND * 2:
		RideBonus.refresh(p)
		p.clock.tick += 1
	assert_eq(r.front_theme, "fairground")


func test_the_better_ride_camera_adds_five_points() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _coaster(p)
	if r == null:
		return
	var chance: int = GuestStore.PHOTO_BASE * 100 + GuestStore.PHOTO_PER_E * 500
	assert_eq(chance + RideStore.photo_extra(r), 3000, "30% at E_app 5.00 without it")
	assert_true(p.execute(RideArea.ride_extra(r.id, "photo_plus")).ok)
	assert_eq(chance + RideStore.photo_extra(r), 3500, "35% with it")
	var q: Park = Fx.park(64)
	var s: Ride = _coaster(q, false)
	if s == null:
		return
	s.extras = PHOTO
	assert_eq(RideStore.photo_extra(s), 0, "nothing without the photo piece")


func test_save_and_load() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = _coaster(p)
	if r == null:
		return
	assert_false(JSON.stringify(SaveStore.park_to_dict(p)).contains("\"extras\""), "none writes nothing")
	for extra: String in ["track_lights", "station_front", "photo_plus"]:
		assert_true(p.execute(RideArea.ride_extra(r.id, extra)).ok, extra)
	var q: Park = _reload(p)
	assert_eq(q.rides.ride(r.id).extras, LIGHTS | FRONT | PHOTO)
	assert_eq(SaveStore.state_hash(q), SaveStore.state_hash(p))
	assert_eq(q.rides.monthly_cost(q.rides.ride(r.id)), p.rides.monthly_cost(r))
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	for pair: Array in [[128, 0], [127, 112], [15, 0], [16, 16], [-1, 0], ["x", 0], [1.5, 0], [null, 0]]:
		var copy: Dictionary = data.duplicate(true)
		for item: Dictionary in copy["rides"]["rides"]:
			item["extras"] = pair[0]
		var loaded: Park = SaveStore.park_from_dict(copy, p.defs)
		assert_not_null(loaded, SaveStore.last_error)
		assert_eq(loaded.rides.ride(r.id).extras, int(pair[1]), "extras %s" % str(pair[0]))
	# A flat ride never keeps a coaster extra from a file.
	var f: Park = Fakes.park()
	(f.defs.rides["carousel"] as RideDef).extras = PackedStringArray(["lights", "effects", "seats"])
	var placed: CommandResult = f.execute(RideArea.ride_place("carousel", 10, 10, 0))
	assert_true(placed.ok, placed.error)
	var fdata: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(f)))
	for item: Dictionary in fdata["rides"]["rides"]:
		item["extras"] = 112 | 1
	var fl: Park = SaveStore.park_from_dict(fdata, f.defs)
	assert_not_null(fl, SaveStore.last_error)
	assert_eq(fl.rides.ride(int(placed.data["id"])).extras, 1, "only its own lights")
