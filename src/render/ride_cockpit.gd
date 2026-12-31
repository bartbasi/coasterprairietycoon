# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The rider's own car as the ride camera sees it from the front seat
## (RideCamera, TrackView.set_eye_car()). The car's play zoom mesh has a
## nose made to read from far above; from the seat it was a flat grey band.
## Here the car is built again without what lies ahead of the front seat
## below the eye, and a cockpit for its family is added in its place: a
## rounded nose with a rim and a trim stripe (steel), a varnished dash with a
## gold rim and a lamp (wooden), an iron banded tub with a lantern (cart), a
## pointed bow with a lantern (boat), each with a grab bar and two padded
## handles; a hanging car shows the rider's own legs and no nose. Both in the
## car's own colors, so the player's paint takes them as it takes the car.
##
## Everything of the cockpit stays under a line SIGHT_TAN below level from
## the eye, about the lower fifth of the ride camera's picture, and it sinks
## (sink(), moved by TrackView) when the track ahead would hide behind it on a
## climb or a drop. Built once per seat choice: two meshes, two draws.

const TrainCars = preload("res://src/models/trains/train_cars.gd")
const TrackPaint = preload("res://src/models/trains/track_paint.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")

## Nothing of the cockpit rises above this line below level from the eye
## (rise over run). The ride camera looks 6 degrees down with up to 36
## degrees below its middle, so this is about the lower fifth.
const SIGHT_TAN: float = 0.58
## The near rim (the top of the dash facing the rider), meters ahead of the
## eye, and how much steeper below level it sits than SIGHT_TAN.
const RIM_DZ: float = 0.66
const RIM_TAN: float = 0.8
## The nose tip, meters ahead of the eye.
const TIP_DZ: float = 1.5
## Car parts ahead of this (meters ahead of the eye) and below the eye are
## left out of the car: the cockpit stands there.
const CUT_DZ: float = 0.32
## The grab bar, meters ahead of the eye, and below level.
const BAR_DZ: float = 0.56
const BAR_TAN: float = 0.9
## The lowest the cockpit sinks, meters.
const SINK_MAX: float = 0.9
## Looks the cockpit leaves alone: closed cabins, spinning cars, rafts,
## chairs, karts and cars on guide rails, riders lying face down.
const NONE: PackedStringArray = ["spinning", "raft", "monorail", "monorail_hung", "chair", "kart", "vintage_car", "story_car", "steam_train", "flying"]


## The cockpit family of a train look: "steel", "wood", "cart", "boat",
## "hanging", or "" for none.
static func family(look: Dictionary) -> String:
	var train: String = str(look.get("train", ""))
	var track: String = str(look.get("track", ""))
	if train in NONE:
		return ""
	if Looks.HANGING.has(train):
		return "hanging"
	if train in ["water_boat", "log", "splash_boat"] or track in ["flume", "log_channel", "splash_channel", "rapids_channel"]:
		return "boat"
	if train == "mine_cart" or track == "mine":
		return "cart"
	if train == "classic_wood" or track == "wood":
		return "wood"
	return "steel"


## {"car": ArrayMesh, "dash": ArrayMesh, "family": String, "tops":
## PackedVector2Array (ahead, below the eye) of the cockpit's highest edge,
## "tris": int} for the car part a rider sits in, the seat the eye is on and
## the eye in car space. {} for a look with no cockpit.
static func build(look: Dictionary, part: int, per_car: int, eye: Vector3) -> Dictionary:
	var fam: String = family(look)
	if fam == "":
		return {}
	var keeping: bool = MeshKit.keeping()
	MeshKit.keep_lists(true)
	var mesh: ArrayMesh = TrainCars.build(look, part, per_car)["mesh"] as ArrayMesh
	var lists: Array = MeshKit.lists_of(mesh)
	MeshKit.keep_lists(keeping)
	if lists.size() != 3:
		return {}
	var v: PackedVector3Array = lists[0]
	var n: PackedVector3Array = lists[1]
	var c: PackedColorArray = MeshKit.as_stored(lists[2] as PackedColorArray)
	var cut_z: float = eye.z - CUT_DZ
	# A cart keeps what is past its own tub: the engine it pulls.
	var keep_z: float = -TrainCars.HL - 0.05 if fam == "cart" else -INF
	# A hanging car keeps its frame over the head; a seated car's front goes
	# up to a little over the eye (a tall dash's lamp).
	var cut_y: float = eye.y + (0.0 if fam == "hanging" else 0.3)
	var car: MeshKit = MeshKit.new()
	var half_w: float = 0.0
	for t: int in range(0, v.size() - 2, 3):
		var ahead: bool = true
		for k: int in 3:
			var p: Vector3 = v[t + k]
			if p.z >= cut_z or p.y >= cut_y or p.z < keep_z:
				ahead = false
			if absf(p.z - eye.z) < 0.7 and p.y < eye.y - 0.25 and p.y > eye.y - 1.3:
				half_w = maxf(half_w, absf(p.x))
		if not ahead:
			car.tri(v[t], v[t + 1], v[t + 2], n[t], n[t + 1], n[t + 2], c[t], c[t + 1], c[t + 2])
	half_w = clampf(half_w, 0.45, 0.72) - 0.03
	var cols: Dictionary = TrainCars._colors(look)
	if part == TrainCars.FRONT:
		TrainCars._front_colors(cols)
	var dash: MeshKit = MeshKit.new()
	var tops: PackedVector2Array = PackedVector2Array()
	match fam:
		"steel":
			tops = _cowl(dash, cols, eye, half_w, 0.16, cols["trim"], cols["trim"])
			_lamp_backs(dash, cols, eye, half_w, false, 0.16)
			_grab_bar(dash, cols, eye, cols["steel"])
		"wood":
			tops = _cowl(dash, cols, eye, half_w, 0.04, cols["gold"], cols["gold"])
			_lamp_backs(dash, cols, eye, half_w, true, 0.04)
			_grab_bar(dash, cols, eye, cols["gold"])
		"cart":
			tops = _tub(dash, cols, eye, half_w, maxf(CUT_DZ + 0.08, eye.z + TrainCars.HL - 0.08))
			_grab_bar(dash, cols, eye, cols["chassis"])
		"boat":
			tops = _bow(dash, cols, eye, half_w)
			_grab_bar(dash, cols, eye, cols["steel"])
		"hanging":
			_legs(dash, eye)
	var out_car: ArrayMesh = TrackPaint.mark_car(car.build(), look)
	var out_dash: ArrayMesh = TrackPaint.mark_car(dash.build(), look) if dash.size() > 0 else null
	return {"car": out_car, "dash": out_dash, "family": fam, "tops": tops, "tris": dash.tri_count()}


## How far the cockpit must sink (meters, 0 to SINK_MAX) so that no point of
## the track ahead, given in car space, hides behind its top edge. squash:
## the car's heights are drawn that much closer to the eye's (sink included).
## low and keep: the tangents below level of the view's bottom edge and of
## the line the cockpit's top never sinks under. Track under the bottom edge
## shows anyway, and some of the car always stays in the picture.
static func sink(tops: PackedVector2Array, eye: Vector3, track_points: PackedVector3Array, squash: float = 1.0, low: float = INF, keep: float = INF) -> float:
	var need: float = 0.0
	var s: float = maxf(squash, 0.1)
	for p: Vector3 in track_points:
		var dz: float = eye.z - p.z
		if dz <= RIM_DZ + 0.2:
			continue
		var want: float = (eye.y - p.y) / dz
		if want > low:
			continue
		for top: Vector2 in tops:
			if top.x >= dz:
				continue
			# The line to the point is want * top.x below the eye where the
			# edge is, and the edge -top.y below it (top.y is below 0), and
			# s more once sunk: the point shows when the line passes above.
			need = maxf(need, want * top.x / s + top.y)
	if keep < INF:
		# The deepest sink with some edge still above the keep line.
		var cap: float = 0.0
		for top: Vector2 in tops:
			if top.x > 0.0:
				cap = maxf(cap, keep * top.x / s + top.y)
		need = minf(need, cap)
	return clampf(need, 0.0, SINK_MAX)


## A point ahead of the eye: dz ahead, dy above it (below is negative), x
## across.
static func _at(eye: Vector3, dz: float, dy: float, x: float) -> Vector3:
	return Vector3(x, eye.y + dy, eye.z - dz)


## The rounded nose: an inner face toward the rider, a rim along its top that
## bows down to the sides, and a hood falling away to a tip that is rounded
## in plan. round_k: how far the tip comes back at the sides (0 square).
## Returns the top edge for sink().
static func _cowl(kit: MeshKit, c: Dictionary, eye: Vector3, hw: float, round_k: float, rim_col: Color, stripe_col: Color) -> PackedVector2Array:
	var cols: int = 8
	var floor_dy: float = -1.05
	var rows: Array[PackedVector3Array] = []
	for i: int in cols + 1:
		var u: float = lerpf(-1.0, 1.0, float(i) / float(cols))
		var x: float = u * hw
		var droop: float = 0.1 * u * u
		var rim_dy: float = -RIM_TAN * RIM_DZ - droop
		var tip_dz: float = TIP_DZ - round_k * 2.4 * u * u
		var tip_dy: float = -SIGHT_TAN * TIP_DZ - 0.04 - droop * 1.6
		var mid_dz: float = (RIM_DZ + tip_dz) * 0.5 + 0.05
		var row: PackedVector3Array = PackedVector3Array([
			_at(eye, RIM_DZ - 0.02, floor_dy, x),
			_at(eye, RIM_DZ - 0.02, rim_dy - 0.05, x),
			_at(eye, RIM_DZ + 0.04, rim_dy + 0.005, x),
			_at(eye, mid_dz, minf(-SIGHT_TAN * mid_dz - 0.01, rim_dy - 0.02) - droop * 0.5, x),
			_at(eye, tip_dz, tip_dy, x),
			_at(eye, tip_dz + 0.06, tip_dy - 0.2, x),
			_at(eye, tip_dz + 0.06, floor_dy + 0.1, x),
		])
		rows.append(row)
	# Colors of the bands between profile points: inner face, rim, hood,
	# hood, nose front, nose underside.
	var band: Array[Color] = [c["body"], rim_col, c["body"], c["body"], c["body_dark"], c["body_dark"]]
	for i: int in cols:
		var a: PackedVector3Array = rows[i]
		var b: PackedVector3Array = rows[i + 1]
		var mid_u: float = lerpf(-1.0, 1.0, (float(i) + 0.5) / float(cols))
		for k: int in band.size():
			var col: Color = band[k]
			# A trim stripe down the middle of the hood.
			if (k == 2 or k == 3) and absf(mid_u) < 0.2:
				col = stripe_col
			kit.quad_flat(a[k], b[k], b[k + 1], a[k + 1], col, Vector3(0.0, 1.0, 1.0) if k < 2 else Vector3(0.0, 1.0, -0.4))
	# Side ends closed.
	for i: int in [0, cols]:
		var r: PackedVector3Array = rows[i]
		var out: Vector3 = Vector3(signf(float(i) - 0.5), 0.0, 0.0)
		for k: int in range(1, r.size() - 1):
			kit.tri_flat(r[0], r[k], r[k + 1], c["body_dark"], out)
	# A stripe across the inner face, a hand under the rim.
	var s_dy: float = -RIM_TAN * RIM_DZ - 0.16
	kit.box(Transform3D(Basis.IDENTITY, _at(eye, RIM_DZ - 0.035, s_dy, 0.0)), Vector3(hw * 0.97, 0.025, 0.012), stripe_col, 0.0)
	# Side walls from the cut back to the seat, so the car has no hole.
	for s: float in [-1.0, 1.0]:
		var lo: Vector3 = _at(eye, RIM_DZ, floor_dy, s * hw)
		var hi: Vector3 = _at(eye, CUT_DZ - 0.12, -RIM_TAN * RIM_DZ - 0.12, s * (hw - 0.05))
		kit.block(Vector3(minf(lo.x, hi.x), lo.y, minf(lo.z, hi.z)), Vector3(maxf(lo.x, hi.x), hi.y, maxf(lo.z, hi.z)), c["body"], 0.02)
	return PackedVector2Array([Vector2(RIM_DZ + 0.04, -RIM_TAN * RIM_DZ + 0.005), Vector2((RIM_DZ + TIP_DZ) * 0.5 + 0.05, -SIGHT_TAN * ((RIM_DZ + TIP_DZ) * 0.5 + 0.05) - 0.01), Vector2(TIP_DZ, -SIGHT_TAN * TIP_DZ - 0.04)])


## The backs of the head lamps, sitting on the hood near its corners (or
## one in the middle, centre true), close enough that the hood does not hide
## them: a housing in the car's dark color (gold for one in the middle) with
## a soft warm glow ring on its back that shows at night. round_k as _cowl().
static func _lamp_backs(kit: MeshKit, c: Dictionary, eye: Vector3, hw: float, centre: bool, round_k: float) -> void:
	var xs: Array[float] = [0.0]
	if not centre:
		xs = [-(hw - 0.1), hw - 0.1]
	var ring: Color = ModelStyle.glow(Color(0.62, 0.42, 0.2))
	for x: float in xs:
		var u: float = x / hw
		var crown_dz: float = RIM_DZ + 0.04
		var crown_y: float = -RIM_TAN * RIM_DZ - 0.1 * u * u + 0.005
		var tip_dz: float = TIP_DZ - round_k * 2.4 * u * u
		var mid_dz: float = (RIM_DZ + tip_dz) * 0.5 + 0.05
		var mid_y: float = minf(-SIGHT_TAN * mid_dz - 0.01, crown_y - 0.025) - 0.05 * u * u
		var dz: float = crown_dz + 0.16
		var hood_y: float = lerpf(crown_y, mid_y, clampf((dz - crown_dz) / maxf(mid_dz - crown_dz, 0.01), 0.0, 1.0))
		var r: float = 0.07 if centre else 0.06
		# On the hood, its top under the line at its far end too.
		var y: float = minf(hood_y + r * 0.55, -SIGHT_TAN * (dz + 0.1) - r * 1.08 - 0.005)
		var back: Vector3 = _at(eye, dz - 0.06, y, x)
		var front: Vector3 = _at(eye, dz + 0.1, y, x)
		kit.cylinder(back, front, r, r * 1.08, 10, c["gold"] if centre else c["body_dark"], true, true)
		kit.cylinder(back + Vector3(0.0, 0.0, 0.004), back + Vector3(0.0, 0.0, -0.01), r * 0.72, r * 0.72, 10, ring, true, false)


## A steel bar across in front of the riders on two posts, with two padded
## handles.
static func _grab_bar(kit: MeshKit, c: Dictionary, eye: Vector3, bar_col: Color) -> void:
	var dy: float = -BAR_TAN * BAR_DZ
	var hw: float = 0.4
	var a: Vector3 = _at(eye, BAR_DZ, dy, -hw)
	var b: Vector3 = _at(eye, BAR_DZ, dy, hw)
	kit.cylinder(a, b, 0.02, 0.02, 8, bar_col, true, true)
	for p: Vector3 in [a, b]:
		kit.cylinder(p + Vector3(0.0, 0.0, -0.04), p + Vector3(0.0, -0.5, -0.16), 0.022, 0.022, 6, bar_col, false, true)
		kit.sphere(p, 0.03, bar_col, 8, 4)
	var pad: Color = ModelStyle.gloss(Palette.shade(Palette.color("rubber"), 1.25))
	for s: float in [-1.0, 1.0]:
		kit.capsule(_at(eye, BAR_DZ, dy, s * 0.27), _at(eye, BAR_DZ, dy, s * 0.13), 0.03, pad, 10, 2)


## A mine cart's front: the tub's plank wall with an iron band and rivets
## along its top, and a lantern on the left corner.
static func _tub(kit: MeshKit, c: Dictionary, eye: Vector3, hw: float, wall_dz: float) -> PackedVector2Array:
	var top_dy: float = -0.75 * wall_dz
	var floor_dy: float = -1.05
	var wall: Color = c["body"]
	kit.block(Vector3(-hw, eye.y + floor_dy, eye.z - wall_dz - 0.08), Vector3(hw, eye.y + top_dy - 0.05, eye.z - wall_dz), wall, 0.015)
	# Plank lines.
	for k: int in 3:
		var y: float = eye.y + top_dy - 0.17 - 0.13 * float(k)
		kit.box(Transform3D(Basis.IDENTITY, Vector3(0.0, y, eye.z - wall_dz + 0.004)), Vector3(hw * 0.98, 0.008, 0.004), c["body_dark"], 0.0)
	# Dark iron, not the metal finish: from the seat the sky in it made a
	# flat pale band.
	var iron: Color = ModelStyle.gloss(Palette.shade(Palette.color("steel_dark"), 0.7))
	kit.block(Vector3(-hw - 0.02, eye.y + top_dy - 0.1, eye.z - wall_dz - 0.1), Vector3(hw + 0.02, eye.y + top_dy - 0.025, eye.z - wall_dz + 0.02), iron, 0.01)
	# A timber cap along the top, the tub's plank edge.
	# Narrow, so the iron and its rivets show under it from the seat.
	kit.block(Vector3(-hw - 0.03, eye.y + top_dy - 0.03, eye.z - wall_dz - 0.015), Vector3(hw + 0.03, eye.y + top_dy, eye.z - wall_dz + 0.035), ModelStyle.gloss(Palette.color("timber_dark")), 0.01)
	for k: int in 5:
		var x: float = lerpf(-hw + 0.08, hw - 0.08, float(k) / 4.0)
		kit.sphere(Vector3(x, eye.y + top_dy - 0.062, eye.z - wall_dz + 0.025), 0.022, c["gold"], 6, 2)
	for s: float in [-1.0, 1.0]:
		kit.block(Vector3(s * hw - 0.04, eye.y + floor_dy, eye.z - wall_dz), Vector3(s * hw + 0.04, eye.y + top_dy - 0.1, eye.z - CUT_DZ + 0.12), wall, 0.015)
	# The lantern: a small iron frame round a warm glass, on the left corner.
	var lx: float = -hw + 0.12
	var base: Vector3 = Vector3(lx, eye.y + top_dy - 0.03, eye.z - wall_dz - 0.04)
	kit.cylinder(base, base + Vector3(0.0, 0.02, 0.0), 0.055, 0.055, 6, iron, true, false)
	kit.cylinder(base + Vector3(0.0, 0.02, 0.0), base + Vector3(0.0, 0.07, 0.0), 0.042, 0.042, 6, ModelStyle.glow(Color(0.95, 0.66, 0.3)), false, true)
	kit.cylinder(base + Vector3(0.0, 0.07, 0.0), base + Vector3(0.0, 0.09, 0.0), 0.055, 0.015, 6, iron, true, false)
	return PackedVector2Array([Vector2(wall_dz - 0.02, top_dy), Vector2(wall_dz + 0.04, top_dy + 0.06)])


## A boat's bow: the deck falling away to a point, a rim along both
## gunwales, and a lantern on a post at the stem.
static func _bow(kit: MeshKit, c: Dictionary, eye: Vector3, hw: float) -> PackedVector2Array:
	var rim_dy: float = -RIM_TAN * RIM_DZ
	var tip_dz: float = TIP_DZ + 0.2
	var tip_dy: float = -SIGHT_TAN * tip_dz - 0.1
	var deck: Color = c["trim"]
	var hull: Color = c["body"]
	var l0: Vector3 = _at(eye, RIM_DZ, rim_dy, -hw)
	var r0: Vector3 = _at(eye, RIM_DZ, rim_dy, hw)
	var tip: Vector3 = _at(eye, tip_dz, tip_dy, 0.0)
	var l1: Vector3 = _at(eye, (RIM_DZ + tip_dz) * 0.5, -SIGHT_TAN * (RIM_DZ + tip_dz) * 0.5 - 0.02, -hw * 0.72)
	var r1: Vector3 = Vector3(-l1.x, l1.y, l1.z)
	var mid: Vector3 = _at(eye, (RIM_DZ + tip_dz) * 0.5, -SIGHT_TAN * (RIM_DZ + tip_dz) * 0.5 - 0.06, 0.0)
	var back_mid: Vector3 = _at(eye, RIM_DZ, rim_dy - 0.03, 0.0)
	# The deck, two strakes a side.
	for side: Array in [[l0, l1, back_mid, mid], [r1, r0, mid, back_mid]]:
		kit.quad_flat(side[0], side[1], side[3], side[2], deck, Vector3.UP)
	kit.tri_flat(l1, tip, mid, deck, Vector3.UP)
	kit.tri_flat(mid, tip, r1, deck, Vector3.UP)
	# The hull sides below the gunwales and the wall toward the rider.
	var drop: Vector3 = Vector3(0.0, -0.4, 0.0)
	for pair: Array in [[l0, l1], [l1, tip], [tip, r1], [r1, r0]]:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		kit.quad_flat(a, b, b + drop, a + drop, hull, Vector3(a.x + b.x, 0.0, -1.0))
	kit.quad_flat(l0, r0, r0 + Vector3(0.0, -0.6, 0.0), l0 + Vector3(0.0, -0.6, 0.0), hull, Vector3(0.0, 0.0, 1.0))
	# The rim: a round rail along both gunwales to the stem.
	var rim: Color = c["accent"]
	for pair: Array in [[l0, l1], [l1, tip], [tip, r1], [r1, r0]]:
		kit.cylinder((pair[0] as Vector3) + Vector3(0.0, 0.02, 0.0), (pair[1] as Vector3) + Vector3(0.0, 0.02, 0.0), 0.035, 0.035, 6, rim, false, true)
	kit.cylinder(l0 + Vector3(0.0, 0.02, 0.0), r0 + Vector3(0.0, 0.02, 0.0), 0.04, 0.04, 6, rim, false, true)
	# The stem lantern.
	var post: Vector3 = tip + Vector3(0.0, 0.0, 0.08)
	kit.cylinder(post, post + Vector3(0.0, 0.05, 0.0), 0.018, 0.018, 6, c["steel"], false, true)
	kit.sphere(post + Vector3(0.0, 0.08, 0.0), 0.04, ModelStyle.glow(Color(0.95, 0.7, 0.35)), 8, 5)
	return PackedVector2Array([Vector2(RIM_DZ, rim_dy + 0.05), Vector2(tip_dz - 0.08, tip_dy + 0.12)])


## A hanging car: the rider's own legs held out ahead, trousers and shoes, so
## the eye is not a camera floating in the air.
static func _legs(kit: MeshKit, eye: Vector3) -> void:
	var cloth: Color = ModelStyle.gloss(Palette.color("navy"))
	var shoe: Color = ModelStyle.gloss(Palette.color("red"))
	var sole: Color = ModelStyle.gloss(Palette.color("white"))
	for s: float in [-1.0, 1.0]:
		var x: float = s * 0.14
		var hip: Vector3 = _at(eye, 0.02, -0.78, x)
		var knee: Vector3 = _at(eye, 0.46, -0.82, x * 1.1)
		var ankle: Vector3 = _at(eye, 0.9, -0.66, x * 1.25)
		kit.capsule(hip, knee, 0.075, cloth, 8, 2)
		kit.capsule(knee, ankle, 0.06, cloth, 8, 2)
		# The shoe: toes up and ahead, its white sole toward the track.
		var toe: Vector3 = (ankle - knee).normalized()
		var up: Vector3 = Vector3(0.0, 1.0, 0.0)
		var side: Vector3 = toe.cross(up).normalized()
		var f: Transform3D = Transform3D(Basis(side, toe.cross(side).normalized() * -1.0, toe * -1.0), ankle)
		f = Transform3D(Basis(side, deg_to_rad(-50.0)) * f.basis, ankle)
		kit.box(f * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, -0.08)), Vector3(0.06, 0.055, 0.12), shoe, 0.03)
		kit.box(f * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.012, -0.08)), Vector3(0.062, 0.012, 0.124), sole, 0.0)
