# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test: the station's first spot, as the track tool offers it by
## itself (TrackTool._station_spot_near), in each of the 20 campaign parks as
## they open. The view's middle stands at every STEP-th tile of the park's own
## land, and the screen's long axis runs each of the four ways. The coaster
## is the first type in id order that the park has open on day one and that
## closes (a chain, a station, no shuttle or line). For each: is the spot one
## the ghost warns about (TrackCloser.station_walled), with the old pick
## (_spot_tries 0) and with the tool's (SPOT_TRIES, SPOT_LOOKS); how far the
## tool moved it; how long the old pick took (OLD), the tool's whole search
## (WHOLE), and the tool's after the first spot that warned (_spot_extra_us,
## EXTRA): the ghost's own asking about the first spot it makes anyway. For a
## warned old pick it also counts how many more spots, nearest first, up to
## RANK_MAX, it takes to find one that is free.
## Run from the repo root, one engine at a time:
##   BATCH_OFF=1 bash scripts/cpu.sh 2400 --headless --path . --script res://tests/track/first_spot_eval.gd
## PARKS=id,id picks the parks, STEP=n the spacing (8). REPEAT=n times the
## tool's whole search n times at each spot and keeps the least. NORANK=1
## leaves out the count of more spots, which takes most of the time (all 20
## parks: about 25 minutes with it, so give cpu.sh 2400 seconds).
## COMBOS=2x6,1x6 also tries those tries and looks in place of SPOT_TRIES and
## SPOT_LOOKS.
## What it gave on 2026-12-30 (tries 2, looks 6, PC):
##   STEP=16 NORANK=1: 1716 spots fit; warned before 395 (23.0 %), after
##   246 (14.3 %); 149 moved, 1.4 tiles on average. After the first warned
##   spot the search took 0 ms in the middle over all spots, and where the
##   first spot warned 2.8 ms (7.2 ms p90, 13.8 ms at most). The old search
##   itself took 27 ms in the middle, 282 ms p90, 792 ms at most.
##   STEP=8 with no look limit (tries 2): 6134 spots fit, warned before 1261
##   (20.6 %), after 489 (8.0 %); a free spot after 1 more: 437, 2: 335, 3:
##   108, 4 to 10: 260, 11 to 30: 116, none in 30: 5.
##   Later the same day, with the search reading notes it makes first
##   (TrackTool._spot_note), STEP=16 NORANK=1 REPEAT=3: the same counts, and
##   a copy of the old search found the same spot, heading and line at all
##   1740 view middles. The search for the first spot that fits took 5.0 ms
##   in the middle, 13.1 ms at most. The whole search with its judging, the
##   least of three runs: 5.9 ms in the middle, 11.2 ms p99, 13.9 ms at
##   most. Single runs reached 45 ms while other programs ran on the PC.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const RANK_MAX: int = 30


func _init() -> void:
	var lib: DefLibrary = Fx.library()
	var step: int = int(OS.get_environment("STEP")) if OS.get_environment("STEP") != "" else 8
	var tries: int = TrackTool.SPOT_TRIES
	var looks: int = TrackTool.SPOT_LOOKS
	var rank: bool = OS.get_environment("NORANK") == ""
	var repeat: int = maxi(1, int(OS.get_environment("REPEAT")))
	# Each other way to try: [tries, looks, warned after, extra us all, extra us where warned].
	var combos: Array = []
	for text: String in OS.get_environment("COMBOS").split(",", false):
		var all_us: Array[int] = []
		var warned_us: Array[int] = []
		combos.append([int(text.get_slice("x", 0)), int(text.get_slice("x", 1)), 0, all_us, warned_us])
	var ids: Array[String] = []
	if OS.get_environment("PARKS") != "":
		for id: String in OS.get_environment("PARKS").split(","):
			ids.append(id)
	else:
		var all: PackedStringArray = PackedStringArray(lib.scenarios.keys())
		all.sort()
		for id: String in all:
			if UiCampaignBook.number_of(id) > 0:
				ids.append(id)
		ids.sort_custom(func(a: String, b: String) -> bool: return UiCampaignBook.number_of(a) < UiCampaignBook.number_of(b))
	var sum: Dictionary = _blank()
	var extra_all: Array[int] = []
	var old_all: Array[int] = []
	var whole_all: Array[int] = []
	var extra_warned: Array[int] = []
	# The first station_walled of a run is slow while the engine warms up.
	var warm: Park = Fx.park()
	TrackCloser.station_walled(warm, TrackArea.track_start("junior_coaster", 30, 30, 0, 0, 6))
	for id: String in ids:
		var p: Park = Park.new(lib, 1)
		p.scenario.start(p, lib.scenario(id))
		var type: String = _type(lib, p)
		if type.is_empty():
			print("PARK %s: no coaster that closes open on day one" % id)
			continue
		var rig: Variant = Rig.new(p)
		rig.host.start_track(type)
		var track: TrackTool = rig.host.track
		var n: Dictionary = _blank()
		@warning_ignore("integer_division")
		for y: int in range(step / 2, p.world.height, step):
			@warning_ignore("integer_division")
			for x: int in range(step / 2, p.world.width, step):
				var c: Vector2i = Vector2i(x, y)
				if not p.world.is_owned(c):
					continue
				for d: int in 4:
					n["asked"] += 1
					# The old pick, and the ghost's check of it.
					track._spot_tries = 0
					track._station_dir = d
					var t0: int = Time.get_ticks_usec()
					track._station_spot_near(c)
					var old_us: int = Time.get_ticks_usec() - t0
					old_all.append(old_us)
					if not track._station_fits():
						n["none"] += 1
						continue
					n["fit"] += 1
					var old_spot: Vector2i = track._station_center
					var old_dir: int = track._station_dir
					t0 = Time.get_ticks_usec()
					var old_said: Dictionary = TrackCloser.station_walled(p, track._station_command())
					var ghost_us: int = Time.get_ticks_usec() - t0
					# The tool's pick.
					for combo: Array in combos:
						track._spot_tries = int(combo[0])
						track._spot_looks = int(combo[1])
						track._station_dir = d
						t0 = Time.get_ticks_usec()
						track._station_spot_near(c)
						var us: int = track._spot_extra_us
						if not track._walled_text.is_empty():
							combo[2] += 1
						combo[3].append(us)
						if not old_said.is_empty():
							combo[4].append(us)
					# The least of REPEAT runs: other programs on the PC slow some.
					var least: int = 1 << 40
					for k: int in repeat:
						track._spot_tries = tries
						track._spot_looks = looks
						track._station_dir = d
						t0 = Time.get_ticks_usec()
						track._station_spot_near(c)
						least = mini(least, Time.get_ticks_usec() - t0)
					whole_all.append(least)
					var new_said: Dictionary = TrackCloser.station_walled(p, track._station_command())
					var line: String = "" if new_said.is_empty() else TrackTool.walled_words(str(new_said["end"]), str(new_said["by"]), true)
					if track._walled_text != line or track._walled_key != track._walled_key_of(track._station_command()):
						n["kept_wrong"] += 1
					var extra: int = track._spot_extra_us
					extra_all.append(extra)
					if not old_said.is_empty():
						n["warned_before"] += 1
						extra_warned.append(extra)
					if not new_said.is_empty():
						n["warned_after"] += 1
					if track._station_center != old_spot or track._station_dir != old_dir:
						n["moved"] += 1
						n["moved_tiles"] += maxi(absi(track._station_center.x - old_spot.x), absi(track._station_center.y - old_spot.y))
						if old_dir != track._station_dir:
							n["turned"] += 1
					if rank and not old_said.is_empty():
						# How many more spots it takes to find a free one.
						track._spot_tries = RANK_MAX
						track._spot_looks = 1000000
						track._station_dir = d
						track._station_spot_near(c)
						var key: String = "rank_none"
						if track._walled_text.is_empty():
							var k: int = track._spot_judged - 1
							key = "rank_%d" % k if k <= 3 else ("rank_4_10" if k <= 10 else "rank_11_30")
						n[key] += 1
		print("PARK %s %s: %s" % [id, type, _words(n)])
		for k: String in sum.keys():
			sum[k] += n[k]
		rig.free_all()
	print("TOTAL tries %d looks %d step %d: %s" % [tries, looks, step, _words(sum)])
	print("OLD ms, the search for the first spot that fits: %s" % _spread(old_all))
	print("WHOLE ms, the tool's search with its judging, in one frame, least of %d: %s" % [repeat, _spread(whole_all)])
	print("EXTRA ms after the first spot that warned, all spots: %s" % _spread(extra_all))
	print("EXTRA ms where the old pick warned: %s" % _spread(extra_warned))
	for combo: Array in combos:
		print("COMBO tries %d looks %d: warned after %d (%.1f%%); EXTRA ms all spots: %s; where the old pick warned: %s" % [combo[0], combo[1], combo[2],
			100.0 * float(combo[2]) / maxf(1.0, float(sum["fit"])), _spread(combo[3]), _spread(combo[4])])
	quit()


static func _blank() -> Dictionary:
	var out: Dictionary = {}
	for k: String in ["asked", "none", "fit", "warned_before", "warned_after", "moved", "turned", "moved_tiles", "kept_wrong",
			"rank_1", "rank_2", "rank_3", "rank_4_10", "rank_11_30", "rank_none"]:
		out[k] = 0
	return out


static func _words(n: Dictionary) -> String:
	var fit: float = maxf(1.0, float(n["fit"]))
	return "%d asked, %d fit; warned before %d (%.1f%%), after %d (%.1f%%); moved %d (%d turned, mean %.1f tiles); free spot after 1: %d, 2: %d, 3: %d, 4 to 10: %d, 11 to 30: %d, none in %d: %d; line kept wrong %d" % [
		n["asked"], n["fit"], n["warned_before"], 100.0 * float(n["warned_before"]) / fit, n["warned_after"], 100.0 * float(n["warned_after"]) / fit,
		n["moved"], n["turned"], float(n["moved_tiles"]) / maxf(1.0, float(n["moved"])),
		n["rank_1"], n["rank_2"], n["rank_3"], n["rank_4_10"], n["rank_11_30"], RANK_MAX, n["rank_none"], n["kept_wrong"]]


static func _spread(us: Array[int]) -> String:
	if us.is_empty():
		return "none"
	var s: Array[int] = us.duplicate()
	s.sort()
	return "%d spots, median %.2f, p90 %.2f, p99 %.2f, max %.2f" % [s.size(), float(s[s.size() / 2]) / 1000.0, float(s[int(s.size() * 0.9)]) / 1000.0,
		float(s[mini(s.size() - 1, int(s.size() * 0.99))]) / 1000.0, float(s[s.size() - 1]) / 1000.0]


## The first coaster in id order open on day one that closes.
static func _type(lib: DefLibrary, p: Park) -> String:
	var ids: PackedStringArray = PackedStringArray(lib.rides.keys())
	ids.sort()
	for id: String in ids:
		var def: RideDef = lib.rides[id]
		if def.kind != "tracked" or def.category != "coaster" or def.track.has("modes") or def.track.get("line", false) == true:
			continue
		var fam: Array = def.track.get("families", [])
		if not fam.has("station") or not fam.has("chain_lift"):
			continue
		if RideArea.is_available(p, id):
			return id
	return ""
