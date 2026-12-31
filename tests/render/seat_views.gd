# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/render/ride_tour.gd"
## The view from every seat of flat rides. For each ride it poses the run at
## MOMENTS and, from every seat's eye (as the ride camera puts it), casts
## short rays against the ride's own meshes:
##   FACE    something within FACE_M straight ahead of the eye
##   INSIDE  the eye shut in: at least 5 of 6 short rays round it hit
## A seat flagged at more than a third of the moments counts as a bad seat;
## a bad seat between good neighbors is "worse than its neighbor". Prints
## SEAT lines. With shots=1 (needs a window) it also rides the camera's own
## seat by day at SHOT_AT shares of the run, three to a row, one row a
## ride, in seatcam_<name>.png. first=1: the first seat only. light=night
## (or sunset): at that time of day. reduce=1: with reduce motion on.
## keep=1: keeps the single full size shots next to the sheet.
##   bash scripts/cpu.sh 115 --path . -s res://tests/render/seat_views.gd -- ids=a,b
##   bash scripts/gpu.sh 240 --path . --resolution 1280x800 -s res://tests/render/seat_views.gd -- ids=a,b shots=1 name=pack_a out=<folder>

const FACE_M: float = 0.6
const AROUND_M: float = 0.3
const MOMENTS: int = 12
## Off the 30 s steps of a two minute run, so rides that repeat on them show
## different poses.
const SHOT_AT: PackedFloat32Array = [0.23, 0.51, 0.79]
const SETTLE_S: float = 4.0
const PARK_AT: PackedFloat32Array = [0.3, 0.4, 0.5, 0.6, 0.7, 0.8]
const SHEET_CELL3: Vector2i = Vector2i(480, 300)

var _hulls: Array[_Hull] = []
var _bad_total: int = 0


func _run() -> void:
	var lib: DefLibrary = Fx.library()
	for def_id: String in lib.rides.keys():
		(lib.rides[def_id] as RideDef).breakdowns = PackedStringArray()
	var ids: PackedStringArray = str(args.get("ids", "")).split(",", false)
	var name: String = str(args.get("name", "seats"))
	var all_shots: PackedStringArray = PackedStringArray()
	for def_id: String in ids:
		park = Fx.park(MAP, BASE)
		ride = _place_flat(def_id)
		_posed_ride = -1
		if ride == null:
			print("SEAT %s: does not place" % def_id)
			continue
		tag = def_id
		shots.clear()
		await _open_view()
		if args.has("park"):
			await _park_shots()
			all_shots.append_array(shots)
			continue
		if args.has("picks"):
			if LOOK_OUT.has(ride.def.model) and not args.has("look_out"):
				print("PICKKEEP %s: looks out over the park, rows kept" % def_id)
			else:
				_picks(def_id)
			_drop_bodies()
			continue
		await _probe(def_id)
		if args.has("shots"):
			await _ride_shots(def_id)
			all_shots.append_array(shots)
		_drop_bodies()
	if args.has("shots") or args.has("park"):
		_sheet3(all_shots, name)
	print("SEAT done: %d bad seats" % _bad_total)
	quit(0)


func _cycle() -> int:
	return int(ride.def.cycle_s) * SimClock.TICKS_PER_SECOND if ride.def != null else 2000


func _seat_all() -> int:
	var seats: int = view.rides.seat_transforms(ride.id).size()
	if ride.riders.size() < seats:
		ride.riders.resize(seats)
	for i: int in mini(seats, park.guests.ids.size()):
		ride.riders[i] = park.guests.ids[i]
	return seats


## Poses the run at share p of the cycle.
var _posed_ride: int = -1
var _posed_rel: int = 0


func _pose_at(p: float, cycle: int) -> void:
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = park.clock.tick - int(p * float(cycle))
	ride.phase_end = ride.phase_start + cycle
	park.tick()
	ride.phase = Ride.Phase.RUNNING
	_replay_to(park.clock.tick - ride.phase_start)
	view.update_view(0.0, park.events.drain(), 1.0 / 60.0)


## Spin parts add up their turn frame by frame: turn them from the start of
## the run (at rest) to rel ticks in, frame by frame as the game draws them
## (60 a second, part of the way to the next tick between ticks), so they
## stand where a run has them at that moment and not where the last frame
## left them. Bigger steps are not the same: some spins change speed fast.
## A later moment of the same ride carries on from the last one.
func _replay_to(rel: int) -> void:
	var v: Variant = view.rides._rides.get(ride.id)
	if v == null:
		return
	if ride.id != _posed_ride or rel < _posed_rel:
		v.angles.fill(0.0)
		_posed_ride = ride.id
		_posed_rel = 0
	var per_tick: int = maxi(1, roundi(60.0 / float(SimClock.TICKS_PER_SECOND)))
	while _posed_rel < rel:
		var k: int = ride.phase_start + _posed_rel
		for f: int in per_tick:
			var fr: float = float(f) / float(per_tick)
			view.rides._animate(v, ride, k, fr, (float(k) + fr) / float(SimClock.TICKS_PER_SECOND), 1.0 / 60.0)
		_posed_rel += 1


## One mesh of the ride for the rays: its triangles in its own space, in a
## grid of CELL_M cells, and the node that places it.
class _Hull:
	var mi: MeshInstance3D
	var faces: PackedVector3Array
	var grid: Dictionary[Vector3i, PackedInt32Array] = {}
	var inv: Transform3D
	## The faces' box in the mesh's own space: rays are cut to it first.
	var box: AABB


const CELL_M: float = 1.0


func _make_bodies() -> void:
	var v: Variant = view.rides._rides.get(ride.id)
	if v == null:
		return
	var mis: Array[MeshInstance3D] = []
	if v.base_mi != null:
		mis.append(v.base_mi)
	for mi: MeshInstance3D in v.part_mis:
		if mi != null:
			mis.append(mi)
	for mi: MeshInstance3D in v.extra_mis:
		if mi != null:
			mis.append(mi)
	for mi: MeshInstance3D in mis:
		if mi.mesh == null:
			continue
		var h: _Hull = _Hull.new()
		h.mi = mi
		h.faces = mi.mesh.get_faces()
		h.box = mi.mesh.get_aabb().grow(0.05)
		for t: int in range(0, h.faces.size() - 2, 3):
			var lo: Vector3 = h.faces[t].min(h.faces[t + 1]).min(h.faces[t + 2])
			var hi: Vector3 = h.faces[t].max(h.faces[t + 1]).max(h.faces[t + 2])
			var c0: Vector3i = Vector3i((lo / CELL_M).floor())
			var c1: Vector3i = Vector3i((hi / CELL_M).floor())
			if (c1 - c0).x * (c1 - c0).y * (c1 - c0).z > 512:
				continue
			for x: int in range(c0.x, c1.x + 1):
				for y: int in range(c0.y, c1.y + 1):
					for z: int in range(c0.z, c1.z + 1):
						var k: Vector3i = Vector3i(x, y, z)
						if not h.grid.has(k):
							h.grid[k] = PackedInt32Array()
						h.grid[k].append(t)
		_hulls.append(h)
		if args.has("debug"):
			print("SEAT hull %s faces %d cells %d" % [mi.name, h.faces.size() / 3, h.grid.size()])


func _place_bodies() -> void:
	for h: _Hull in _hulls:
		h.inv = h.mi.global_transform.affine_inverse()


func _drop_bodies() -> void:
	_hulls.clear()


## True when the segment from a to b (world space) meets a triangle.
func _hits(a: Vector3, b: Vector3) -> bool:
	for h: _Hull in _hulls:
		var la: Vector3 = h.inv * a
		var lb: Vector3 = h.inv * b
		# Only the part of the segment inside the hull's box is walked.
		var cut: Vector2 = _clip(la, lb, h.box)
		if cut.x > cut.y:
			continue
		var whole_a: Vector3 = la
		var whole_b: Vector3 = lb
		la = whole_a.lerp(whole_b, cut.x)
		lb = whole_a.lerp(whole_b, cut.y)
		var seen: Dictionary[int, bool] = {}
		var steps: int = maxi(1, ceili(la.distance_to(lb) / (CELL_M * 0.25)))
		for i: int in steps + 1:
			var k: Vector3i = Vector3i((la.lerp(lb, float(i) / float(steps)) / CELL_M).floor())
			if not h.grid.has(k):
				continue
			for t: int in h.grid[k]:
				if seen.has(t):
					continue
				seen[t] = true
				var at: Variant = Geometry3D.segment_intersects_triangle(whole_a, whole_b, h.faces[t], h.faces[t + 1], h.faces[t + 2])
				if at != null:
					if _why_on:
						print("HIT %s at %.1f m" % [h.mi.get_parent().name + "/" + h.mi.name, (at as Vector3).distance_to(whole_a)])
					return true
	return false


## The share range (from, to, 0 to 1) of the segment a to b inside box; from
## over to when it misses.
static func _clip(a: Vector3, b: Vector3, box: AABB) -> Vector2:
	var lo: float = 0.0
	var hi: float = 1.0
	var d: Vector3 = b - a
	for axis: int in 3:
		var lo_b: float = box.position[axis]
		var hi_b: float = box.end[axis]
		if absf(d[axis]) < 1e-9:
			if a[axis] < lo_b or a[axis] > hi_b:
				return Vector2(1.0, 0.0)
			continue
		var t0: float = (lo_b - a[axis]) / d[axis]
		var t1: float = (hi_b - a[axis]) / d[axis]
		lo = maxf(lo, minf(t0, t1))
		hi = minf(hi, maxf(t0, t1))
		if lo > hi:
			return Vector2(1.0, 0.0)
	return Vector2(lo, hi)


func _probe(def_id: String) -> void:
	var seats: int = _seat_all()
	if seats == 0:
		print("SEAT %s: walk in, no seats" % def_id)
		return
	_make_bodies()
	var cycle: int = _cycle()
	var face: PackedInt32Array = PackedInt32Array()
	var inside: PackedInt32Array = PackedInt32Array()
	face.resize(seats)
	inside.resize(seats)
	var heads: PackedInt32Array = PackedInt32Array()
	heads.resize(seats)
	# A check of the check: straight down from the eye the ray meets the
	# seat nearly always.
	var down_hits: int = 0
	var rays: int = 0
	for m: int in MOMENTS:
		_pose_at((float(m) + 0.5) / float(MOMENTS), cycle)
		_place_bodies()
		var xfs: Array[Transform3D] = view.rides.seat_transforms(ride.id)
		for i: int in mini(seats, xfs.size()):
			var s: Transform3D = xfs[i]
			var f: Vector3 = -s.basis.z
			var eye: Vector3 = s.origin + s.basis.y * RideCamera.EYE_UP + f * RideCamera.EYE_FWD
			var way: Vector3 = Vector3(f.x, 0.0, f.z)
			if way.length() < 0.05:
				way = f
			# The seat's own way, as the camera's first frame takes it.
			way = way.normalized()
			rays += 1
			if _hits(eye, eye - s.basis.y.normalized() * 2.0):
				down_hits += 1
			var head_ahead: bool = false
			for j: int in mini(seats, xfs.size()):
				if j == i:
					continue
				if xfs[j].origin.distance_to(xfs[i].origin) < RideCamera.HIDE_RADIUS_FLAT:
					continue
				var h: Vector3 = xfs[j].origin + xfs[j].basis.y * RideCamera.EYE_UP
				var along: float = (h - eye).dot(way)
				var side: float = (h - eye - way * along).length()
				if along > 0.0 and along < RideCamera.FACE_REACH and side < 0.3:
					head_ahead = true
				if args.has("debug") and i == 0 and m == 0 and along > 0.0 and along < 2.0 and side < 1.0:
					print("SEAT   seat 0 sees seat %d's head %.2f m ahead, %.2f m aside" % [j, along, side])
			if head_ahead:
				heads[i] += 1
			if _hits(eye, eye + way * FACE_M):
				face[i] += 1
			var around: int = 0
			for d: Vector3 in [s.basis.x, -s.basis.x, s.basis.y, -s.basis.y, s.basis.z, -s.basis.z]:
				if _hits(eye, eye + d.normalized() * AROUND_M):
					around += 1
			if around >= 5:
				inside[i] += 1
	var bad: PackedInt32Array = PackedInt32Array()
	var limit: int = ceili(float(MOMENTS) / 3.0)
	for i: int in seats:
		if face[i] > limit or inside[i] > limit or heads[i] > limit:
			bad.append(i)
	var lonely: PackedInt32Array = PackedInt32Array()
	for i: int in bad:
		if not bad.has(posmod(i - 1, seats)) and not bad.has(posmod(i + 1, seats)):
			lonely.append(i)
	_bad_total += bad.size()
	var words: PackedStringArray = PackedStringArray()
	for i: int in bad:
		words.append("%d(face %d, inside %d, head %d)" % [i, face[i], inside[i], heads[i]])
	# The seats the player can pick in the ride camera (seat_count()), each
	# after the camera's own skip of blocked seats.
	var picks: PackedInt32Array = PackedInt32Array()
	var on_bad: PackedInt32Array = PackedInt32Array()
	var choices: int = view.ride_camera().seat_count(park, view.rides, ride.id)
	var worst_us: int = 0
	var shifted: Vector3 = Vector3.ZERO
	for c: int in choices:
		var t0: int = Time.get_ticks_usec()
		var started: bool = view.start_ride_view(ride.id, c)
		worst_us = maxi(worst_us, Time.get_ticks_usec() - t0)
		if started:
			var got: int = view.ride_camera()._flat_seat
			picks.append(got)
			if view.ride_camera()._flat_shift != Vector3.ZERO:
				shifted = view.ride_camera()._flat_shift
			elif bad.has(got):
				on_bad.append(got)
			view.stop_ride_view()
	print("SEAT %s: %d seats, %d meshes, seat under the eye %d of %d, %d bad %s%s, camera seats %s (start up to %.1f ms)%s%s" % [def_id, seats, _hulls.size(), down_hits, rays, bad.size(), " ".join(words),
		(" WORSE_THAN_NEIGHBOR %s" % str(lonely)) if not lonely.is_empty() else "", str(picks), float(worst_us) / 1000.0,
		(" eye moved %s" % shifted) if shifted != Vector3.ZERO else "", (" CAMERA_ON_BAD_SEAT %s" % str(on_bad)) if not on_bad.is_empty() else ""])


## Moments of the run the seat picks look at, off the 30 s steps.
const SeatPicksTable = preload("res://src/render/seat_picks.gd")
## why=1 prints what each ray meets (why_seat=<n> in picks: that seat only).
var _why_on: bool = false
## The rest lean of the seat being looked from (RideView.seat_lean()).
var _cur_lean: Vector2 = Vector2.ZERO
const PICK_AT: PackedFloat32Array = [0.17, 0.23, 0.33, 0.51, 0.71, 0.79, 0.88]
## Rays across the picture (degrees off the middle), and how far they look:
## from the camera's near plane out to PICK_REACH_M.
const PICK_ACROSS: PackedFloat32Array = [-36.0, -18.0, 0.0, 18.0, 36.0]
const PICK_UP: PackedFloat32Array = [-22.0, 0.0, 22.0]
const PICK_REACH_M: float = 2.0
## The rays that measure how much of the picture shows the ride itself.
const SHARE_ACROSS: PackedFloat32Array = [-36.0, -18.0, 0.0, 18.0, 36.0]
const SHARE_UP: PackedFloat32Array = [-24.0, -8.0, 8.0, 24.0]
const SHARE_REACH_M: float = 40.0
## A view that shows less of the ride than SHARE_MIN at its second worst
## moment (so in 6 of the 7 PICK_AT moments at least this much) is empty. It
## should also show the ride low in the picture or at its sides (a car, a
## neighbour, an arm, the middle), not only overhead: under LOW_MIN of those
## rays at its second worst moment costs LOW_COST more. A view whose very
## worst moment shows under WORST_MIN of the ride costs WORST_COST more, so
## a look with no empty moment wins where there is one.
const SHARE_MIN: float = 0.2
const LOW_MIN: float = 0.1
const LOW_COST: float = 2.0
const WORST_MIN: float = 0.1
const WORST_COST: float = 2.0
## Wheels and towers (models) whose riders look out over the park: picks
## leaves them out, so their rows stay as they are and no ride parts are
## forced into their views. look_out=1 picks them anyway.
const LOOK_OUT: PackedStringArray = ["big_wheel", "lantern_wheel", "windmill_wheel", "observation_tower", "sky_needle", "freefall_tower", "rocket_tower"]
## What an empty view costs, in PICK_SAME steps of a blocked one.
const EMPTY_COST: float = 6.0
## Looks the picks may give a seat's view: turned (degrees, positive left)
## and tipped (degrees, positive up), and what each costs in PICK_SAME steps.
const PICK_TURNS: PackedFloat32Array = [0.0, 35.0, -35.0, 70.0, -70.0, 0.0, 35.0, -35.0, 70.0, -70.0, 110.0, -110.0, 110.0, -110.0]
const PICK_TIPS: PackedFloat32Array = [0.0, 0.0, 0.0, 0.0, 0.0, -15.0, -15.0, -15.0, -15.0, -15.0, 0.0, 0.0, -15.0, -15.0]
const LOOK_COSTS: PackedFloat32Array = [0.0, 1.0, 1.0, 2.0, 2.0, 1.0, 2.0, 2.0, 3.0, 3.0, 4.0, 4.0, 5.0, 5.0]
## Seat scores this close count as the same when picking.
const PICK_SAME: float = 0.05
## A picked seat whose picture is this filled at eye height and above (the
## floor in front left out) with the ride standing looks out from over the
## ride between runs (seat_picks.gd SHUT).
const SHUT_FILL: float = 0.5


## picks=1: for each camera choice, the seat and look (PICK_TURNS and
## PICK_TIPS) with the best view over the whole run. At each PICK_AT moment
## it casts two fans of rays from the eye. The near fan says how blocked the
## view is: the second worst moment of the share of rays that meet the ride
## nearer than PICK_REACH_M, so one bad moment of five is let pass. The wide
## fan says how much of the picture shows the ride at all out to
## SHARE_REACH_M; under SHARE_MIN at the second worst moment the view is
## empty and costs EMPTY_COST. Prints PICK, TURN, DOWN, SHUT and PICKNOTE lines for
## src/render/seat_picks.gd (tools/capture/seat_picks/).
func _picks(def_id: String) -> void:
	var seats: int = _seat_all()
	if seats == 0:
		return
	_make_bodies()
	var cycle: int = _cycle()
	var turns: int = PICK_TURNS.size()
	# Per seat and turn (seat * turns + turn): the fill and the share at
	# each moment. The eye's height over the ride's floor per seat.
	var fills: Array[PackedFloat32Array] = []
	var shares: Array[PackedFloat32Array] = []
	var lows: Array[PackedFloat32Array] = []
	var heights: Array[PackedFloat32Array] = []
	fills.resize(seats * turns)
	shares.resize(seats * turns)
	lows.resize(seats * turns)
	heights.resize(seats)
	for i: int in seats * turns:
		fills[i] = PackedFloat32Array()
		shares[i] = PackedFloat32Array()
		lows[i] = PackedFloat32Array()
	for i: int in seats:
		heights[i] = PackedFloat32Array()
	var floor_y: float = view.rides.ride_box(ride.id).position.y
	for p: float in PICK_AT:
		# Parts that swing on the park clock: an uneven step for each moment.
		park.clock.tick += int(p * p * float(cycle))
		_pose_at(p, cycle)
		_place_bodies()
		var xfs: Array[Transform3D] = view.rides.seat_transforms(ride.id)
		for i: int in mini(seats, xfs.size()):
			_cur_lean = view.rides.seat_lean(ride.id, i)
			heights[i].append((_look(xfs[i], 0.0)[0] as Vector3).y - floor_y)
			if args.has("why_seat") and i == int(args["why_seat"]):
				_why_on = true
				var la: Array = _look(xfs[i], 0.0)
				print("WHY at %.2f seat %d eye %s look %s share %.2f" % [p, i, str(la[0]), str(-(la[1] as Basis).z), _share(xfs[i], 0.0)])
				_why_on = false
			for ti: int in turns:
				fills[i * turns + ti].append(_fill(xfs[i], false, PICK_TURNS[ti], PICK_TIPS[ti]))
				var sh: Vector2 = _share_low(xfs[i], PICK_TURNS[ti], PICK_TIPS[ti])
				shares[i * turns + ti].append(sh.x)
				lows[i * turns + ti].append(sh.y)
	var n: int = seats
	var count: int = mini(n, RideCamera.FLAT_SEAT_CHOICES)
	var picks: PackedStringArray = PackedStringArray()
	var turn_out: PackedStringArray = PackedStringArray()
	var tip_out: PackedStringArray = PackedStringArray()
	var any_turn: bool = false
	var any_tip: bool = false
	var notes: PackedStringArray = PackedStringArray()
	var taken: Dictionary[int, bool] = {}
	for c: int in count:
		@warning_ignore("integer_division")
		var first: int = c * n / maxi(1, count)
		# The seat and turn no other choice has taken with the lowest cost:
		# blocked (in PICK_SAME steps), empty, turned. Then the seat nearest
		# this choice's own first seat, so the choices stay spread round.
		var best: int = first
		var best_turn: int = 0
		var best_key: Vector2 = Vector2(INF, INF)
		for cand: int in n:
			if taken.has(cand):
				continue
			var gap: int = mini(posmod(cand - first, n), posmod(first - cand, n))
			for ti: int in turns:
				var cost: float = _pick_cost(fills[cand * turns + ti], shares[cand * turns + ti]) + LOOK_COSTS[ti]
				if _second_low(lows[cand * turns + ti]) < LOW_MIN:
					cost += LOW_COST
				var key: Vector2 = Vector2(cost, float(gap))
				if key.x < best_key.x or (key.x == best_key.x and key.y < best_key.y):
					best_key = key
					best = cand
					best_turn = ti
		taken[best] = true
		picks.append(str(best))
		turn_out.append(str(int(PICK_TURNS[best_turn])))
		tip_out.append(str(int(-PICK_TIPS[best_turn])))
		any_turn = any_turn or PICK_TURNS[best_turn] != 0.0
		any_tip = any_tip or PICK_TIPS[best_turn] != 0.0
		# Against the seat the table had before (the first seat if none).
		var before: int = SeatPicksTable.pick(ride.def.model, n, c)
		if before < 0:
			before = first
		var was: int = before * turns
		var now: int = best * turns + best_turn
		notes.append("%d:%d/%d fill %.2f/%.2f share %.2f/%.2f eye %.1f/%.1f m" % [best, int(PICK_TURNS[best_turn]), int(PICK_TIPS[best_turn]),
			_pick_score(fills[now]), _pick_score(fills[was]), _second_low(shares[now]), _second_low(shares[was]), _median(heights[best]), _median(heights[before])])
	print("PICK %s %d %s" % [ride.def.model, n, ",".join(picks)])
	if any_turn:
		print("TURN %s %d %s" % [ride.def.model, n, ",".join(turn_out)])
	if any_tip:
		print("DOWN %s %d %s" % [ride.def.model, n, ",".join(tip_out)])
	# Standing between runs (no run, parts at rest): the picked seats that
	# look at the ride from close by, at least SHUT_FILL of the picture.
	ride.phase = Ride.Phase.IDLE
	park.tick()
	ride.phase = Ride.Phase.IDLE
	for f: int in 3:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
	_place_bodies()
	var rest: Array[Transform3D] = view.rides.seat_transforms(ride.id)
	var shut: PackedStringArray = PackedStringArray()
	var rest_fills: PackedStringArray = PackedStringArray()
	for pk: String in picks:
		var si: int = int(pk)
		_cur_lean = view.rides.seat_lean(ride.id, si)
		var rf: float = _fill(rest[si], true) if si < rest.size() else 0.0
		rest_fills.append("%.2f" % rf)
		if rf >= SHUT_FILL and not shut.has(pk):
			shut.append(pk)
	print("PICKREST %s %s" % [def_id, " ".join(rest_fills)])
	if not shut.is_empty():
		print("SHUT %s %d %s" % [ride.def.model, n, ",".join(shut)])
	print("PICKNOTE %s %s" % [def_id, " ".join(notes)])


## What a seat's view costs over the run, in PICK_SAME steps: how blocked
## it is (_pick_score()), and EMPTY_COST more when its second worst moment
## shows less than SHARE_MIN of the ride, and WORST_COST more when its
## worst moment shows less than WORST_MIN.
static func _pick_cost(fill: PackedFloat32Array, share: PackedFloat32Array) -> float:
	var worst: float = 1.0
	for x: float in share:
		worst = minf(worst, x)
	return floorf(_pick_score(fill) / PICK_SAME) + (EMPTY_COST if _second_low(share) < SHARE_MIN else 0.0) + (WORST_COST if worst < WORST_MIN else 0.0)


static func _second_low(f: PackedFloat32Array) -> float:
	if f.is_empty():
		return 0.0
	var sorted: PackedFloat32Array = f.duplicate()
	sorted.sort()
	return sorted[mini(1, sorted.size() - 1)]


static func _median(f: PackedFloat32Array) -> float:
	if f.is_empty():
		return 0.0
	var sorted: PackedFloat32Array = f.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


## A seat's score over the run: the second worst moment, then a little of
## the worst and the mean to break ties.
static func _pick_score(f: PackedFloat32Array) -> float:
	if f.is_empty():
		return 1.0
	var sorted: PackedFloat32Array = f.duplicate()
	sorted.sort()
	var second: float = sorted[maxi(0, sorted.size() - 2)]
	var mean: float = 0.0
	for x: float in f:
		mean += x
	return second + 0.1 * sorted[sorted.size() - 1] + 0.01 * mean / float(f.size())


## The eye and the level look of a seat the way the camera's first frame
## has them, the look turned by turn_deg (positive: to the left) and tipped
## by tip_deg (positive: up).
func _look(s: Transform3D, turn_deg: float, tip_deg: float = 0.0) -> Array:
	var f: Vector3 = -s.basis.z
	var eye: Vector3 = s.origin + s.basis.y * RideCamera.EYE_UP + f * RideCamera.EYE_FWD
	var way: Vector3 = Vector3(f.x, 0.0, f.z)
	if way.length() < 0.05:
		way = Vector3(s.basis.y.x, 0.0, s.basis.y.z)
	if way.length() < 0.05:
		way = Vector3.FORWARD
	# The camera's own tilt from the seat (RideCamera.flat_tilt()).
	var tilt: Vector2 = RideCamera.flat_tilt(s.basis, _cur_lean, deg_to_rad(turn_deg))
	var look: Basis = Basis(Vector3.UP, deg_to_rad(turn_deg)) * Basis.looking_at(way.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, tilt.x + deg_to_rad(tip_deg)) * Basis(Vector3.BACK, tilt.y)
	return [eye, look]


## The share fan of _share() as (all of it, its lower half and outer sides):
## how much of the picture shows the ride, and how much of the lower and
## side part.
func _share_low(s: Transform3D, turn_deg: float, tip_deg: float) -> Vector2:
	var la: Array = _look(s, turn_deg, tip_deg)
	var eye: Vector3 = la[0]
	var look: Basis = la[1]
	var hit: int = 0
	var low_hit: int = 0
	var low_all: int = 0
	var wide: float = absf(SHARE_ACROSS[0])
	for up: float in SHARE_UP:
		for across: float in SHARE_ACROSS:
			var d: Vector3 = look * (Basis(Vector3.UP, deg_to_rad(-across)) * Basis(Vector3.RIGHT, deg_to_rad(up)) * Vector3.FORWARD)
			var low: bool = up < 0.0 or absf(across) >= wide
			var met: bool = _hits(eye + d * RideCamera.FLAT_NEAR, eye + d * SHARE_REACH_M)
			if met:
				hit += 1
			if low:
				low_all += 1
				if met:
					low_hit += 1
	var all: int = SHARE_UP.size() * SHARE_ACROSS.size()
	return Vector2(float(hit) / float(maxi(1, all)), float(low_hit) / float(maxi(1, low_all)))


## The share of a fan of rays (across and up, degrees) from the eye that meet
## the ride between from_m and to_m.
func _rays(s: Transform3D, turn_deg: float, across_list: PackedFloat32Array, up_list: PackedFloat32Array, from_m: float, to_m: float, high: bool = false, tip_deg: float = 0.0) -> float:
	var la: Array = _look(s, turn_deg, tip_deg)
	var eye: Vector3 = la[0]
	var look: Basis = la[1]
	var hit: int = 0
	var all: int = 0
	for up: float in up_list:
		if high and up < 0.0:
			continue
		for across: float in across_list:
			var d: Vector3 = look * (Basis(Vector3.UP, deg_to_rad(-across)) * Basis(Vector3.RIGHT, deg_to_rad(up)) * Vector3.FORWARD)
			all += 1
			if _hits(eye + d * from_m, eye + d * to_m):
				hit += 1
	return float(hit) / float(maxi(1, all))


## The share of the picture filled by the ride nearer than PICK_REACH_M,
## seen from a seat's eye the way the camera's first frame looks.
func _fill(s: Transform3D, high: bool = false, turn_deg: float = 0.0, tip_deg: float = 0.0) -> float:
	return _rays(s, turn_deg, PICK_ACROSS, PICK_UP, RideCamera.FLAT_NEAR, PICK_REACH_M, high, tip_deg)


## The share of the picture that shows the ride at all (its own car, arms,
## neighbours, middle), out to SHARE_REACH_M.
func _share(s: Transform3D, turn_deg: float = 0.0, tip_deg: float = 0.0) -> float:
	return _rays(s, turn_deg, SHARE_ACROSS, SHARE_UP, RideCamera.FLAT_NEAR, SHARE_REACH_M, false, tip_deg)


## The moments of the run to shoot: SHOT_AT, or at=0.1,0.37,0.9 on the
## command line.
func _shot_at() -> PackedFloat32Array:
	if not args.has("at"):
		return SHOT_AT
	var out: PackedFloat32Array = PackedFloat32Array()
	for part: String in str(args["at"]).split(",", false):
		out.append(clampf(part.to_float(), 0.0, 1.0))
	return out if not out.is_empty() else SHOT_AT


func _ride_shots(def_id: String) -> void:
	var cycle: int = _cycle()
	_seat_all()
	# The front seat (choice 0) and the back seat (the last choice): one row each.
	var last: int = maxi(0, view.ride_camera().seat_count(park, view.rides, ride.id) - 1)
	var picks: PackedInt32Array = [0, last] if last > 0 and not args.has("first") else [0]
	for c: int in picks:
		for p: float in _shot_at():
			if not view.is_riding():
				view.ride_camera().reduce_motion = args.has("reduce")
				if not view.start_ride_view(ride.id, c):
					print("SEAT %s: cannot ride" % def_id)
					return
				# Past the swoop down into the seat.
				for f: int in 60:
					park.tick()
					ride.phase = Ride.Phase.RUNNING
					await _draw(0.0)
			await _seat_at(p, cycle, "c%d_" % c)
			# How far the eye sees along the middle of the picture before it
			# meets the ride's own model (riders not counted).
			_place_bodies()
			var eye: Transform3D = view.ride_camera().eye()
			var clear: float = -1.0
			for d: float in [0.4, 0.7, 1.0, 1.3, 1.6, 2.0, 3.0]:
				if _hits(eye.origin, eye.origin - eye.basis.z.normalized() * d):
					clear = d
					break
			if clear > 0.0:
				print("SEAT %s choice %d at %d%%: model within %.1f m ahead%s" % [def_id, c, roundi(p * 100.0), clear, " NEAR" if clear <= 1.0 else ""])
			# The share of the picture the ride fills between the near plane
			# and PICK_REACH_M, from the camera's own eye.
			var hit: int = 0
			var all: int = 0
			for up: float in PICK_UP:
				for across: float in PICK_ACROSS:
					var d: Vector3 = eye.basis.orthonormalized() * (Basis(Vector3.UP, deg_to_rad(-across)) * Basis(Vector3.RIGHT, deg_to_rad(up)) * Vector3.FORWARD)
					all += 1
					if _hits(eye.origin + d * view.ride_camera().camera.near, eye.origin + d * PICK_REACH_M):
						hit += 1
			print("FILL %s choice %d at %d%%: %.2f" % [def_id, c, roundi(p * 100.0), float(hit) / float(all)])
			# How much of the picture shows the ride at all, the same way.
			var seen: int = 0
			var rays: int = 0
			for up: float in SHARE_UP:
				for across: float in SHARE_ACROSS:
					var d: Vector3 = eye.basis.orthonormalized() * (Basis(Vector3.UP, deg_to_rad(-across)) * Basis(Vector3.RIGHT, deg_to_rad(up)) * Vector3.FORWARD)
					rays += 1
					if _hits(eye.origin + d * view.ride_camera().camera.near, eye.origin + d * SHARE_REACH_M):
						seen += 1
			print("SHARE %s choice %d at %d%%: %.2f" % [def_id, c, roundi(p * 100.0), float(seen) / float(rays)])
			if args.has("why"):
				_why_on = true
				_hits(eye.origin, eye.origin + (-eye.basis.z) * SHARE_REACH_M)
				_why_on = false
				var rc: RideCamera = view.ride_camera()
				var st: Transform3D = view.rides.seat_transforms(ride.id)[rc._flat_seat]
				var sf: Vector3 = -st.basis.z
				var ef: Vector3 = -eye.basis.z
				print("LOOK eye %s seat %d seat yaw %.2f eye yaw %.2f turn %.2f rate %.2f seat fy %.2f eye-seat %.2f m" % [str(eye.origin), rc._flat_seat, atan2(-sf.x, -sf.z), atan2(-ef.x, -ef.z), rc._flat_turn, rc._seat_rate, sf.y, eye.origin.distance_to(st.origin)])
		var cam: RideCamera = view.ride_camera()
		print("SEAT %s choice %d: seat %d, eye moved %s, neighbors hidden %d" % [def_id, c, cam._flat_seat, cam._flat_shift, cam._hidden_spots.size()])
		view.stop_ride_view()
		for f: int in 40:
			park.tick()
			await _draw(0.0)


## park=1: the park camera close over the ride at PARK_AT moments of a run,
## by day (two towers taking turns, for example).
func _park_shots() -> void:
	_seat_all()
	var cycle: int = _cycle()
	var lo: Vector2i = ride.tiles[0]
	var hi: Vector2i = ride.tiles[0]
	for t: Vector2i in ride.tiles:
		lo = lo.min(t)
		hi = hi.max(t)
	var mid: Vector3 = Vector3(float(lo.x + hi.x + 1) * World.TILE * 0.5, float(BASE) + float(args.get("up", "12")), float(lo.y + hi.y + 1) * World.TILE * 0.5)
	view.camera().set_zoom(float(args.get("zoom", "40")))
	view.camera().focus_on(mid, true)
	for p: float in PARK_AT:
		await _seat_at(p, cycle, "park_")


## Like _flat_at(), but the ride is moved to SETTLE_S before the moment and
## runs up to it frame by frame: the view's turn lags a fast seat's, and a
## jump in the ride's time would leave it looking the wrong way.
func _seat_at(p: float, cycle: int, prefix: String) -> void:
	_set_time(str(args.get("light", "day")) if LIGHT_AT.has(str(args.get("light", "day"))) else "day")
	# _set_time lands on the same time of day for every shot, a whole number
	# of days apart, so parts that swing on the park clock would stand in the
	# same place in every picture. Move on by an uneven amount for each
	# share (evenly spaced shares would give evenly spaced steps, which a
	# part swinging at the right speed matches).
	park.clock.tick += int(p * p * float(cycle))
	# Real speed: a game tick every third frame of 60, the frames between
	# drawn part of the way to the next tick.
	var per_tick: int = maxi(1, roundi(60.0 / float(SimClock.TICKS_PER_SECOND)))
	var ticks: int = roundi(SETTLE_S * float(SimClock.TICKS_PER_SECOND))
	ride.phase = Ride.Phase.RUNNING
	ride.phase_start = park.clock.tick - int(p * cycle) + ticks
	ride.phase_end = ride.phase_start + cycle
	# Spin parts as the run has them SETTLE_S before the moment; the frames
	# below move them on, so the next shot replays from the start.
	_posed_ride = -1
	_replay_to(park.clock.tick - ride.phase_start)
	_posed_ride = -1
	if args.has("why"):
		print("RUN set start %d end %d tick %d" % [ride.phase_start, ride.phase_end, park.clock.tick])
	# The run jumps here, which no real ride does: the camera starts again
	# from the seat's own way, as at the start of a ride (else a jump of
	# more than a quarter turn leaves it looking back).
	view.ride_camera()._fresh = true
	for f: int in ticks * per_tick:
		if f % per_tick == 0:
			park.tick()
			ride.phase = Ride.Phase.RUNNING
		await _draw(float(f % per_tick) / float(per_tick))
	if args.has("why"):
		var rc: RideCamera = view.ride_camera()
		var inv: Transform3D = rc.eye().affine_inverse()
		for rx: Transform3D in view._rider_xfs:
			if rx.origin.distance_to(rc.eye().origin) < 3.0:
				print("RIDER at %s (eye space) reach %.2f cut %s" % [str(inv * (rx * Vector3(0, 0.84, 0))), RideCamera.body_reach(rx, rc.eye().origin), str(RideCamera.cuts_rider(rx, rc.eye()))])
		print("RUN start %d end %d tick %d: %.3f of the run" % [ride.phase_start, ride.phase_end, park.clock.tick, float(park.clock.tick - ride.phase_start) / float(maxi(1, ride.phase_end - ride.phase_start))])
	await _shot("%sday_%03d" % [prefix, roundi(p * 1000.0)])


func _sheet3(files: PackedStringArray, name: String) -> void:
	if files.is_empty():
		return
	var rows: int = ceili(float(files.size()) / 3.0)
	var sheet: Image = Image.create_empty(SHEET_CELL3.x * 3, SHEET_CELL3.y * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in files.size():
		var img: Image = Image.load_from_file(_abs(out_dir + files[i]))
		if img == null:
			continue
		img.convert(Image.FORMAT_RGB8)
		img.resize(SHEET_CELL3.x - 4, SHEET_CELL3.y - 4, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % 3) * SHEET_CELL3.x + 2, (i / 3) * SHEET_CELL3.y + 2))
	sheet.save_png(_abs(out_dir + "seatcam_" + name + ".png"))
	if args.has("keep"):
		return
	for f: String in files:
		DirAccess.remove_absolute(_abs(out_dir + f))
	print("SEAT sheet seatcam_%s.png, rows: %s" % [name, str(args.get("ids", ""))])
