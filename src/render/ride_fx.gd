# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## What the rider feels on top of the ride camera's view (DESIGN 22.6): wind
## streaks past the eye at speed, lights streaming past at night, and the
## rider's own hands, which go up on the drops. The ride camera owns it and
## calls update() each frame after placing the eye. View only: it reads
## nothing from the simulation but what the camera hands it.
##
## Reduce motion (DESIGN 21.5): no wind streaks and short light trails.
## Hands stay, because they are the rider, not the camera.

const STREAK_SHADER: Shader = preload("res://shaders/ride_streak.gdshader")
const GLOW_SHADER: Shader = preload("res://shaders/ride_glow.gdshader")
const NightLights = preload("res://src/render/night_lights.gd")
const GRASS_SHADER: Shader = preload("res://shaders/ride_grass.gdshader")

## Wind streaks in the mesh, and the speeds (m/s) they start and are full at.
const STREAKS: int = 150
const STREAK_FROM: float = 9.0
const STREAK_FULL: float = 30.0
## How fast (per second) the streaks fade out under cover and back after.
const SHELTER_FADE: float = 5.0
## Lights stream from this speed, fully from GLOW_FULL; at most GLOW_MAX.
const GLOW_FROM: float = 3.0
const GLOW_FULL: float = 12.0
const GLOW_MAX: int = 4096
## Seconds of movement a light trail shows, normal and with reduce motion.
const TRAIL_S: float = 0.07
const TRAIL_REDUCED_S: float = 0.025
## Hands go up when the eye points this far down (sine of the pitch) at
## this speed or more, and stay up at least HANDS_HOLD_S game seconds.
const HANDS_DOWN_PITCH: float = -0.3
const HANDS_SPEED: float = 8.0
const HANDS_HOLD_S: float = 1.6
const HANDS_RAISE_S: float = 0.35
## Near grass: tufts per grass tile, tiles out from the eye's tile, the
## meters at which tufts have shrunk away, and the eye's height over the
## ground above which there is none.
const GRASS_PER_TILE: int = 10
const GRASS_TILES: int = 6
const GRASS_FADE_M: float = 21.0
const GRASS_HIGH_M: float = 30.0
## Floats per tuft in the MultiMesh buffer: a 3 by 4 transform and a color.
const GRASS_STRIDE: int = 16

var _streaks: MeshInstance3D
var _streak_mat: ShaderMaterial
var _glows: MultiMeshInstance3D
var _glow_mat: ShaderMaterial
var _hands: MeshInstance3D
var _travel: float = 0.0
var _prev_view: Transform3D = Transform3D.IDENTITY
var _have_prev: bool = false
var _up: float = 0.0
var _up_hold: float = 0.0
var _wiggle: float = 0.0
var _show_hands: bool = false
var _hand_look: int = -1
var _grass: MultiMeshInstance3D
var _grass_mat: ShaderMaterial
var _world: World
var _grass_center: Vector2i = Vector2i(-99999, -99999)
## Tufts by tile, worked out once per ride.
var _grass_tiles: Dictionary[Vector2i, PackedFloat32Array] = {}
var _foliage_params: PackedStringArray = PackedStringArray()
var _bulk: bool = DisplayServer.get_name() != "headless"
## Set by the park view while the eye is under the ground or under its
## station's roof: the wind streaks fade out there, so no white lines cross
## a tunnel's walls.
var sheltered: bool = false
var _open: float = 1.0


func _init() -> void:
	name = "RideFx"
	_streak_mat = ShaderMaterial.new()
	_streak_mat.shader = STREAK_SHADER
	_streaks = MeshInstance3D.new()
	_streaks.name = "Wind"
	_streaks.mesh = _streak_mesh()
	_streaks.material_override = _streak_mat
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Drawn in the camera's space by the shader: never culled.
	_streaks.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	_streaks.visible = false
	add_child(_streaks)
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = GLOW_SHADER
	_glows = MultiMeshInstance3D.new()
	_glows.name = "LightTrails"
	_glows.material_override = _glow_mat
	_glows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glows.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	_glows.visible = false
	add_child(_glows)
	_hands = MeshInstance3D.new()
	_hands.name = "Hands"
	_hands.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hands.visible = false
	add_child(_hands)
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = GRASS_SHADER
	_grass = MultiMeshInstance3D.new()
	_grass.name = "NearGrass"
	_grass.material_override = _grass_mat
	_grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grass.visible = false
	add_child(_grass)


## Starts a ride. lamps are the park's lights in the world, with a color
## each. look picks the rider's skin (bits 0 and 1) and sleeves (bits 2 to 4); hands is false where the
## rider's hands would not show (flat rides, rides with no lap bar).
## Empty lamps keep the lights already given (fill_glows()).
func start(lamps: PackedVector3Array, colors: PackedColorArray, look: int, hands: bool) -> void:
	_travel = 0.0
	_have_prev = false
	_up = 0.0
	_up_hold = 0.0
	_show_hands = hands
	if not lamps.is_empty():
		fill_glows(lamps, colors, 0, GLOW_MAX)
	_hand_look = look
	_hands.mesh = _hand_mesh(look) if hands else null
	_grass_center = Vector2i(-99999, -99999)
	_grass_tiles.clear()
	_hands.material_override = ModelStyle.shared("solid")


## No lights streaming by until fill_glows() gives them.
func clear_glows() -> void:
	_glows.multimesh = null


## Gives the lights streaming by, count at a time from index from (0 starts
## them over), so a ride's start can spread them over a few frames. Returns
## how many are in now.
func fill_glows(lamps: PackedVector3Array, colors: PackedColorArray, from: int, count: int) -> int:
	var n: int = mini(lamps.size(), GLOW_MAX)
	var mm: MultiMesh = _glows.multimesh
	if from <= 0 or mm == null:
		from = 0
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _glow_quad()
		mm.instance_count = n
		mm.visible_instance_count = 0
		_glows.multimesh = mm
	var to: int = mini(n, from + maxi(count, 0))
	for i: int in range(from, to):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, lamps[i]))
		mm.set_instance_color(i, colors[i] if i < colors.size() else Color(1.0, 0.8, 0.5))
	mm.visible_instance_count = to
	return to


## Works out up to budget of the near grass tiles round a point ahead of
## time (a ride's start, while the view swoops in), so the first frame in
## the seat has them. True when all are in.
func warm_grass(at: Vector3, budget: int) -> bool:
	if _world == null or _grass.multimesh == null or _world.width <= 0:
		return true
	var center: Vector2i = Vector2i(floori(at.x / World.TILE), floori(at.z / World.TILE))
	var left: int = budget
	for dy: int in range(-GRASS_TILES, GRASS_TILES + 1):
		for dx: int in range(-GRASS_TILES, GRASS_TILES + 1):
			var t: Vector2i = center + Vector2i(dx, dy)
			if _grass_tiles.has(t):
				continue
			if left <= 0:
				return false
			_grass_tiles[t] = _grass_tile(t)
			left -= 1
	return true


## The hands' skin and sleeve (skin in bits 0 and 1, shirt in bits 2 to 4),
## from the guest in the eye's seat. Rebuilt only when the look changes.
func set_hand_look(look: int) -> void:
	if not _show_hands or look == _hand_look:
		return
	_hand_look = look
	_hands.mesh = _hand_mesh(look)


## The ground for the near grass, and the tuft mesh (the terrain's lawn
## tuft). A null world or mesh: no near grass.
func set_ground(world: World, tuft: Mesh) -> void:
	_world = world
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tuft
	_grass.multimesh = mm if tuft != null else null
	_grass_center = Vector2i(-99999, -99999)
	_grass_tiles.clear()


## The terrain view's lawn tuft mesh, or null.
static func lawn_tuft(terrain: Node) -> Mesh:
	var meshes: Variant = terrain.get("_cover_meshes") if terrain != null else null
	if meshes is Array and not (meshes as Array).is_empty():
		return (meshes as Array)[0] as Mesh
	return null


func stop() -> void:
	_grass.visible = false
	_streaks.visible = false
	sheltered = false
	_open = 1.0
	_glows.visible = false
	_hands.visible = false
	_glows.multimesh = null


## Per frame. eye is the camera's world transform, speed in m/s (below 0
## while the eye moves backwards: the wind then blows from behind, and the
## drops that raise the hands are the ones the rider falls back down),
## night 0 to 1, game_dt the game seconds since the last frame, delta the
## real ones.
func update(eye: Transform3D, signed_speed: float, night: float, game_dt: float, delta: float, reduce: bool) -> void:
	var speed: float = absf(signed_speed)
	var way: float = -1.0 if signed_speed < 0.0 else 1.0
	_travel = fposmod(_travel + signed_speed * game_dt, 3000.0)
	# Wind.
	_open = move_toward(_open, 0.0 if sheltered else 1.0, clampf(delta, 0.0, 0.1) * SHELTER_FADE)
	var wind: float = 0.0 if reduce else smoothstep(STREAK_FROM, STREAK_FULL, speed) * _open
	_streaks.visible = wind > 0.01
	if _streaks.visible:
		_streak_mat.set_shader_parameter("amount", wind * lerpf(0.5, 0.22, night))
		_streak_mat.set_shader_parameter("travel", _travel)
		_streak_mat.set_shader_parameter("length_m", clampf(speed * 0.07, 0.6, 2.6))
		_streak_mat.set_shader_parameter("tint", Color(1.0, 1.0, 1.0).lerp(Color(0.7, 0.78, 1.0), night))
	# Lights streaming by at night.
	var view: Transform3D = eye.affine_inverse()
	var stream: float = night * smoothstep(GLOW_FROM, GLOW_FULL, speed)
	_glows.visible = stream > 0.01 and _glows.multimesh != null and _glows.multimesh.instance_count > 0 and _have_prev
	if _glows.visible:
		var frame_s: float = maxf(delta, 1.0 / 240.0)
		_glow_mat.set_shader_parameter("prev_view", Projection(_prev_view))
		_glow_mat.set_shader_parameter("trail", (TRAIL_REDUCED_S if reduce else TRAIL_S) / frame_s if game_dt > 0.0 else 0.0)
		_glow_mat.set_shader_parameter("amount", stream)
	if game_dt > 0.0 or not _have_prev:
		_prev_view = view
		_have_prev = true
	_update_grass(eye)
	# Hands: up on the drops, down on the bar (below the view) otherwise.
	if _show_hands:
		var pitch: float = (-eye.basis.z).normalized().y * way
		if speed >= HANDS_SPEED and pitch <= HANDS_DOWN_PITCH:
			_up_hold = HANDS_HOLD_S
		_up_hold = maxf(0.0, _up_hold - game_dt)
		var want: float = 1.0 if _up_hold > 0.0 else 0.0
		_up = move_toward(_up, want, game_dt / HANDS_RAISE_S)
		_wiggle += game_dt * (4.0 + speed * 0.25)
		_hands.visible = _up > 0.01
		if _hands.visible:
			var e: float = _up * _up * (3.0 - 2.0 * _up)
			var sway: float = sin(_wiggle) * 0.015 * e
			var low: Transform3D = Transform3D(Basis(Vector3.RIGHT, -0.9), Vector3(0.0, -0.75, -0.25))
			var high: Transform3D = Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(0.0, -0.08 + sway, -0.05))
			var local: Transform3D = low.interpolate_with(high, e)
			_hands.global_transform = eye * local if is_inside_tree() else local
	else:
		_hands.visible = false


## Thick grass round the eye on lawn tiles, rebuilt from cached tiles when
## the eye crosses into a new tile. Tufts shrink away toward GRASS_FADE_M in
## the shader, so tiles coming and going are never seen.
func _update_grass(eye: Transform3D) -> void:
	if _world == null or _grass.multimesh == null or _world.width <= 0:
		_grass.visible = false
		return
	var p: Vector3 = eye.origin
	var high: bool = p.y - _world.ground_at(p.x, p.z) > GRASS_HIGH_M
	_grass.visible = not high
	if high:
		return
	_follow_foliage()
	_grass_mat.set_shader_parameter("fade_eye", p)
	_grass_mat.set_shader_parameter("fade_radius", GRASS_FADE_M)
	var center: Vector2i = Vector2i(floori(p.x / World.TILE), floori(p.z / World.TILE))
	if center == _grass_center:
		return
	_grass_center = center
	if _grass_tiles.size() > 4000:
		_grass_tiles.clear()
	var buf: PackedFloat32Array = PackedFloat32Array()
	for dy: int in range(-GRASS_TILES, GRASS_TILES + 1):
		for dx: int in range(-GRASS_TILES, GRASS_TILES + 1):
			var t: Vector2i = center + Vector2i(dx, dy)
			if not _grass_tiles.has(t):
				_grass_tiles[t] = _grass_tile(t)
			buf.append_array(_grass_tiles[t])
	@warning_ignore("integer_division")
	var n: int = buf.size() / GRASS_STRIDE
	var mm: MultiMesh = _grass.multimesh
	mm.instance_count = n
	if n == 0:
		return
	if _bulk:
		mm.buffer = buf
	else:
		for i: int in n:
			var o: int = i * GRASS_STRIDE
			mm.set_instance_transform(i, Transform3D(Basis(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]), Vector3(buf[o + 2], buf[o + 6], buf[o + 10])), Vector3(buf[o + 3], buf[o + 7], buf[o + 11])))
			mm.set_instance_color(i, Color(buf[o + 12], buf[o + 13], buf[o + 14], buf[o + 15]))


## The tufts of one tile: none unless it is lawn (grass paint, no water,
## nothing built on it but track high overhead). Placed by a hash of the tile, so the
## same tile always grows the same grass.
func _grass_tile(t: Vector2i) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	var w: World = _world
	if not w.in_map(t) or w.is_water(t):
		return out
	var i: int = t.y * w.width + t.x
	if i < w.paint.size() and w.paint[i] > 1:
		return out
	# Track low over the ground (a trough, a station) and scenery keep it
	# bare too; track high overhead does not.
	var low: int = mini(mini(w.corner(t.x, t.y), w.corner(t.x + 1, t.y)), mini(w.corner(t.x, t.y + 1), w.corner(t.x + 1, t.y + 1)))
	for e: Dictionary in w.elements_at(t):
		var kind: int = int(e.get("kind", -1))
		if kind == World.EL_TRACK and int(e.get("from", 0)) > low + 2:
			continue
		return out
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = t.x * 73856093 + t.y * 19349663 + 7
	for k: int in GRASS_PER_TILE:
		var x: float = (float(t.x) + 0.05 + rng.randf() * 0.9) * World.TILE
		var z: float = (float(t.y) + 0.05 + rng.randf() * 0.9) * World.TILE
		var size: float = 0.7 + rng.randf() * 0.7
		var b: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * (0.8 + rng.randf() * 0.5), size))
		var tint: float = 0.88 + rng.randf() * 0.22
		out.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, w.ground_at(x, z), b.x.z, b.y.z, b.z.z, z, tint, tint, tint, 1.0]))
	return out


## The grass material follows the shared foliage material (light, night,
## weather, haze), copied over each frame.
func _follow_foliage() -> void:
	var src: ShaderMaterial = ModelStyle.shared("foliage")
	if _foliage_params.is_empty() and src.shader != null:
		for u: Dictionary in src.shader.get_shader_uniform_list():
			_foliage_params.append(str(u["name"]))
	for key: String in _foliage_params:
		_grass_mat.set_shader_parameter(key, src.get_shader_parameter(key))


## The lights a rider sees stream by: the lamps given (warm) and the bulbs
## along every complete coaster track, in the two colors night_lights.gd
## gives them. Returns [PackedVector3Array, PackedColorArray].
static func lights(park: Park, lamp_points: PackedVector3Array) -> Array:
	var pts: PackedVector3Array = lamp_points.duplicate()
	var warm: Color = ModelStyle.lin("bulb_warm")
	var cols: PackedColorArray = PackedColorArray()
	cols.resize(pts.size())
	cols.fill(warm)
	if park == null:
		return [pts, cols]
	for id: int in park.rides.ids:
		if pts.size() >= GLOW_MAX:
			break
		var more: Array = ride_lights(park, id, GLOW_MAX - pts.size())
		pts.append_array(more[0])
		cols.append_array(more[1])
	return [pts, cols]


## One coaster's track bulbs, at most room of them, in its two colors, for
## lights(): [PackedVector3Array, PackedColorArray], empty for a ride
## without bulbs (not a complete track, or indoors).
static func ride_lights(park: Park, id: int, room: int) -> Array:
	var pts: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	var r: Ride = park.rides.ride(id) if park != null else null
	if r == null or r.track == null or r.track.segments.is_empty() or not r.track.is_circuit_complete() or room <= 0 or NightLights.indoor(r):
		return [pts, cols]
	var warm: Color = ModelStyle.lin("bulb_warm")
	var candy: PackedColorArray = ModelStyle.new().color_list("candy")
	var bulbs: PackedVector3Array = NightLights.track_bulb_points(r.track)[0]
	var a: Color = candy[(id * 3) % candy.size()] if not candy.is_empty() else warm
	for k: int in mini(bulbs.size(), room):
		pts.append(bulbs[k])
		@warning_ignore("integer_division")
		cols.append(a if (k / 2) % 2 == 0 else warm)
	return [pts, cols]


## Thin quads with seeds in their color: see shaders/ride_streak.gdshader.
static func _streak_mesh() -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7311
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	for i: int in STREAKS:
		var seed: Color = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		var base: int = verts.size()
		for c: Vector2 in [Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, -1.0)]:
			verts.append(Vector3.ZERO)
			uvs.append(c)
			cols.append(seed)
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	return _mesh(verts, uvs, cols, idx)


## One quad for a light trail: UV.x head to tail, UV.y across.
static func _glow_quad() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	var uvs: PackedVector2Array = PackedVector2Array([Vector2(0.0, -1.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, -1.0)])
	var cols: PackedColorArray = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	return _mesh(verts, uvs, cols, PackedInt32Array([0, 1, 2, 0, 2, 3]))


static func _mesh(verts: PackedVector3Array, uvs: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	return mesh


## Two forearms in sleeves with open hands, in the eye's space when raised:
## the hands stand up at the sides of the view, fingers spread, the backs of
## the hands toward the eye.
static func _hand_mesh(look: int) -> ArrayMesh:
	var style: ModelStyle = ModelStyle.new()
	var skin: Color = style.pick("skins", look & 3)
	var sleeve: Color = style.pick("shirts", (look >> 2) & 7)
	var kit: MeshKit = MeshKit.new()
	for sx: float in [-1.0, 1.0]:
		var wrist: Vector3 = Vector3(sx * 0.4, -0.04, -0.62)
		var elbow: Vector3 = Vector3(sx * 0.56, -0.62, -0.4)
		var up: Vector3 = (wrist - elbow).normalized()
		var cuff: Vector3 = wrist.lerp(elbow, 0.42)
		# Sleeve to a closed cuff edge, a little wider than the forearm.
		kit.cylinder(elbow, cuff, 0.05, 0.046, 6, sleeve, true, true)
		kit.cylinder(cuff - up * 0.012, cuff + up * 0.012, 0.05, 0.05, 6, sleeve, true, true)
		# The forearm runs on into the palm, so wrist and hand are one piece.
		kit.cylinder(cuff, wrist + up * 0.02, 0.034, 0.027, 6, skin, true, true)
		# The palm stands on the forearm's line, facing away from the eye;
		# fingers fan out from its top edge.
		var bx: Vector3 = up.cross(Vector3.BACK).normalized()
		var palm: Transform3D = Transform3D(Basis(bx, up, bx.cross(up)), wrist + up * 0.035)
		kit.box(palm, Vector3(0.034, 0.04, 0.016), skin, 0.008)
		for f: int in 4:
			var spread: float = (float(f) - 1.5) * 0.2
			var long: float = 0.05 if f == 0 else (0.062 if f == 3 else 0.068)
			var base: Vector3 = palm * Vector3((float(f) - 1.5) * 0.019, 0.034, 0.0)
			var dir: Vector3 = palm.basis * Vector3(sin(spread * sx), cos(spread), 0.0).normalized()
			kit.cylinder(base, base + dir * long, 0.009, 0.0075, 5, skin, true, true)
		var thumb0: Vector3 = palm * Vector3(sx * -0.03, -0.01, 0.0)
		kit.cylinder(thumb0, thumb0 + palm.basis * Vector3(sx * -0.04, 0.03, -0.006), 0.01, 0.008, 5, skin, true, true)
	return kit.build(false)
