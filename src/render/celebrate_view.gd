# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## The win moment: confetti falls over what the camera sees, balloons rise
## from the park gate, a gleam flashes over the gate, and a few small bursts
## go up through the fireworks view. ParkView.celebrate() starts it. It runs
## on real seconds, so it plays even with the game paused, and it ends by
## itself after DURATION seconds. With reduced motion there is less of
## everything, the confetti does not tumble, and the gleam only fades.
## Only a picture: it reads nothing from the simulation.

const Palette = preload("res://src/models/trains/train_palette.gd")
const DURATION: float = 7.0
const CONFETTI_COLORS: Array[String] = ["red", "gold", "mint", "sky", "violet", "pink"]
const PER_COLOR: int = 110
const BALLOONS: int = 18
## Seconds after the start when each small burst goes up.
const BURST_AT: Array[float] = [0.3, 0.9, 1.5, 2.2, 3.0]
const BURST_COLORS: Array[Color] = [Color("ffb21a"), Color("ff2438"), Color("2a8cff"), Color("22f060"), Color("a24cff")]

var _style: ModelStyle
var _t: float = -1.0
var _motion: float = 1.0
var _center: Vector3 = Vector3.ZERO
var _gate: Vector3 = Vector3.ZERO
var _span: float = 40.0
## Everything is drawn this much bigger when the camera is far out, so the
## moment reads at the starting zoom too.
var _size: float = 1.0
var _buffer: PackedFloat32Array = PackedFloat32Array()
## The headless test runner keeps no MultiMesh buffers, so it is fed one
## piece at a time there.
var _bulk: bool = DisplayServer.get_name() != "headless"
var _confetti: Array[MultiMeshInstance3D] = []
## Per piece: start x, start z, fall speed, delay, spin speed, spin axis.
var _pieces: Array[PackedFloat32Array] = []
var _axes: Array[PackedVector3Array] = []
var _balloons: Array[Node3D] = []
var _balloon_v: PackedVector3Array = PackedVector3Array()
var _gleam: MeshInstance3D
var _gleam_mat: StandardMaterial3D
var _bursts_left: int = 0
## Fires one small burst: (kind, color, position, size, seed). Set by the park
## view to its fireworks view.
var launch: Callable = Callable()


func setup(style: ModelStyle) -> void:
	_style = style
	for c: Node in get_children():
		c.queue_free()
	_confetti.clear()
	_balloons.clear()
	for key: String in CONFETTI_COLORS:
		var kit: MeshKit = MeshKit.new()
		var col: Color = ModelStyle.gloss(Palette.color(key))
		var a: Vector3 = Vector3(-0.2, 0.0, -0.12)
		var b: Vector3 = Vector3(0.2, 0.0, -0.12)
		var c3: Vector3 = Vector3(0.2, 0.0, 0.12)
		var d: Vector3 = Vector3(-0.2, 0.0, 0.12)
		kit.quad_flat(a, b, c3, d, col, Vector3.UP)
		kit.quad_flat(a, b, c3, d, col, Vector3.DOWN)
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kit.build()
		mm.instance_count = PER_COLOR
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = style.material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visible = false
		add_child(mmi)
		_confetti.append(mmi)
	var keys: Array[String] = ["red", "gold", "sky", "mint", "pink", "violet"]
	for i: int in BALLOONS:
		var node: MeshInstance3D = MeshInstance3D.new()
		node.mesh = _balloon_mesh(keys[i % keys.size()])
		node.material_override = style.material()
		node.visible = false
		add_child(node)
		_balloons.append(node)
	_gleam = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_gleam.mesh = quad
	_gleam_mat = StandardMaterial3D.new()
	_gleam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gleam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_gleam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_gleam_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_gleam_mat.billboard_keep_scale = true
	_gleam_mat.no_depth_test = true
	_gleam_mat.albedo_texture = _gleam_texture()
	_gleam.material_override = _gleam_mat
	_gleam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gleam.visible = false
	add_child(_gleam)


## Starts the moment. center is the middle of what the camera sees, span about
## how wide that is in meters, gate where the park gate stands, motion 1 for
## full motion and less for reduced motion. Starting again restarts it.
func start(center: Vector3, span: float, gate: Vector3, motion: float) -> void:
	if _style == null:
		setup(ModelStyle.new())
	_t = 0.0
	_motion = clampf(motion, 0.0, 1.0)
	_center = center
	_gate = gate
	_span = clampf(span, 16.0, 160.0)
	_size = clampf(_span / 30.0, 1.0, 4.0)
	_bursts_left = BURST_AT.size() if _motion > 0.5 else 2
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	_pieces.clear()
	_axes.clear()
	var shown: int = PER_COLOR if _motion > 0.5 else PER_COLOR / 2
	for mmi: MultiMeshInstance3D in _confetti:
		var data: PackedFloat32Array = PackedFloat32Array()
		var axes: PackedVector3Array = PackedVector3Array()
		for i: int in PER_COLOR:
			data.append_array([rng.randf_range(-0.5, 0.5) * _span, rng.randf_range(-0.5, 0.5) * _span, rng.randf_range(3.0, 5.0), rng.randf_range(0.0, 1.6), rng.randf_range(2.0, 6.0), rng.randf()])
			axes.append(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized())
		_pieces.append(data)
		_axes.append(axes)
		mmi.multimesh.visible_instance_count = shown
		mmi.visible = true
	_balloon_v.clear()
	for i: int in _balloons.size():
		var b: Node3D = _balloons[i]
		b.visible = i < (BALLOONS if _motion > 0.5 else BALLOONS / 2)
		b.position = _gate + Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(0.0, 1.5), rng.randf_range(-3.0, 3.0)) * _size
		b.scale = Vector3.ONE * _size
		_balloon_v.append(Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(2.2, 3.4), rng.randf_range(-0.8, 0.8)) * _size)
	_gleam.visible = true
	_gleam.position = _gate + Vector3(0.0, 4.0 + 3.0 * _size, 0.0)


func is_running() -> bool:
	return _t >= 0.0


## Moves everything on by delta real seconds. tick is the park's tick, for
## the bursts (the fireworks view runs on game time).
func update(delta: float, tick: int) -> void:
	if _t < 0.0:
		return
	_t += maxf(delta, 0.0)
	if _t >= DURATION:
		stop()
		return
	_update_confetti()
	_update_balloons(delta)
	_update_gleam()
	var fired: int = (BURST_AT.size() if _motion > 0.5 else 2) - _bursts_left
	if _bursts_left > 0 and _t >= BURST_AT[fired] and launch.is_valid():
		var k: int = fired
		var side: Vector3 = Vector3(sin(float(k) * 2.4), 0.0, cos(float(k) * 2.4)) * _span * 0.22
		launch.call("peony" if k % 2 == 0 else "ring", BURST_COLORS[k % BURST_COLORS.size()], _center + side + Vector3(0.0, 22.0 + 3.0 * float(k % 3), 0.0), 5.0, 77 + k, tick)
		_bursts_left -= 1


## Hides everything at once.
func stop() -> void:
	_t = -1.0
	for mmi: MultiMeshInstance3D in _confetti:
		mmi.visible = false
	for b: Node3D in _balloons:
		b.visible = false
	if _gleam != null:
		_gleam.visible = false


## Every piece is written into the MultiMesh buffer in one go per color,
## which is far cheaper than one call per piece.
func _update_confetti() -> void:
	var top: float = _center.y + 12.0 + 14.0 * _size
	var fade: float = 1.0 if _t < DURATION - 1.0 else maxf(DURATION - _t, 0.0)
	for c: int in _confetti.size():
		var mm: MultiMesh = _confetti[c].multimesh
		var data: PackedFloat32Array = _pieces[c]
		var axes: PackedVector3Array = _axes[c]
		_buffer.resize(mm.instance_count * 12)
		for i: int in mm.instance_count:
			var o: int = i * 6
			var t: float = maxf(_t - data[o + 3], 0.0)
			var fall: float = data[o + 2] * (0.6 + 0.4 * _motion) * _size
			var y: float = maxf(top - fall * t, _center.y - 40.0)
			var sway: float = sin(t * 1.7 + data[o + 5] * TAU) * 1.2 * _motion * _size
			var turn: float = data[o + 4] * t * _motion + data[o + 5] * TAU
			var b: Basis = Basis(axes[i], turn).scaled(Vector3.ONE * (fade * _size))
			var k: int = i * 12
			_buffer[k] = b.x.x
			_buffer[k + 1] = b.y.x
			_buffer[k + 2] = b.z.x
			_buffer[k + 3] = _center.x + data[o] + sway
			_buffer[k + 4] = b.x.y
			_buffer[k + 5] = b.y.y
			_buffer[k + 6] = b.z.y
			_buffer[k + 7] = y
			_buffer[k + 8] = b.x.z
			_buffer[k + 9] = b.y.z
			_buffer[k + 10] = b.z.z
			_buffer[k + 11] = _center.z + data[o + 1]
		if _bulk:
			mm.buffer = _buffer
		else:
			for i: int in mm.instance_count:
				var k: int = i * 12
				mm.set_instance_transform(i, Transform3D(Vector3(_buffer[k], _buffer[k + 4], _buffer[k + 8]), Vector3(_buffer[k + 1], _buffer[k + 5], _buffer[k + 9]), Vector3(_buffer[k + 2], _buffer[k + 6], _buffer[k + 10]), Vector3(_buffer[k + 3], _buffer[k + 7], _buffer[k + 11])))


func _update_balloons(delta: float) -> void:
	for i: int in _balloons.size():
		var b: Node3D = _balloons[i]
		if not b.visible:
			continue
		var v: Vector3 = _balloon_v[i]
		b.position += Vector3(v.x * 0.5 + sin(_t * 1.3 + float(i)) * 0.4 * _motion, v.y, v.z * 0.5) * delta * (0.6 + 0.4 * _motion)
		b.rotation = Vector3(0.0, 0.0, sin(_t * 1.8 + float(i)) * 0.12 * _motion)


## A gleam that grows and fades in the first second and a half.
func _update_gleam() -> void:
	var k: float = clampf(_t / 1.5, 0.0, 1.0)
	_gleam.visible = k < 1.0
	if not _gleam.visible:
		return
	var grow: float = (lerpf(5.0, 12.0, k) if _motion > 0.5 else 8.0) * _size
	_gleam.scale = Vector3.ONE * grow
	var a: float = sin(PI * k)
	_gleam_mat.albedo_color = Color(1.0, 0.95, 0.75, a * (0.9 if _motion > 0.5 else 0.6))
	_gleam.rotation = Vector3(0.0, 0.0, k * 0.6 * _motion)


## A round balloon with a knot and a short string, about 1 m tall.
func _balloon_mesh(key: String) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var col: Color = ModelStyle.gloss(Palette.color(key))
	kit.sphere(Vector3(0.0, 1.3, 0.0), 0.42, col, 10, 7, true, Vector3(1.0, 1.18, 1.0))
	kit.cylinder(Vector3(0.0, 0.8, 0.0), Vector3(0.0, 0.88, 0.0), 0.04, 0.09, 6, col)
	kit.cylinder(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.8, 0.0), 0.012, 0.012, 4, ModelStyle.matte(Color(0.9, 0.9, 0.9)), false, false)
	return kit.build()


## A soft four pointed star of light, drawn once into a small texture.
static func _gleam_texture() -> ImageTexture:
	var n: int = 64
	var img: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in n:
		for x: int in n:
			var p: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / float(n) * 2.0 - Vector2.ONE
			var r: float = p.length()
			var core: float = clampf(1.0 - r * 2.2, 0.0, 1.0)
			var rays: float = maxf(clampf(1.0 - absf(p.x) * 14.0, 0.0, 1.0) * clampf(1.0 - absf(p.y), 0.0, 1.0), clampf(1.0 - absf(p.y) * 14.0, 0.0, 1.0) * clampf(1.0 - absf(p.x), 0.0, 1.0))
			var halo: float = clampf(1.0 - r, 0.0, 1.0) * 0.35
			var v: float = clampf(core + rays + halo * halo * 2.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, v))
	return ImageTexture.create_from_image(img)
