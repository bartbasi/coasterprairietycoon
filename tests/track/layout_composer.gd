# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Composes showpiece coaster layouts by a seeded random search. Next to
## layout_maker.gd, which makes ovals: this makes shapes. One engine start
## tries thousands of variants.
##
## A variant is a list of words for the maker (layout_maker.gd, free mode)
## with two more of its own:
##   "q:r", "q:l"   a quarter turn, the tightest that pushes gently enough at
##                  the speed (brakes first when none does)
##   "fh:N:P"       N hills of falling height, each P percent of the last
## The skeleton comes from the moments asked for (crossing, loops and so on).
## Every word is built at once, so a variant that collides, stalls, leaves the
## rows or the field fails at its first bad word and costs little. Only a
## variant that closes goes on to the test lap, which costs most.
## Survivors are scored and the best five are written to a file each time the
## list changes, so a stopped run loses nothing.
##
## Used by tools/capture/showpiece/compose.gd. Not part of the game.

const Maker: GDScript = preload("res://tests/track/layout_maker.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

const MAX_I: float = 8.6
const MAX_E: float = 9.5
const KEEP: int = 5
## Trim brakes take this much v squared off a straight (Maker.BRAKE_V2).
const BRAKE_V2: float = 40.0
## The rail at least this high (m over the platform) near the station's queue.
const QUEUE_RAIL: int = 4
const WARNINGS: PackedStringArray = ["Vertical forces", "Negative g", "Lateral forces", "Ride is too short", "Track is too short",
	"Nothing much happens", "Too intense", "Only daredevils", "Most guests", "Many guests"]

var type_id: String = "hyper_coaster"
var rows_max: int = 31
## What must occur: "crossing", "under_lift", "loop", "falling", "high_turn", "brakes".
var moments: PackedStringArray = PackedStringArray()
## The excitement to beat (the type's other designs).
var beat_e: float = 0.0
## Where the best five go: <out_dir>/compose_<type>.txt and ..._<k>.json.
var out_dir: String = ""
var seed_value: int = 1
## True: every turn leans where the type has leaning curves (the maker's
## "lean"), and each leaning curve adds LEAN_SCORE to a variant's score, up
## to LEAN_MOST of them.
var lean: bool = false
const LEAN_SCORE: float = 0.1
const LEAN_MOST: int = 10

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var lib: DefLibrary
var best: Array = []
var tried: int = 0
var closed: int = 0
var kept: int = 0
var reasons: Dictionary[String, int] = {}
var _seen: Dictionary[String, bool] = {}
var _elements: PackedStringArray = PackedStringArray()
var _lift_low: int = 30
var _lift_high: int = 44
var _started: int = 0
## The window a variant must stay in, in tiles (set by _skeleton).
var _x_lo: int = 0
var _x_hi: int = 47
var _y_lo: int = 0
var _y_hi: int = 30


func run(seconds: float) -> void:
	rng.seed = seed_value
	lib = Fx.library()
	var probe: RefCounted = Maker.new()
	if not probe.begin(type_id, lib):
		print("COMPOSER: cannot start a %s: %s" % [type_id, probe.error])
		return
	_profile(probe)
	_started = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - _started) / 1000.0 < seconds:
		_try(_skeleton())
	_save()
	print("COMPOSER %s: %d tried, %d closed, %d kept the rules, best %d saved" % [type_id, tried, closed, kept, best.size()])


## The elements and lift heights the type allows, from its track data.
func _profile(m: RefCounted) -> void:
	_elements = PackedStringArray()
	if m._has("vertical_loop"):
		_elements.append("loop")
	if m._has("corkscrew"):
		_elements.append("corkscrew")
	if m._has("inline_roll"):
		_elements.append("roll")
	var top: float = float(m.d.track.get("max_height", 40.0))
	# The station faces north on a field with 19 tiles ahead of it: a lift
	# above 38 m runs its top turn off the map.
	_lift_low = clampi(int(top * 0.4), 24, 32)
	_lift_high = 38


# Variants ----------------------------------------------------------------

func _skeleton() -> Array:
	_y_lo = 0
	_y_hi = rows_max + 8
	_x_lo = 1
	_x_hi = 46
	var h: String = "r" if rng.randf() < 0.5 else "l"
	var o: String = "l" if h == "r" else "r"
	var lift: int = rng.randi_range(_lift_low, _lift_high)
	var w: Array = ["free", "e:%d" % _x_hi, "side:12", "left" if h == "l" else "right", "lift:%d" % lift, "q:" + h]
	if lean:
		w.insert(1, "lean")
	w.append("dn:%d" % rng.randi_range(45, 100))
	var wants_cross: bool = moments.has("crossing") or moments.has("under_lift")
	var kind: int = rng.randi_range(1, 3) if wants_cross else rng.randi_range(0, 2)
	if kind == 0:
		# A switchback: U-turns between legs.
		w.append_array(_stretch(2))
		for k: int in rng.randi_range(1, 3):
			w.append("turn")
			w.append_array(_stretch(2))
	elif kind == 1:
		# In and round the lift: the way back passes under it.
		w.append_array(_stretch(2))
		w.append("q:" + h)
		w.append_array(_stretch(2))
		w.append("q:" + h)
		w.append_array(_stretch(2))
		w.append("q:" + o)
		w.append_array(_stretch(1))
		w.append("q:" + o)
	else:
		# Back along the lift, round and back across under both legs.
		w.append("turn")
		w.append_array(_stretch(2))
		w.append("q:" + o)
		w.append_array(_stretch(2))
		w.append("q:" + o)
		w.append_array(_stretch(2))
		w.append("q:" + o)
		w.append_array(_stretch(1))
		w.append("q:" + o)
	# Brakes before the closing route, so the train meets the station slowly.
	w.append("trims:%d" % rng.randi_range(8, 14))
	return w


## A run of track between turns: hills of falling height, an element, a
## straight, in a random order.
func _stretch(n: int) -> Array:
	var out: Array = []
	for k: int in rng.randi_range(1, n):
		var roll: float = rng.randf()
		if not _elements.is_empty() and roll < 0.45:
			out.append(_elements[rng.randi() % _elements.size()])
		elif roll < 0.9:
			out.append("fh:%d:%d" % [rng.randi_range(1, 3), rng.randi_range(55, 85)])
		else:
			out.append("straight:%d" % rng.randi_range(1, 3))
	return out


# Building ----------------------------------------------------------------

func _fail(why: String) -> void:
	reasons[why] = reasons.get(why, 0) + 1


## Builds a variant word by word. False with the reason counted when a word
## fails or the track leaves the rows.
func _build(m: RefCounted, words: Array) -> bool:
	var lo: int = Maker.AT.y - 5
	var hi: int = Maker.AT.y + 1
	for item: Variant in words:
		var word: String = str(item)
		if not _word(m, word):
			_fail("word %s: %s" % [word.get_slice(":", 0), str(m.error).left(110)])
			return false
		var at: Vector2i = m._end()["tile"]
		lo = mini(lo, at.y)
		hi = maxi(hi, at.y)
		if word.begins_with("lift:"):
			_y_lo = maxi(0, at.y - 4)
			_y_hi = _y_lo + rows_max - 1
		if at.y < _y_lo or at.y > _y_hi or at.x < _x_lo or at.x > _x_hi:
			_fail("left the window after %s (%s)" % [word.get_slice(":", 0), "north" if at.y < _y_lo else ("south" if at.y > _y_hi else ("west" if at.x < _x_lo else "east"))])
			return false
		if hi - lo + 1 > rows_max:
			_fail("rows (while building)")
			return false
	if not m._close():
		_fail("closing: " + str(m.error).left(40))
		return false
	return true


func _word(m: RefCounted, word: String) -> bool:
	if word.begins_with("q:"):
		return _quarter(m, word.get_slice(":", 1))
	if word.begins_with("dn:"):
		return _down(m, int(word.get_slice(":", 1)))
	if word.begins_with("fh:"):
		return _hills(m, int(word.get_slice(":", 1)), int(word.get_slice(":", 2)))
	var kind: String = word.get_slice(":", 0)
	var room: int = _room(m)
	if kind == "loop" or kind == "corkscrew" or kind == "roll" or kind == "sbend":
		return room < 16 or m.step(word)
	if kind == "straight":
		return m.step("straight:%d" % clampi(int(word.get_slice(":", 1)), 1, maxi(1, room - 8)))
	return m.step(word)


## Tiles from the end of the track to the window edge, straight ahead.
func _room(m: RefCounted) -> int:
	var e: Dictionary = m._end()
	var t: Vector2i = e["tile"]
	match int(e["dir"]):
		0:
			return t.y - _y_lo + 1
		1:
			return _x_hi - t.x + 1
		2:
			return _y_hi - t.y + 1
	return t.x - _x_lo + 1


## A quarter turn: of the ones gentle enough at the speed, one of the
## tightest; else the best one with brakes before it.
func _quarter(m: RefCounted, hand: String) -> bool:
	var v: float = m._speed()
	var fits: Array = []
	var slower: Array = []
	for option: Array in m._turn_order(hand, v):
		var one: Array = option.duplicate()
		# One of the two curves goes: the first piece that turns.
		for i: int in one.size():
			if TrackCatalog.piece(str(one[i])).turn != 0:
				one.remove_at(i)
				break
		if m._ok_turn(one, v, m.side_limit, m._swings()):
			fits.append(one)
		else:
			slower.append([m._fastest(one, m.side_limit, m._swings()), one])
	fits.sort_custom(func(a: Array, b: Array) -> bool: return m._length(a) < m._length(b))
	var order: Array = []
	if not fits.is_empty():
		var first: int = 0 if rng.randf() < 0.6 else rng.randi() % fits.size()
		order.append(fits[first])
		order.append_array(fits)
	var last: String = ""
	for one: Array in order:
		if m.put(one):
			return true
		last = str(m.error)
	slower.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for item: Array in slower:
		var top: float = item[0]
		if top < 2.0:
			continue
		var trims: Array = Fx.times("straight:brake:%d" % int(top * 10.0), ceili((v * v - top * top) / BRAKE_V2))
		if m.put(trims):
			if m.put(item[1]):
				return true
			m._undo(trims.size())
	m.error = "no quarter turn at %.1f m/s: %d fit, %d slow, last %s" % [v, fits.size(), slower.size(), last]
	return false


## Down P percent of the height above the platform, the most that fits the
## room ahead with 10 tiles to spare for what comes next.
func _down(m: RefCounted, pct: int) -> bool:
	var high: int = m._z() - m.base
	var h: int = high * pct / 100
	while h >= 5:
		if m._length(m._down(h)) <= _room(m) - 10:
			return m.step("down:%d" % h) if h < high else m.step("drop")
		h -= 3
	m.error = "no room for a drop"
	return false


## Up to n hills, each P percent of the last one's height, the first about
## 70 to 95 percent of the highest the train crests. Fewer is fine.
func _hills(m: RefCounted, n: int, pct: int) -> bool:
	var crest: float = m.crest_long if m._has("long_slope") and TrackBuilder.size_allowed(m.d, "large") else m.crest_plain
	var prev: int = 1000
	for k: int in n:
		var top: int = m._hill_top(crest)
		var h: int = mini(top, prev * pct / 100) if k > 0 else int(float(top) * rng.randf_range(0.7, 0.95))
		# A short crest is held to 15 m/s, a long one to 20 (the builders' rule):
		# lower hills are no use at a speed that would crest faster.
		var v: float = m._speed()
		var cap: float = 20.0 if crest == m.crest_long and m._has("long_slope") else 15.0
		var least: int = ceili((v * v - cap * cap) / (2.0 * TrackRide.GRAVITY))
		if least > top:
			break
		h = maxi(h, least)
		var done: bool = false
		while h >= maxi(5, least):
			var ids: Array = m._hill_ids(h)
			if m._length(ids) <= _room(m) - 8 and m._crest(ids, crest):
				done = true
				break
			h -= 3
		if not done:
			break
		prev = h
	return true


# Judging -----------------------------------------------------------------

func _try(words: Array) -> void:
	tried += 1
	var sig: String = " ".join(PackedStringArray(words))
	if _seen.has(sig):
		_fail("repeat")
		return
	_seen[sig] = true
	var m: RefCounted = Maker.new()
	if not m.begin(type_id, lib):
		_fail("begin")
		return
	if not _build(m, words):
		return
	closed += 1
	if not m.gates():
		_fail("gates")
		return
	m.test()
	var r: Ride = m.r
	if r.track.measurements == null or r.test_fail != "":
		_fail("test: " + str(r.test_fail).left(30))
		return
	var design: Dictionary = m.design("composed", "Composed")
	if design.is_empty():
		_fail("design: " + str(m.error).left(30))
		return
	var box: Array = design.get("box", [0, 0, 0, 0])
	var deep: int = int(box[3]) - int(box[1]) + 1
	var wide: int = int(box[2]) - int(box[0]) + 1
	var e: float = r.excitement / 100.0
	var i: float = r.intensity / 100.0
	if deep > rows_max:
		_fail("rows")
		return
	if i > MAX_I or e > MAX_E:
		_fail("rating over")
		return
	if e <= beat_e:
		_fail("excitement low")
		return
	if r.track.bottom() - float(Maker.Z) < -0.01:
		_fail("below the platform")
		return
	for line: String in r.why:
		for w: String in WARNINGS:
			if line.begins_with(w):
				_fail("warning: " + w)
				return
	var f: Dictionary = _features(r.track, wide, deep)
	if int(f["queue_low"]) > 0:
		_fail("rail low near the station")
		return
	for need: String in moments:
		if not _has_moment(need, f, r.track):
			_fail("missing " + need)
			return
	kept += 1
	var score: float = e + 0.6 * minf(float(f["crossings"]), 3.0) + 0.3 * minf(float(f["hills"]), 6.0) + 0.2 * minf(float(f["falling"]), 4.0) \
		+ 3.0 * float(f["fill"]) - 0.4 * float(maxi(0, int(f["flat"]) - 5)) - 0.3 * float(f["wasted"])
	if lean:
		score += LEAN_SCORE * float(mini(int(f["leaning"]), LEAN_MOST))
	var entry: Dictionary = {"score": score, "e": e, "i": i, "n": r.nausea / 100.0, "rows": deep, "wide": wide,
		"cost": float(design.get("cost", 0)) / 100.0, "features": f, "words": sig, "design": design}
	_offer(entry)


func _has_moment(need: String, f: Dictionary, t: TrackRide) -> bool:
	match need:
		"crossing":
			return int(f["crossings"]) >= 1
		"under_lift":
			return int(f["under_lift"]) >= 1
		"loop":
			return t.measurements.inversions >= 1
		"falling":
			return int(f["falling"]) >= 2
		"high_turn":
			return int(f["high_turns"]) >= 1
		"brakes":
			return int(f["brakes"]) >= 1
	return true


## What the track holds, from its pieces alone.
func _features(t: TrackRide, wide: int, deep: int) -> Dictionary:
	var segs: Array = t.segments
	var tiles: Dictionary[int, Array] = {}
	var flat: int = 0
	var run: int = 0
	var brakes: int = 0
	var wasted: int = 0
	var queue_low: int = 0
	var high_turns: int = 0
	var leaning: int = 0
	var top_rel: float = t.top() - float(Maker.Z)
	var zs: Array = []
	var since_brake: int = 99
	for k: int in segs.size():
		var s: TrackSegment = segs[k]
		for b: Array in s.boxes:
			var key: int = (int(b[0]) + 100) * 1000 + int(b[1]) + 100
			if not tiles.has(key):
				tiles[key] = []
			(tiles[key] as Array).append([maxi(0, int(b[2])), int(b[3]), k, s.flags])
			if k > 0:
				var dx: int = int(b[0]) - Maker.AT.x
				var dy: int = int(b[1]) - Maker.AT.y
				if dx >= -15 and dx <= -1 and dy >= -6 and dy <= 1 and int(b[4]) - Maker.Z < QUEUE_RAIL:
					queue_low += 1
		zs.append(s.z_in)
		zs.append(s.z_out)
		if k == 0:
			continue
		var p: TrackPiece = TrackCatalog.piece(s.piece)
		if p != null and p.family == "lean_curve":
			leaning += 1
		if s.flags & TrackSegment.FLAG_BRAKE != 0:
			brakes += 1
			since_brake = 0
		else:
			since_brake += 1
		if since_brake <= 2 and since_brake > 0 and s.slope_out < 0:
			wasted += 1
		if p != null and p.turn != 0 and float(s.z_in - Maker.Z) >= 0.4 * top_rel and top_rel >= 15.0:
			high_turns += 1
		if s.origin != TrackSegment.ORIGIN_CLOSE and s.slope_in == 0 and s.slope_out == 0 and s.z_in == s.z_out:
			run += 1
			flat = maxi(flat, run)
		else:
			run = 0
	var crossings: int = 0
	var under_lift: int = 0
	var pairs: Dictionary[int, bool] = {}
	for key: int in tiles:
		var list: Array = tiles[key]
		for a: int in list.size():
			for c: int in range(a + 1, list.size()):
				var x: Array = list[a]
				var y: Array = list[c]
				if absi(int(x[2]) - int(y[2])) <= 2:
					continue
				if int(x[1]) <= int(y[0]) or int(y[1]) <= int(x[0]):
					var pk: int = int(x[2]) * 4096 + int(y[2])
					if pairs.has(pk):
						continue
					pairs[pk] = true
					crossings += 1
					var upper: Array = x if int(x[0]) >= int(y[1]) else y
					if int(upper[3]) & TrackSegment.FLAG_LIFT != 0:
						under_lift += 1
	# Peaks of the rail height, each higher than its neighbouring valleys by 5 m.
	var keep: Array = []
	for z: Variant in zs:
		if keep.is_empty() or int(keep[-1]) != int(z):
			keep.append(int(z))
	var peaks: Array = []
	for k: int in range(1, keep.size() - 1):
		if int(keep[k]) > int(keep[k - 1]) and int(keep[k]) > int(keep[k + 1]):
			var lo_a: int = int(keep[k])
			for j: int in range(k - 1, -1, -1):
				lo_a = mini(lo_a, int(keep[j]))
				if int(keep[j]) > int(keep[k]):
					break
			var lo_b: int = int(keep[k])
			for j: int in range(k + 1, keep.size()):
				lo_b = mini(lo_b, int(keep[j]))
				if int(keep[j]) > int(keep[k]):
					break
			if int(keep[k]) - maxi(lo_a, lo_b) >= 5:
				peaks.append(int(keep[k]))
	var falling: int = 0
	for k: int in range(2, peaks.size()):
		if int(peaks[k]) <= int(peaks[k - 1]):
			falling += 1
	return {"crossings": crossings, "under_lift": under_lift, "hills": maxi(0, peaks.size() - 1), "falling": falling,
		"flat": flat, "brakes": brakes, "wasted": wasted, "queue_low": queue_low, "high_turns": high_turns, "leaning": leaning,
		"fill": float(tiles.size()) / float(maxi(1, wide * deep)), "peaks": peaks}


# The best five -------------------------------------------------------------

func _offer(entry: Dictionary) -> void:
	for old: Dictionary in best:
		if absf(float(old["e"]) - float(entry["e"])) < 0.005 and absf(float(old["i"]) - float(entry["i"])) < 0.005 and absf(float(old["cost"]) - float(entry["cost"])) < 1.0:
			return
	if best.size() >= KEEP and float(entry["score"]) <= float((best[-1] as Dictionary)["score"]):
		return
	best.append(entry)
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	if best.size() > KEEP:
		best.resize(KEEP)
	_save()


func _save() -> void:
	if out_dir == "":
		return
	var lines: PackedStringArray = PackedStringArray()
	lines.append("%s: %d tried, %d closed, %d kept, %.0f s" % [type_id, tried, closed, kept, float(Time.get_ticks_msec() - _started) / 1000.0])
	for k: int in best.size():
		var b: Dictionary = best[k]
		var f: Dictionary = b["features"]
		lines.append("#%d score %.2f E %.2f I %.2f N %.2f, %d wide, %d deep, $%.0f, crossings %d (under lift %d), hills %d (falling %d), flat run %d, fill %.2f, peaks %s" % [
			k + 1, b["score"], b["e"], b["i"], b["n"], b["wide"], b["rows"], b["cost"], f["crossings"], f["under_lift"], f["hills"], f["falling"], f["flat"], f["fill"], str(f["peaks"])])
		lines.append("   " + str(b["words"]))
		var file: FileAccess = FileAccess.open("%s/compose_%s_%d.json" % [out_dir, type_id, k + 1], FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(b["design"], "\t"))
			file.close()
	var keys: Array = reasons.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return reasons[a] > reasons[b])
	for k: int in mini(30, keys.size()):
		lines.append("  failed x%d: %s" % [reasons[keys[k]], keys[k]])
	var out: FileAccess = FileAccess.open("%s/compose_%s.txt" % [out_dir, type_id], FileAccess.WRITE)
	if out != null:
		out.store_string("\n".join(lines) + "\n")
		out.close()
