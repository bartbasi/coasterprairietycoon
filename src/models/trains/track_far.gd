# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Simpler coaster track for middle and far zoom. Fine rails, ties and
## lattices shrink to hairlines when the camera pulls back, so here the
## track is drawn bold instead: thick rails with a bright top and dark sides
## over a dark spine (middle zoom), or one bright band with dark sides (far
## zoom), on plain square columns. Colors are pushed a little brighter and
## more saturated so a coaster stands out on grass. It costs a small part of
## the full track's triangles. Rides that are not coasters (roads, rails,
## channels) are already wide and keep their full look.

const T = preload("res://src/models/trains/track_looks.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")
const Registry = preload("res://src/models/trains/registry.gd")
const RideTracks = preload("res://src/models/trains/ride_tracks.gd")

const MID: int = 1
const FAR: int = 2

## Which pack scripts have a build_far(), by script path.
static var _far_packs: Dictionary[String, bool] = {}
## Guards the table above: the main thread asks too, without build_lock.
## Nothing else is locked while it is held.
static var _packs_lock: Mutex = Mutex.new()


## True when a look has a bold version.
static func handles(look: Dictionary) -> bool:
	return not RideTracks.handles(str(look.get("track", "")))


## True when the FAR version may cast the shadow at the middle zoom: the
## shared bold track on columns. Not a wooden lattice, whose open shadow
## the far curtain would fill in, and not a pack look with its own far
## build.
static func casts_far(look: Dictionary) -> bool:
	var kind: String = str(look.get("track", "steel_tube"))
	if kind in ["wood", "hybrid"] or not handles(look):
		return false
	var pack: GDScript = Registry.pack_of_track(kind)
	return pack == null or not _has_far(pack)


## The bold version of one segment at a level (MID or FAR). Station
## segments draw nothing here: the station meshes cover them.
static func build(seg: TrackSegment, look: Dictionary, world: World, level: int) -> MeshKit:
	T.build_lock.lock()
	var out: MeshKit = _build(seg, look, world, level)
	T.build_lock.unlock()
	return out


## A rough copy of a whole track: the far zoom's band (bright top, dark
## sides) along every piece but the stations, with no columns, curtain or
## pack shapes. Shown for the moment a worker builds a coaster just placed;
## about a twentieth of the full build. Takes the build lock once.
static func rough(segs: Array[TrackSegment], look: Dictionary) -> MeshKit:
	T.build_lock.lock()
	T.lift_now = float(look.get("lift", T.LIFT))
	var kit: MeshKit = MeshKit.new()
	var bright: Color = ModelStyle.gloss(bold(look["rail"] as Color))
	var dark: Color = ModelStyle.gloss(Palette.shade(bold(look["rail"] as Color), 0.78))
	var hw: float = T.GAUGE + 0.4
	for seg: TrackSegment in segs:
		if seg.flags & TrackSegment.FLAG_STATION:
			continue
		var length: float = maxf(seg.length, 0.01)
		var n: int = maxi(2, ceili(length / 3.0) + 1)
		var frames: Array[Transform3D] = []
		for i: int in n:
			frames.append(T.frame(seg, length * float(i) / float(n - 1)))
		T.sweep(kit, frames, T.rect(hw, 0.22), Vector2(0.0, -0.1), dark, false)
		_top(kit, frames, -hw, hw, 0.13, bright)
	T.build_lock.unlock()
	return kit


static func _build(seg: TrackSegment, look: Dictionary, world: World, level: int) -> MeshKit:
	var kit: MeshKit = MeshKit.new()
	if seg.flags & TrackSegment.FLAG_STATION:
		return kit
	T.lift_now = float(look.get("lift", T.LIFT))
	var far: bool = level >= FAR
	var length: float = maxf(seg.length, 0.01)
	var step: float = 2.4 if far else 1.6
	var n: int = maxi(2, ceili(length / step) + 1)
	var frames: Array[Transform3D] = []
	for i: int in n:
		frames.append(T.frame(seg, length * float(i) / float(n - 1)))
	var kind: String = str(look.get("track", "steel_tube"))
	# A pack look may draw its own bold track; false means the shared one.
	var pack: GDScript = Registry.pack_of_track(kind)
	if pack != null and _has_far(pack) and bool(pack.call("build_far", kind, kit, seg, frames, look, world, level)):
		return kit
	var bright: Color = ModelStyle.gloss(bold(look["rail"] as Color))
	var dark: Color = ModelStyle.gloss(Palette.shade(bold(look["rail"] as Color), 0.78))
	# Hanging track carries its rails above the line, the cars below.
	var up: float = 0.25 if kind == "inverted" or bool(Registry.pack_track_info(kind).get("hang", false)) else 0.0
	if far:
		var hw: float = T.GAUGE + 0.4
		T.sweep(kit, frames, T.rect(hw, 0.22), Vector2(0.0, up - 0.1), dark, false)
		_top(kit, frames, -hw, hw, up + 0.13, bright)
	else:
		# Two clear rails: dark sides, a bright top and a pale line of light
		# along the top edge; between them dark ties, and under them a deep
		# spine in a darker shade, so the track reads as track, not ribbon.
		var r: float = 0.27
		var deep: Color = ModelStyle.gloss(Palette.shade(bold(look["rail"] as Color), 0.42))
		# The edge line uses the glow finish: a bright edge by day, a glowing
		# line along the rail at night.
		var shine: Color = ModelStyle.glow((bold(look["rail"] as Color)).lerp(Color.WHITE, 0.45))
		for side: float in [-T.GAUGE, T.GAUGE]:
			T.sweep(kit, frames, T.rect(r, 0.14), Vector2(side, up), deep, false)
			_top(kit, frames, side - r, side + r, up + 0.15, bright)
			_top(kit, frames, side - r * 0.3, side + r * 0.45, up + 0.16, shine)
		var spine_y: float = up + (0.42 if kind == "inverted" else -0.45)
		if kind in ["wood", "hybrid", "mine", "mouse", "bobsled", "flume"]:
			# Decks and troughs: a dark floor between the rails.
			_top(kit, frames, -T.GAUGE, T.GAUGE, up - 0.12, deep)
		else:
			T.sweep(kit, frames, T.rect(0.26, 0.26), Vector2(0.0, spine_y), deep, false)
			_ties(kit, seg, up, deep)
	if kind in ["wood", "hybrid"]:
		_curtain(kit, frames, look, world)
	else:
		_columns(kit, seg, look, world, far)
	return kit


## True when a pack script has its own build_far().
static func _has_far(pack: GDScript) -> bool:
	var key: String = pack.resource_path
	_packs_lock.lock()
	if not _far_packs.has(key):
		var found: bool = false
		for m: Dictionary in pack.get_script_method_list():
			if str(m.get("name", "")) == "build_far":
				found = true
				break
		_far_packs[key] = found
	var has: bool = _far_packs[key]
	_packs_lock.unlock()
	return has


## Dark ties across the rails every 1.2 m: the ladder that says "track".
static func _ties(kit: MeshKit, seg: TrackSegment, up: float, col: Color) -> void:
	var count: int = T._count(seg.length, 1.2)
	for k: int in count:
		var f: Transform3D = T._at(seg, seg.length, k, count)
		# Seen from above, a tie is its top: one flat quad, two triangles.
		var y: float = up + 0.01
		var w: float = T.GAUGE + 0.18
		kit.quad_flat(f * Vector3(-w, y, -0.13), f * Vector3(w, y, -0.13), f * Vector3(w, y, 0.13), f * Vector3(-w, y, 0.13), col, f.basis.y)


## A wooden coaster's lattice seen from afar: light posts and braces under
## the track down to the ground.
static func _curtain(kit: MeshKit, frames: Array[Transform3D], look: Dictionary, world: World) -> void:
	# Warm and light, so the shaded side reads as sunny timber, not grey.
	var warm: Color = (look["support"] as Color).lerp(Palette.color("timber"), 0.75)
	var col: Color = ModelStyle.gloss(warm)
	var brace: Color = ModelStyle.gloss(Palette.shade(warm, 0.94))
	# A bent every other frame, so the lattice stays open.
	for i: int in range(0, frames.size() - 1, 2):
		var fa: Transform3D = frames[i]
		var fb: Transform3D = frames[mini(i + 2, frames.size() - 1)]
		if fa.basis.y.y < T.MIN_UP or fb.basis.y.y < T.MIN_UP:
			continue
		var ta: Vector3 = fa.origin + fa.basis.y * -0.3
		var tb: Vector3 = fb.origin + fb.basis.y * -0.3
		var ga: float = T._ground(world, ta.x, ta.z, ta.y - 3.0)
		var gb: float = T._ground(world, tb.x, tb.z, tb.y - 3.0)
		if ta.y - ga < 0.8 or tb.y - gb < 0.8:
			continue
		if not T._under_clear(world, ta, ga, ta.y) or not T._under_clear(world, tb, gb, tb.y):
			# Over other track or a path: a post beside it with an arm.
			var feet: Array[Vector3] = T._side_feet(world, fa, ta, false)
			if not feet.is_empty():
				var post_top: Vector3 = Vector3(feet[0].x, ta.y, feet[0].z)
				var across: Vector3 = (ta - post_top).normalized()
				for s: float in [1.0, -1.0]:
					_brace(kit, post_top, feet[0], across * s, col, 0.2)
				_brace(kit, post_top, ta, Vector3.UP, col, 0.16)
			continue
		var ba: Vector3 = Vector3(ta.x, ga, ta.z)
		var bb: Vector3 = Vector3(tb.x, gb, tb.z)
		var n: Vector3 = (tb - ta).cross(Vector3.UP).normalized()
		# An open lattice: a bold post at each frame and an X in each bay,
		# so the wooden look keeps its trestle at a distance.
		for s: float in [1.0, -1.0]:
			_brace(kit, ta, ba, n * s, col, 0.2)
			if i + 2 >= frames.size() - 1:
				_brace(kit, tb, bb, n * s, col, 0.2)
			_brace(kit, ta, bb, n * s, brace, 0.12)
			_brace(kit, tb, ba, n * s, brace, 0.12)


## A flat bar from a to b, half wide, facing out along n.
## Its normal leans up, so the side away from the sun still reads as sunny
## timber and not as a grey wall.
static func _brace(kit: MeshKit, a: Vector3, b: Vector3, n: Vector3, col: Color, half: float) -> void:
	var side: Vector3 = (b - a).cross(n).normalized() * half
	var lit: Vector3 = (n * 0.45 + Vector3.UP).normalized()
	kit.quad(a - side, b - side, b + side, a + side, lit, lit, lit, lit, col, col, col, col)


## A color pushed toward a brighter, more saturated version of itself.
static func bold(c: Color) -> Color:
	if c.s < 0.12:
		return c
	return Color.from_hsv(c.h, minf(1.0, c.s * 1.2 + 0.08), minf(1.0, c.v * 1.05), 1.0)


## A flat face on top, across the frames from x0 to x1 at height y.
static func _top(kit: MeshKit, frames: Array[Transform3D], x0: float, x1: float, y: float, col: Color) -> void:
	T.sweep_strip(kit, frames, PackedVector2Array([Vector2(x0, y), Vector2(x1, y)]), PackedVector2Array([Vector2(0, 1), Vector2(0, 1)]), col)


## Plain square columns. Hanging track stands them beside the cars with an
## arm over the rail, the way the full gallows do.
static func _columns(kit: MeshKit, seg: TrackSegment, look: Dictionary, world: World, far: bool) -> void:
	var col: Color = ModelStyle.gloss(bold(look["support"] as Color))
	# A second color: a cap in the rail's dark shade and a grey foot, so a
	# column has body at a distance.
	var cap: Color = ModelStyle.gloss(Palette.shade(bold(look["rail"] as Color), 0.42))
	var foot_col: Color = ModelStyle.matte(Palette.color("concrete"))
	var half: float = 0.4 if far else 0.32
	var hanging: bool = Registry.hangs(look) or str(look.get("track", "")) == "inverted" or bool(Registry.pack_track_info(str(look.get("track", ""))).get("hang", false))
	var count: int = T._count(seg.length, 10.0 if far else 8.0)
	for k: int in count:
		var picked: Variant = T._pick(seg, world, k, count, -0.5, T.MIN_UP)
		if picked == null:
			# Over other track or a path: a column beside it with an arm.
			var side: Dictionary = {} if hanging else T._side_spot(seg, world, k, count, -0.4, T.MIN_UP, false)
			if not side.is_empty():
				var ft: Vector3 = (side["feet"] as Array[Vector3])[0]
				var st: Vector3 = side["top"] as Vector3
				kit.block(Vector3(ft.x - half, ft.y, ft.z - half), Vector3(ft.x + half, st.y, ft.z + half), col, 0.0)
				var dir: Vector3 = Vector3(st.x - ft.x, 0.0, st.z - ft.z)
				var mid: Vector3 = Vector3((ft.x + st.x) * 0.5, st.y - half * 0.4, (ft.z + st.z) * 0.5)
				kit.box(Transform3D(Basis(dir.normalized(), Vector3.UP, dir.normalized().cross(Vector3.UP)), mid), Vector3(dir.length() * 0.5 + half, half * 0.8, half * 0.8), col, 0.0)
			continue
		var f: Transform3D = picked
		var top: Vector3 = f.origin + f.basis.y * -0.4
		if hanging:
			var right: Vector3 = T._flat_right(f)
			if right == Vector3.ZERO:
				continue
			var arm_y: float = f.origin.y + 0.9
			var foot: Vector3 = f.origin + right * 2.3
			var g2: float = T._ground(world, foot.x, foot.z, arm_y - 6.0)
			if arm_y - g2 < 1.0 or not T._under_clear(world, foot, g2, arm_y - 3.5):
				continue
			kit.block(Vector3(foot.x - half, g2, foot.z - half), Vector3(foot.x + half, arm_y + half, foot.z + half), col, 0.0)
			var over: Vector3 = Vector3(f.origin.x, arm_y, f.origin.z)
			var mid: Vector3 = (over + Vector3(foot.x, arm_y, foot.z)) * 0.5
			kit.box(Transform3D(Basis(right, Vector3.UP, right.cross(Vector3.UP)), mid), Vector3(1.25, half * 0.8, half * 0.8), col, 0.0)
			continue
		var g: float = T._ground(world, top.x, top.z, top.y - 3.0)
		if top.y - g < 0.6:
			continue
		var cap_h: float = minf(0.5, (top.y - g) * 0.3)
		kit.block(Vector3(top.x - half, g, top.z - half), Vector3(top.x + half, top.y - cap_h, top.z + half), col, 0.0)
		kit.block(Vector3(top.x - half * 1.25, top.y - cap_h, top.z - half * 1.25), Vector3(top.x + half * 1.25, top.y, top.z + half * 1.25), cap, 0.0)
		var fh: float = half * 1.7
		var fy: float = g + 0.06
		kit.quad_flat(Vector3(top.x - fh, fy, top.z - fh), Vector3(top.x + fh, fy, top.z - fh), Vector3(top.x + fh, fy, top.z + fh), Vector3(top.x - fh, fy, top.z + fh), foot_col, Vector3.UP)
