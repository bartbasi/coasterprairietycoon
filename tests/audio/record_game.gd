# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Records the game's own mix: real parks, a real AudioDirector with its buses and effects, and a
## capture on the Master bus (after the limiter) and on each bus. It plays in real time, so a run takes as
## long as the recording. Writes wav files and a text report with the levels of every scene.
##   bash scripts/cpu.sh 900 --path . --script res://tests/audio/record_game.gd -- out=<folder>
## Options: music=<level> sets the park music level, only_music runs only the music part.
## The parks: a busy park with 300 more guests walking in (rides, stalls, crowd), and a clean park with a steel
## and a wooden coaster that have passed their ride test and been opened. The harness has two shortcuts, both
## said in the report: the tunnel scene forces the tunnel goal on a real ride camera, and the music run
## shortens the pauses and cuts tunes to excerpts.

const BusyPark: GDScript = preload("res://tests/sim/busy_park.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const BUSES: Dictionary[String, String] = {"master": "Master", "music": "Music", "rides": "Rides", "crowd": "Crowd", "ui": "UI"}

var _dir: String = ""
var _park: Park
var _busy: Park
var _steel_park: Park
var _wood_park: Park
var _steel: Ride
var _wood: Ride
var _d: AudioDirector
var _caps: Dictionary[String, AudioEffectCapture] = {}
var _rate: int = 44100
var _rec: PackedFloat32Array = PackedFloat32Array()
var _sums: Dictionary[String, float] = {}
var _counts: Dictionary[String, int] = {}
var _mwin: PackedFloat64Array = PackedFloat64Array()
## One second windows of the rides bus: the loudest tells what the best moment of the scene was.
var _mpeak: float = 0.0
var _win_sum: Array[float] = [0.0, 0.0]
var _win_n: Array[int] = [0, 0]
var _win_max: Array[float] = [0.0, 0.0]
var _scene_peak: float = 0.0
var _mwin_sum: float = 0.0
var _mwin_n: int = 0
var _notes: PackedStringArray = PackedStringArray()
var _tick_debt: float = 0.0
var _last_us: int = 0
var _focus: Vector3 = Vector3.ZERO
var _zoom: float = 40.0
var _music_level: float = -1.0
var _base: int = 0
var _only_music: bool = false
## Where a train is on its lift, at its highest point and where it brakes hardest, for each coaster kind.
var _spots: Dictionary[String, Dictionary] = {}


func _initialize() -> void:
	_dir = OS.get_environment("TEMP").path_join("coaster_audio")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_dir = arg.substr(4)
		elif arg == "only_music":
			_only_music = true
		elif arg.begins_with("music="):
			_music_level = float(arg.substr(6))
	DirAccess.make_dir_recursive_absolute(_dir)
	_run()


func _say(line: String) -> void:
	_notes.append(line)
	print(line)


func _db(x: float) -> float:
	return 20.0 * log(maxf(x, 0.000001)) / log(10.0)


## A coaster park: the ride is built, tested through its own command, and opened.
func _coaster_park(def_id: String, ids: Array) -> Array:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 6, 40, 0, ids, true, true, def_id)
	if r == null:
		_say("  %s: could not be laid out" % def_id)
		return [p, null]
	var res: CommandResult = p.execute(RideArea.ride_test(r.id, false))
	var ticks: int = 0
	while r.state == Ride.State.TESTING and ticks < 20 * 900:
		p.tick()
		ticks += 1
	_say("  %s: test command ok %s, ran %d ticks, state after %d, test passed %s" % [def_id, str(res.ok), ticks, r.state, str(r.state != Ride.State.TESTING)])
	var opened: CommandResult = _link_and_open(p, r)
	_say("  %s: open ok %s %s, state now %d" % [def_id, str(opened.ok), opened.error, r.state])
	_scout(p, r, def_id)
	return [p, r]


## Runs the train once round and notes three places for a fixed camera: mid lift, the top of the first hill,
## and where it slows hardest.
func _scout(p: Park, r: Ride, key: String) -> void:
	if r.state != Ride.State.TESTING and r.state != Ride.State.OPEN:
		p.rides.start_test(p, r, false)
	var lift: Vector3 = Vector3.ZERO
	var lift_n: int = 0
	var top: Vector3 = Vector3.ZERO
	var top_y: float = -1.0
	var brake: Vector3 = Vector3.ZERO
	var worst: float = 0.0
	var last_v: float = 0.0
	var best_speed: float = 0.0
	for i: int in 2400:
		p.tick()
		if r.track == null or r.track.trains.is_empty():
			continue
		var pos: Vector3 = r.track.car_transform(0, 0).origin
		var v: float = r.track.speed(0)
		best_speed = maxf(best_speed, v)
		if r.track.train_on_lift(0):
			lift_n += 1
			if lift_n == 1:
				lift = pos
			lift = lift.lerp(pos, 0.5) if lift_n > 1 and lift_n % 20 == 0 else lift
		if pos.y > top_y:
			top_y = pos.y
			top = pos
		var acc: float = (v - last_v) * 20.0
		last_v = v
		if acc < worst and v > 1.5:
			worst = acc
			brake = pos
	_spots[key] = {"lift": lift, "top": top, "brake": brake}
	_say("  %s: top speed %.1f m/s, lift samples %d, highest %.1f m, hardest slowing %.1f m/s2" % [key, best_speed, lift_n, top_y, worst])


## Gives the ride an entrance and an exit beside the station, as a player would, then opens it.
func _gates_and_open(p: Park, r: Ride) -> CommandResult:
	var st: Vector2i = r.track.station_tile
	var done: PackedStringArray = PackedStringArray()
	for which: String in ["entrance", "exit"]:
		var placed: bool = false
		for off: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-2, 0), Vector2i(1, 0), Vector2i(0, -2), Vector2i(0, 2), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(1, -1)]:
			for dir: int in 4:
				var res: CommandResult = p.execute(RideArea.ride_gate(r.id, which, st.x + off.x, st.y + off.y, dir))
				if res.ok:
					placed = true
					done.append("%s at %s dir %d" % [which, str(st + off), dir])
					break
			if placed:
				break
	_say("  gates: " + ", ".join(done))
	return p.execute(RideArea.ride_open(r.id))


## Joins the ride to the park with the same plan the one tap tool uses (RideLink.plan: a queue from the entrance and
## a path from the exit), opens it, and sends guests to it. Falls back to bare gates when the plan is refused.
func _link_and_open(p: Park, r: Ride) -> CommandResult:
	var plan: Dictionary = RideLink.plan(p, r.id)
	_say("  link plan ok %s cost %d: %s" % [str(plan["ok"]), int(plan["cost"]), str(plan["text"])])
	if not bool(plan["ok"]):
		return _gates_and_open(p, r)
	for c: Dictionary in plan["commands"]:
		var res: CommandResult = p.execute(c)
		if not res.ok:
			_say("  link command %s refused: %s" % [str(c.get("type", "")), res.error])
	var opened: CommandResult = p.execute(RideArea.ride_open(r.id))
	if p.guests.ids.size() < 40:
		for i: int in 60:
			p.guests._spawn(p, p.clock.tick)
	for i: int in 2400:
		p.tick()
	_say("  riders so far %d, queue %d, guests %d, state %d" % [r.riders_total, r.queue.size(), p.guests.ids.size(), r.state])
	return opened


## Finds free land in the busy park for a coaster, tests it through its own command, joins it to the paths with
## RideLink.plan, opens it and lets guests come. Returns the ride or null when no place fitted.
func _coaster_in_busy(def_id: String, ids: Array) -> Ride:
	var r: Ride = null
	for y: int in [6, 12, 18, 24]:
		for x: int in [16, 22, 28, 34, 40, 10, 4]:
			var known: PackedInt32Array = _busy.rides.ids.duplicate()
			r = Fx.layout(_busy, x, y, _busy.world.tile_low(Vector2i(x, y)), ids, true, true, def_id)
			# Keep the place only when the one tap plan can join it to the paths.
			if r != null and not bool(RideLink.plan(_busy, r.id)["ok"]):
				r = null
			if r != null:
				break
			for id: int in _busy.rides.ids:
				if not known.has(id):
					_busy.execute(RideArea.ride_demolish(id))
			for i: int in 5:
				_busy.tick()
		if r != null:
			break
	if r == null:
		_say("  %s: no free place in the busy park" % def_id)
		return null
	_say("  %s: laid out at tile %s in the busy park" % [def_id, str(r.track.station_tile)])
	var res: CommandResult = _busy.execute(RideArea.ride_test(r.id, false))
	var ticks: int = 0
	while r.state == Ride.State.TESTING and ticks < 20 * 900:
		_busy.tick()
		ticks += 1
	_say("  %s: test command ok %s, ran %d ticks, test passed %s" % [def_id, str(res.ok), ticks, str(r.state != Ride.State.TESTING)])
	var opened: CommandResult = _link_and_open(_busy, r)
	_say("  %s: open ok %s %s, state now %d" % [def_id, str(opened.ok), opened.error, r.state])
	_scout(_busy, r, def_id)
	return r


func _run() -> void:
	SoundCache.dir_override = OS.get_environment("TEMP").path_join("coaster_record_cache")
	_say("Building the parks...")
	var steel_ids: Array = Fx.hill(6)
	steel_ids.append("loop_medium_r")
	steel_ids.append("straight")
	steel_ids.append_array(["bank_0_r1", "bank_r1_r2", "curve_large_r_b2", "curve_large_r_b2", "bank_r2_r1", "bank_r1_0"])
	steel_ids.append_array(Fx.times("straight", 12))
	steel_ids.append_array(Fx.times("straight:brake", 4))
	var wood_ids: Array = Fx.hill(6)
	wood_ids.append_array(["straight", "curve_large_r", "curve_large_r"])
	wood_ids.append_array(Fx.times("straight", 10))
	var made: Dictionary = BusyPark.make(7, 1200 * 2, true)
	_busy = made["park"]
	# Both coasters go into the busy park, joined to its paths with the one tap plan, so guests queue and ride.
	# Plain shapes that fit between the paths: a lift, a drop and a run out (the steel one ends in brakes).
	var steel_busy: Array = Fx.hill(6)
	steel_busy.append_array(Fx.times("straight", 8))
	steel_busy.append_array(Fx.times("straight:brake", 3))
	var wood_busy: Array = Fx.hill(6)
	wood_busy.append_array(Fx.times("straight", 8))
	_wood = _coaster_in_busy("wooden_coaster", wood_busy)
	_steel = _coaster_in_busy("looping_coaster", steel_busy)
	_steel_park = _busy
	_wood_park = _busy
	if _steel == null:
		var made_steel: Array = _coaster_park("looping_coaster", steel_ids)
		_steel_park = made_steel[0]
		_steel = made_steel[1]
	if _wood == null:
		var made_wood: Array = _coaster_park("wooden_coaster", wood_ids)
		_wood_park = made_wood[0]
		_wood = made_wood[1]
	var before: int = _busy.guests.ids.size()
	for i: int in 300:
		_busy.guests._spawn(_busy, _busy.clock.tick)
	var kids: int = 0
	for id: int in _busy.guests.ids:
		var g: Guest = _busy.guests.guest(id)
		if g != null and id % 4 == 0 and g.age_band != 0:
			g.age_band = 0
		if g != null and g.age_band == 0:
			kids += 1
	for i: int in 800:
		_busy.tick()
	_say("Busy park: %d rides, %d guests (%d before the crowd came, %d children)" % [_busy.rides.ids.size(), _busy.guests.ids.size(), before, kids])
	_park = _busy
	_d = AudioDirector.new()
	root.add_child(_d)
	if _music_level >= 0.0:
		_d.set_volume("music", _music_level)
	_d.show_park(_park)
	_rate = int(AudioServer.get_mix_rate())
	for key: String in BUSES:
		var idx: int = AudioServer.get_bus_index(BUSES[key])
		var cap: AudioEffectCapture = AudioEffectCapture.new()
		cap.buffer_length = 1.0
		AudioServer.add_bus_effect(idx, cap)
		_caps[key] = cap
	var waited: float = 0.0
	_last_us = Time.get_ticks_usec()
	while not _d.ready_to_play and waited < 90.0:
		await process_frame
		waited += _step()
	_say("Sounds ready after %.1f s (mix rate %d Hz, levels music %.2f effects %.2f crowd %.2f)" % [waited, _rate, _d.get_volume("music"), _d.get_volume("rides"), _d.get_volume("crowd")])
	if not _only_music:
		await _all_scenes()
	await _music_run()
	var f: FileAccess = FileAccess.open(_dir.path_join("record_report.txt"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(_notes) + "\n")
		f.close()
	_d.queue_free()
	quit(0)


## One frame of the harness: runs the park at normal speed, feeds the director, collects what the buses carried.
## Returns the seconds that passed.
func _step() -> float:
	var now: int = Time.get_ticks_usec()
	var dt: float = minf(float(now - _last_us) / 1000000.0, 0.1)
	_last_us = now
	_tick_debt += dt * 20.0
	while _tick_debt >= 1.0:
		_park.tick()
		_tick_debt -= 1.0
	var ev: Array[Dictionary] = _park.events.drain()
	_d.update_audio(ev, _focus, _zoom, dt)
	for key: String in _caps:
		var cap: AudioEffectCapture = _caps[key]
		var n: int = cap.get_frames_available()
		if n <= 0:
			continue
		var buf: PackedVector2Array = cap.get_buffer(n)
		var sum: float = 0.0
		for fr: Vector2 in buf:
			sum += (fr.x * fr.x + fr.y * fr.y) * 0.5
		_sums[key] = _sums.get(key, 0.0) + sum
		_counts[key] = _counts.get(key, 0) + n
		if key == "rides" or key == "crowd":
			var which: int = 0 if key == "rides" else 1
			_win_sum[which] += sum
			_win_n[which] += n
			if _win_n[which] >= _rate:
				_win_max[which] = maxf(_win_max[which], _win_sum[which] / float(_win_n[which]))
				_win_sum[which] = 0.0
				_win_n[which] = 0
		if key == "music":
			_mwin_sum += sum
			_mwin_n += n
			if _mwin_n >= int(0.4 * float(_rate)):
				_mwin.append(_mwin_sum / float(_mwin_n))
				_mwin_sum = 0.0
				_mwin_n = 0
		if key == "master":
			for fr: Vector2 in buf:
				_rec.append((fr.x + fr.y) * 0.5)
				_scene_peak = maxf(_scene_peak, maxf(absf(fr.x), absf(fr.y)))
	return dt


func _bus_gain(key: String) -> float:
	if key == "master":
		return 1.0
	return db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(BUSES[key])))


func _use(p: Park) -> void:
	_park = p
	_tick_debt = 0.0
	_d.show_park(p)


func _guest_centre() -> Vector3:
	var best: Vector3 = Vector3(32.0, 0.0, 32.0)
	var best_n: int = -1
	var pts: Array[Vector3] = []
	for id: int in _busy.guests.ids:
		var g: Guest = _busy.guests.guest(id)
		if g != null:
			pts.append(g.seg_b)
	for a: Vector3 in pts:
		var n: int = 0
		for b: Vector3 in pts:
			if absf(a.x - b.x) < 12.0 and absf(a.z - b.z) < 12.0:
				n += 1
		if n > best_n:
			best_n = n
			best = a
	return best


func _carousel() -> Ride:
	for id: int in _busy.rides.ids:
		var r: Ride = _busy.rides.ride(id)
		if r != null and r.def != null and r.def.id == "carousel":
			return r
	return null


## Runs one scene for seconds of real time. mode picks the park and where the camera is.
func _scene(label: String, seconds: float, mode: String, zoom: float, night: float) -> void:
	_d.night_override = night
	_zoom = zoom
	var coaster: Ride = null
	var spot: String = ""
	if mode.begins_with("looping_coaster:") or mode.begins_with("wooden_coaster:"):
		var bits: PackedStringArray = mode.split(":")
		spot = bits[1]
		mode = bits[0]
	if mode == "looping_coaster" or mode == "ride" or mode == "tunnel":
		_use(_steel_park)
		coaster = _steel
		mode = "looping_coaster" if spot != "" else mode
	elif mode == "wooden_coaster":
		_use(_wood_park)
		coaster = _wood
	else:
		_use(_busy)
	var top_speed: float = 0.0
	if mode == "carousel" and _carousel() != null:
		_focus = _d._flat_center(_carousel())
	elif mode == "crowd" or mode == "far" or mode == "show":
		_focus = _guest_centre()
	elif mode == "gate":
		_focus = Vector3(40.0, 0.0, 60.0)
	elif coaster != null and spot != "":
		_focus = (_spots[mode] as Dictionary)[spot]
	elif coaster != null:
		_focus = _d._flat_center(coaster)
	_sums.clear()
	_counts.clear()
	_mwin.clear()
	_win_max = [0.0, 0.0]
	_win_sum = [0.0, 0.0]
	_win_n = [0, 0]
	_scene_peak = 0.0
	var start_s: float = float(_rec.size() - _base) / float(_rate)
	var t: float = 0.0
	var next_burst: float = 1.0
	var effects: PackedStringArray = ["peony", "ring", "willow", "crackle", "comet", "palm", "strobe", "fountain"]
	var burst_i: int = 0
	if mode == "show":
		_d.preview_play("show_first_spark", 20.0)
	while t < seconds:
		await process_frame
		if coaster != null and coaster.track != null and not coaster.track.trains.is_empty():
			top_speed = maxf(top_speed, coaster.track.trains[0].speed)
			if mode == "ride" or mode == "tunnel":
				var tr: TrackTrain = coaster.track.trains[0]
				_d.set_ride_view(true, coaster.track.car_transform(0, 0).origin + Vector3(0, 1.5, 0), maxf(tr.speed, 8.0), coaster.id)
				if mode == "tunnel" and t > 4.0 and t < seconds - 3.0:
					_d._tunnel_goal = 1.0
				elif mode == "tunnel":
					_d._tunnel_goal = 0.0
		if coaster != null and coaster.track != null and coaster.state != Ride.State.TESTING and coaster.state != Ride.State.OPEN:
			_park.rides.start_test(_park, coaster, false)
		t += _step()
		if mode == "show" and t >= next_burst:
			var at: Vector3 = _focus + Vector3(30.0 + 6.0 * float(burst_i % 3), 0.0, -20.0)
			_d.preview_burst({"effect": effects[burst_i % effects.size()], "pos": at, "height_m": 35.0, "size": 14.0})
			burst_i += 1
			next_burst += 1.4
	if mode == "ride" or mode == "tunnel":
		_d.set_ride_view(false, Vector3.ZERO, 0.0, 0)
	if mode == "show":
		_d.preview_stop()
	var extra: String = ""
	if coaster != null:
		extra = " (train top speed %.1f m/s, ride state %d)" % [top_speed, coaster.state]
	_report(label + extra, start_s)


## The level of the music over the stretches where it plays (windows above -50 dB), in dB.
func _music_playing_db() -> float:
	var sum: float = 0.0
	var n: int = 0
	for w: float in _mwin:
		if w > 0.00001:
			sum += w
			n += 1
	if n == 0:
		return -120.0
	return _db(sqrt(sum / float(n)) * _bus_gain("music"))


func _report(label: String, start_s: float) -> void:
	var levels: Dictionary[String, float] = {}
	for key: String in BUSES:
		var n: int = maxi(_counts.get(key, 0), 1)
		levels[key] = sqrt(_sums.get(key, 0.0) / float(n)) * _bus_gain(key)
	var playing: float = _music_playing_db()
	var best_rides: float = _db(sqrt(_win_max[0]) * _bus_gain("rides"))
	var best_crowd: float = _db(sqrt(_win_max[1]) * _bus_gain("crowd"))
	_say("  %6.1f s  %-30s master %6.1f (peak %5.1f) | loudest second: rides %6.1f, crowd %6.1f | music %6.1f (while playing %6.1f) | rides %6.1f | crowd %6.1f | ui %6.1f" % [
		start_s, label, _db(levels["master"]), _db(_scene_peak), best_rides, best_crowd, _db(levels["music"]), playing, _db(levels["rides"]), _db(levels["crowd"]), _db(levels["ui"])])


func _all_scenes() -> void:
	_say("")
	_say("GAME RECORDING (rms in dB below full scale per scene; the file is walkthrough.wav)")
	var begin: int = _rec.size()
	_base = begin
	await _scene("start of a park, near the gate", 14.0, "gate", 40.0, 0.0)
	await _scene("near a carousel", 14.0, "carousel", 60.0, 0.0)
	await _scene("a crowd of 300, a square", 16.0, "crowd", 40.0, 0.0)
	await _scene("zoomed far out", 14.0, "far", 15.0, 0.0)
	await _scene("night", 14.0, "gate", 40.0, 1.0)
	for kind: String in ["looping_coaster", "wooden_coaster"]:
		for spot: String in ["lift", "top", "brake"]:
			await _scene("%s, camera at the %s" % [kind, spot], 30.0, "%s:%s" % [kind, spot], 30.0, 0.0)
	await _scene("ride camera, steel, open air", 25.0, "ride", 40.0, 0.0)
	await _scene("ride camera, tunnel (forced)", 14.0, "tunnel", 40.0, 0.0)
	await _scene("a short show (preview)", 20.0, "show", 40.0, 1.0)
	_d.night_override = -1.0
	var out: PackedFloat32Array = _rec.slice(begin)
	Synth.save_wav_file(out, _rate, _dir.path_join("walkthrough.wav"))
	_say("  whole recording: peak %.1f dB, rms %.1f dB" % [_db(Synth.peak(out)), _db(Synth.rms(out))])


## Three minutes of park music in the real game: a quiet day, a busy afternoon, far out, deep night. Pauses are
## shortened to a few seconds and each tune is cut after about 32 s with its own fade, so the file shows the variety.
func _music_run() -> void:
	_say("")
	_say("PARK MUSIC IN THE GAME (park_music.wav): tunes cut to about 32 s, pauses of a few seconds")
	_use(_busy)
	# Every tune is made first, so the pool is full and the scenes show the real choice.
	for id: String in Tunes.MUSIC_IDS:
		_d._need(id)
	var wait_s: float = 0.0
	while wait_s < 60.0:
		var have: int = 0
		for id: String in Tunes.MUSIC_IDS:
			if _d.sounds.has(id):
				have += 1
		if have == Tunes.MUSIC_IDS.size():
			break
		await process_frame
		wait_s += _step()
	var begin: int = _rec.size()
	_base = begin
	var plan: Array[Array] = [
		["quiet morning, camera near", 0.0, 40.0, "gate"],
		["quiet morning, camera near", 0.0, 40.0, "gate"],
		["busy afternoon, camera near", 0.0, 40.0, "crowd"],
		["busy afternoon, camera near", 0.0, 40.0, "crowd"],
		["camera far out", 0.0, 15.0, "far"],
		["deep night", 1.0, 40.0, "gate"],
	]
	for item: Array in plan:
		_d.night_override = float(item[1])
		_zoom = float(item[2])
		_focus = _guest_centre() if (item[3] == "crowd" or item[3] == "far") else Vector3(40.0, 0.0, 60.0)
		_d._music_wait = 2.0
		_win_max = [0.0, 0.0]
		_scene_peak = 0.0
		_sums.clear()
		_counts.clear()
		_mwin.clear()
		var start_s: float = float(_rec.size() - _base) / float(_rate)
		var t: float = 0.0
		var cut: bool = false
		var started: PackedStringArray = PackedStringArray()
		while t < 36.0:
			await process_frame
			t += _step()
			if not cut and _d._music.playing and _d._tune_dur > 0.0 and _d._tune_clock < 1.5:
				cut = true
				_d._tune_dur = minf(_d._tune_dur, _d._tune_clock + 31.0)
				var how: Dictionary = _d.last_variation
				started.append("%s (start %.0f s, pitch %.2f)" % [_d.last_tune, float(how.get("start", 0.0)), float(how.get("pitch", 1.0))])
			if cut and _d._tune_dur == 0.0 and _d._music.playing:
				_d._music.stop()
				cut = false
		_report("%s: %s" % [item[0], ", ".join(started)], start_s)
	_d.night_override = -1.0
	var out: PackedFloat32Array = _rec.slice(begin)
	Synth.save_wav_file(out, _rate, _dir.path_join("park_music.wav"))
	_say("  whole file: peak %.1f dB, rms %.1f dB" % [_db(Synth.peak(out)), _db(Synth.rms(out))])
