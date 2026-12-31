# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The director over real coasters built with the real commands: what it plans
## in the park view and on the ride camera, lap by lap.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

static var _streams: Dictionary[String, AudioStreamWAV] = {}


func _director() -> AudioDirector:
	if _streams.is_empty():
		var b: SoundBank = SoundBank.new()
		for name: String in SoundBank.EFFECTS:
			b._build_effect(name)
		_streams = b.streams
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	d.sounds = _streams
	return d


## A park with a steel coaster. Returns {"park", "ride"}.
func _steel() -> Dictionary:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append("loop_medium_r")
	ids.append("straight")
	ids.append_array(["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"])
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	var r: Ride = Fx.layout(p, 6, 40, 0, ids)
	assert_not_null(r, "coaster built")
	return {"park": p, "ride": r}


## A park with a wooden coaster.
func _wood() -> Dictionary:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append_array(["straight", "curve_large_r", "curve_large_r"])
	ids.append_array(Fx.times("straight", 10))
	var r: Ride = Fx.layout(p, 6, 40, 0, ids, true, true, "wooden_coaster")
	assert_not_null(r, "wooden coaster built")
	return {"park": p, "ride": r}


## Runs the ride's test lap, feeding the director each tick the way the park
## screen does at 20 ticks a second. Returns what was planned: "streams" (the
## names), "bursts", "wind_slow" and "wind_fast" (the cab wind gain near the
## slowest and fastest moments), "top_speed".
func _drive(d: AudioDirector, made: Dictionary, riding: bool, focus: Vector3, ticks: int, full: bool = true) -> Dictionary:
	var park: Park = made["park"]
	var ride: Ride = made["ride"]
	park.rides.start_test(park, ride, false)
	d.show_park(park)
	d._settle = 0.0
	var seen: Dictionary = {}
	var top: float = 0.0
	var wind_at_top: float = 0.0
	var wind_slow: float = 1.0
	for i: int in ticks:
		park.tick()
		var events: Array[Dictionary] = park.events.drain()
		var track: TrackRide = ride.track
		var v: float = track.speed(0)
		var eye: Vector3 = track.car_transform(0, 0).origin + Vector3(0.0, 1.2, 0.0)
		d.set_ride_view(riding, eye, v, ride.id)
		# The game's _process moves the director's clock. A test drives it by hand.
		d._clock += 0.05
		if full:
			if ride.riders.size() < 8:
				ride.riders.resize(8)
			ride.riders.fill(7)
		d.update_audio(events, focus, 40.0, 0.05)
		if full:
			ride.riders.fill(0)
		for k: int in d._want_count:
			var w: AudioDirector.Want = d._wants[k]
			seen[w.stream] = true
			if w.stream == "wind" and w.key == AudioDirector.KEY_CAB_WIND:
				if v >= top:
					top = v
					wind_at_top = w.gain
				if v < 3.0:
					wind_slow = minf(wind_slow, w.gain)
	return {"streams": seen, "bursts": d.burst_count, "wind_fast": wind_at_top, "wind_slow": wind_slow, "top_speed": top}


func test_riding_a_steel_coaster_plays_wind_rumble_chain_brakes_and_screams() -> void:
	var d: AudioDirector = _director()
	var got: Dictionary = _drive(d, _steel(), true, Vector3(500, 0, 500), 2400)
	var seen: Dictionary = got["streams"]
	print("audio: steel cab planned %s, top speed %.1f m/s, %d bursts" % [seen.keys(), got["top_speed"], got["bursts"]])
	assert_true(seen.has("wind"), "wind")
	assert_true(seen.has("rumble_steel"), "steel rumble")
	assert_true(seen.has("chain"), "lift chain")
	assert_true(seen.has("brake"), "brakes")
	assert_true(int(got["bursts"]) >= 1, "a scream on the drop")
	assert_true(d.last_burst.begins_with("scream"), "riders scream, not laugh: " + d.last_burst)
	assert_true(float(got["top_speed"]) > 10.0, "the train got fast")
	assert_true(float(got["wind_fast"]) > float(got["wind_slow"]) * 3.0, "wind rises with speed: slow %.3f fast %.3f" % [got["wind_slow"], got["wind_fast"]])
	d.free()


func test_a_wooden_coaster_rattles_and_uses_the_heavy_chain() -> void:
	var d: AudioDirector = _director()
	var got: Dictionary = _drive(d, _wood(), true, Vector3(500, 0, 500), 1800)
	var seen: Dictionary = got["streams"]
	print("audio: wood cab planned %s" % [seen.keys()])
	assert_true(seen.has("rumble_wood"), "wood rattle")
	assert_true(seen.has("chain_wood"), "heavy lift chain")
	assert_false(seen.has("rumble_steel"), "no steel hum on wood")
	d.free()


func test_in_the_park_view_the_ride_is_heard_near_and_not_far() -> void:
	var near: AudioDirector = _director()
	var made: Dictionary = _steel()
	var ride: Ride = made["ride"]
	var station: Vector3 = Vector3(float(ride.track.station_tile.x) * 4.0 + 12.0, 0.0, float(ride.track.station_tile.y) * 4.0)
	var heard: Dictionary = _drive(near, made, false, station, 1500)
	var seen: Dictionary = heard["streams"]
	print("audio: steel from the park view planned %s" % [seen.keys()])
	assert_true(seen.has("rumble_steel") or seen.has("chain"), "the ride is heard from near")
	assert_false(seen.has("wind"), "the seat wind is only for riders")
	near.free()
	var far: AudioDirector = _director()
	var quiet: Dictionary = _drive(far, _steel(), false, Vector3(900, 0, 900), 1500)
	var seen2: Dictionary = quiet["streams"]
	assert_false(seen2.has("rumble_steel") or seen2.has("chain"), "nothing heard from far away")
	far.free()


func test_the_ridden_ride_is_not_also_played_from_the_distance() -> void:
	var d: AudioDirector = _director()
	var made: Dictionary = _steel()
	var ride: Ride = made["ride"]
	var station: Vector3 = Vector3(float(ride.track.station_tile.x) * 4.0, 0.0, float(ride.track.station_tile.y) * 4.0)
	var got: Dictionary = _drive(d, made, true, station, 600)
	# Park keys are ride id * 100 + a code. While riding, none may belong to this ride.
	for k: int in d._want_count:
		var key: int = d._wants[k].key
		assert_true(key < 0 or key / 100 != ride.id, "ridden ride planned twice, key %d" % key)
	assert_true((got["streams"] as Dictionary).has("wind"))
	d.free()


func test_pausing_the_game_silences_the_ride_loops() -> void:
	var d: AudioDirector = _director()
	_drive(d, _steel(), true, Vector3.ZERO, 400)
	d.set_paused(true)
	d._plan_rides(0.1)
	assert_eq(d._want_count, 0, "no wishes while paused")
	for v: AudioDirector.LoopVoice in d._loops:
		assert_eq(v.target, 0.0)
	d.free()


# The gentle rides ------------------------------------------------------------------------

## A park with a ride of this def and a plain loop. Returns {"park", "ride"} or {} when it could not be built.
func _gentle(def_id: String) -> Dictionary:
	# Different rides allow different bends. Use the first one the ride accepts.
	for curve: String in ["curve_large_r", "curve_small_r", "curve_medium_r", "curve_r"]:
		var p: Park = Fx.park(64)
		var ids: Array = Fx.times("straight", 8)
		ids.append_array([curve, curve])
		ids.append_array(Fx.times("straight", 6))
		var r: Ride = Fx.layout(p, 6, 40, 0, ids, true, true, def_id)
		if r != null:
			return {"park": p, "ride": r}
	return {}


func test_each_gentle_ride_plays_its_own_rumble_in_the_park_and_on_the_ride_camera() -> void:
	var expect: Dictionary = {
		"go_karts": "rumble_kart", "car_ride": "rumble_vintage", "story_ride": "rumble_story", "mini_railway": "rumble_rail",
		"monorail": "rumble_mono", "chairlift": "rumble_cable", "river_rapids": "rumble_rapids",
	}
	var built: int = 0
	for def_id: String in expect:
		var made: Dictionary = _gentle(def_id)
		if made.is_empty():
			print("audio: %s could not be laid out here" % def_id)
			continue
		built += 1
		var d: AudioDirector = _director()
		var got: Dictionary = _drive(d, made, false, Vector3(float((made["ride"] as Ride).track.station_tile.x) * 4.0, 0.0, float((made["ride"] as Ride).track.station_tile.y) * 4.0), 1500)
		var seen: Dictionary = got["streams"]
		print("audio: %s park view planned %s, top speed %.1f m/s" % [def_id, seen.keys(), got["top_speed"]])
		assert_true(seen.has(expect[def_id]), "%s: %s from the park" % [def_id, expect[def_id]])
		d.free()
		var d2: AudioDirector = _director()
		var made2: Dictionary = _gentle(def_id)
		var got2: Dictionary = _drive(d2, made2, true, Vector3(500, 0, 500), 1500)
		assert_true((got2["streams"] as Dictionary).has(expect[def_id]), "%s: %s on the ride camera" % [def_id, expect[def_id]])
		d2.free()
	assert_true(built >= 1, "at least one gentle ride could be laid out")


func test_the_railway_whistles_when_it_pulls_out() -> void:
	var made: Dictionary = _gentle("mini_railway")
	if made.is_empty():
		print("audio: mini_railway could not be laid out here")
		return
	var d: AudioDirector = _director()
	_drive(d, made, false, Vector3(float((made["ride"] as Ride).track.station_tile.x) * 4.0, 0.0, float((made["ride"] as Ride).track.station_tile.y) * 4.0), 1500)
	print("audio: railway shots %d, last %s" % [d.shot_count, d.last_shot])
	assert_true(d.shot_count >= 1, "a whistle")
	d.free()


## A water ride with one tall hill and a run out. Returns {"park", "ride"}.
func _flume(def_id: String) -> Dictionary:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(5)
	ids.append_array(Fx.times("straight", 10))
	var r: Ride = Fx.layout(p, 6, 40, 0, ids, true, true, def_id)
	assert_not_null(r, def_id + " laid out")
	if r == null:
		return {}
	return {"park": p, "ride": r}


func test_a_boat_splashes_at_the_foot_of_the_drop_in_the_park_and_on_the_ride_camera() -> void:
	for def_id: String in ["log_flume", "splash_boats"]:
		var made: Dictionary = _flume(def_id)
		if made.is_empty():
			continue
		var park: Park = made["park"]
		var ride: Ride = made["ride"]
		var d: AudioDirector = _director()
		park.rides.start_test(park, ride, false)
		d.show_park(park)
		d._settle = 0.0
		var splashes: int = 0
		var last: int = 0
		for i: int in 1400:
			park.tick()
			var ev: Array[Dictionary] = park.events.drain()
			d._clock += 0.05
			d.update_audio(ev, ride.track.car_transform(0, 0).origin, 40.0, 0.05)
			if d.last_shot == "splash" and d.shot_count > last:
				splashes += 1
			last = d.shot_count
		print("audio: %s park view: %d splash sounds in 70 s with %d trains" % [def_id, splashes, ride.track.train_count])
		assert_true(splashes >= 1, def_id + " splashes in the park view")
		# A splash is not played again and again in one drop.
		assert_true(splashes <= ride.track.train_count * 3, def_id + " does not splash over and over")
		d.free()
		var d2: AudioDirector = _director()
		var made2: Dictionary = _flume(def_id)
		var park2: Park = made2["park"]
		var ride2: Ride = made2["ride"]
		park2.rides.start_test(park2, ride2, false)
		d2.show_park(park2)
		d2._settle = 0.0
		var cab_splashes: int = 0
		var prev: int = 0
		for i: int in 1400:
			park2.tick()
			var ev2: Array[Dictionary] = park2.events.drain()
			var eye: Vector3 = ride2.track.car_transform(0, 0).origin + Vector3(0.0, 1.2, 0.0)
			d2._clock += 0.05
			d2.set_ride_view(true, eye, ride2.track.speed(0), ride2.id)
			d2.update_audio(ev2, eye, 40.0, 0.05)
			if d2.last_shot == "splash" and d2.shot_count > prev:
				cab_splashes += 1
			prev = d2.shot_count
		assert_true(cab_splashes >= 1, def_id + " splashes on the ride camera")
		d2.free()


func test_the_photo_piece_clicks_once_as_a_train_passes() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(6)
	ids.append_array(["straight:photo", "straight"])
	ids.append_array(["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"])
	ids.append_array(Fx.times("straight", 12))
	ids.append_array(Fx.times("straight:brake", 4))
	var r: Ride = Fx.layout(p, 6, 40, 0, ids)
	assert_not_null(r, "coaster with a photo piece")
	if r == null:
		return
	var d: AudioDirector = _director()
	p.rides.start_test(p, r, false)
	d.show_park(p)
	d._settle = 0.0
	var clicks: int = 0
	var last: int = 0
	var lap_ticks: int = 0
	for i: int in 1500:
		p.tick()
		var ev: Array[Dictionary] = p.events.drain()
		d._clock += 0.05
		d.update_audio(ev, r.track.car_transform(0, 0).origin, 40.0, 0.05)
		if d.last_shot == "photo" and d.shot_count > last:
			clicks += 1
		last = d.shot_count
	print("audio: photo clicks in a test lap: %d (%d trains)" % [clicks, r.track.train_count])
	assert_true(clicks >= 1, "a click")
	assert_true(clicks <= r.track.train_count * 2, "once per pass")
	d.free()


func test_an_empty_train_is_silent_of_riders() -> void:
	var d: AudioDirector = _director()
	var got: Dictionary = _drive(d, _steel(), true, Vector3(500, 0, 500), 2400, false)
	print("audio: empty train, %d bursts" % int(got["bursts"]))
	assert_eq(int(got["bursts"]), 0, "nobody aboard, nobody screams")
	d.free()
