# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Draws fireworks (DESIGN 19). Only the picture: the show, its timing and
## its editor live elsewhere and call launch() when a cue fires.
##
## Every spark is one instance in a fixed pool (SPARK_CAP), written once at
## launch; shaders/firework_spark.gdshader moves it on the GPU from then on
## (drag, gravity, a glowing trail, its colors over its life). When the pool
## is full the oldest sparks are reused, so a busy show never grows past the
## cap. Each burst leaves a few smoke puffs (SMOKE_CAP) that every burst
## nearby lights up, and gives a flash of light on the park and the water
## through the shared night light (shaders/night_light.gdshaderinc).
##
## Time is game time: update_view() takes the park's tick, so a pause freezes
## the sky and 4x plays a burst in a quarter of the time (DESIGN 19.5).
## Reduce motion turns strobes and crackle into a soft glow and the flash
## into a gentle lift (no strobe).

const SPARK_SHADER: Shader = preload("res://shaders/firework_spark.gdshader")
const SMOKE_SHADER: Shader = preload("res://shaders/firework_smoke.gdshader")
## The shell kinds DESIGN 19.2 names, each with its own shape.
const KINDS: Array[String] = ["peony", "ring", "willow", "crackle", "comet", "palm", "strobe", "fountain"]
## The most sparks and smoke puffs drawn at once.
const SPARK_CAP: int = 6144
const SMOKE_CAP: int = 256
## A shell's size is its nominal radius in meters (Fireworks.BURST_SIZE);
## it is drawn this much bigger, so a high peony fills a good part of the
## park from the park camera.
const SIZE_SCALE: float = 1.6
const SIZE_ADD: float = 4.0
## Looks, sent to the shader in the color alpha (look / 4).
const LOOK_PLAIN: int = 0
const LOOK_CRACKLE: int = 1
const LOOK_STROBE: int = 2
const LOOK_LIFT: int = 3
const LOOK_HEAD: int = 4
## Seconds a shell climbs before it bursts, per 10 m of height.
const RISE_PER_10M: float = 0.32
const GRAVITY: float = 9.8
## Materials the flash lights (and the smoke, which reads it too).
const FLASH_ON: Array[String] = ["solid", "ground", "foliage", "evergreen", "water"]

var _sparks: MultiMeshInstance3D
var _smoke: MultiMeshInstance3D
var _spark_mat: ShaderMaterial
var _smoke_mat: ShaderMaterial
var _next_spark: int = 0
## Low graphics (set_low()): every other spark is skipped and the pool draws
## half its size, so a show costs half as much.
var _spark_limit: int = SPARK_CAP
var _spark_skip: bool = false
var _spark_n: int = 0
## Game second when the last spark launched so far goes out.
var _busy_until: float = -1.0e9
## Game second when the last smoke puff has faded.
var _smoke_until: float = -1.0e9
## Each spark's start time, life and start velocity, kept on the CPU too, so
## the view can count live sparks and tests can read shapes.
var spark_start: PackedFloat32Array = PackedFloat32Array()
var spark_life: PackedFloat32Array = PackedFloat32Array()
var spark_velocity: PackedVector3Array = PackedVector3Array()
var _next_smoke: int = 0
## Bursts still flashing: [time s, position, color, strength].
var _flashes: Array[Array] = []
var _now: float = 0.0
var _motion: float = 1.0
var _flash_set: bool = false
## Ground height at (x, z), so shells climb from the land. Set by the park
## view; without it shells start at y 0.
var ground: Callable = Callable()


func _ready() -> void:
	if _sparks == null:
		setup()


## Builds the pools. Safe to call again: it clears the sky.
func setup() -> void:
	for child: Node in get_children():
		child.queue_free()
	_spark_mat = ShaderMaterial.new()
	_spark_mat.shader = SPARK_SHADER
	_smoke_mat = ShaderMaterial.new()
	_smoke_mat.shader = SMOKE_SHADER
	_sparks = _pool("Sparks", SPARK_CAP, _spark_mat)
	_sparks.multimesh.visible_instance_count = _spark_limit
	_smoke = _pool("Smoke", SMOKE_CAP, _smoke_mat)
	_next_spark = 0
	_busy_until = -1.0e9
	_smoke_until = -1.0e9
	_next_smoke = 0
	spark_start.resize(SPARK_CAP)
	spark_start.fill(0.0)
	spark_life.resize(SPARK_CAP)
	spark_life.fill(0.0)
	spark_velocity.resize(SPARK_CAP)
	spark_velocity.fill(Vector3.ZERO)
	_flashes.clear()
	_clear_flash()


## Game seconds from a tick and the fraction of the next tick.
static func game_seconds(tick: int, fraction: float) -> float:
	return (float(tick) + fraction) / float(SimClock.TICKS_PER_SECOND)


## Fires one shell. kind is one of KINDS; colors are sRGB; position is where
## it bursts, in world meters (for a fountain, the spot on the ground); size
## is the burst radius in meters; seed_value picks the small random
## differences; tick is the park tick it was launched on. The shell climbs
## from the ground below position and bursts on arrival.
func launch(shell_kind: String, color_a: Color, color_b: Color, position_m: Vector3, size: float, seed_value: int, tick: int) -> void:
	if _sparks == null:
		setup()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var t0: float = game_seconds(tick, 0.0)
	var r: float = clampf(size * SIZE_SCALE + SIZE_ADD, 4.0, 64.0)
	var ca: Color = color_a.srgb_to_linear()
	# A pale second color with a strong first one would wash the shell out
	# to white, so it keeps the first.
	var cb: Color = (color_a if color_b.s < 0.15 and color_a.s > 0.3 else color_b).srgb_to_linear()
	var kind: String = shell_kind if KINDS.has(shell_kind) else "peony"
	if kind == "fountain":
		_fountain(rng, t0, position_m, r, ca, cb)
		return
	var gy: float = float(ground.call(position_m.x, position_m.z)) if ground.is_valid() else 0.0
	var pad: Vector3 = Vector3(position_m.x, minf(gy, position_m.y - 4.0), position_m.z)
	var rise: float = (position_m.y - pad.y) / 10.0 * RISE_PER_10M + 0.4
	_lift(rng, t0, pad, position_m, rise, kind == "comet", ca)
	if kind == "comet":
		_flash(t0 + rise, position_m, ca, 0.5)
		return
	var tb: float = t0 + rise
	match kind:
		"ring":
			_ring(rng, tb, position_m, r, ca, cb)
		"willow":
			_willow(rng, tb, position_m, r, ca, cb)
		"crackle":
			_sphere(rng, tb, position_m, r, 110, ca, cb, 2.0, LOOK_CRACKLE, 0.22)
		"palm":
			_palm(rng, tb, position_m, r, ca, cb)
		"strobe":
			_strobe(rng, tb, position_m, r, ca, cb)
		_:
			_sphere(rng, tb, position_m, r, 150, ca, cb, 2.2, LOOK_PLAIN, 0.32)
	_puffs(rng, tb, position_m, r, ca)
	_flash(tb, position_m, ca, 1.0 if kind != "strobe" else 0.5)


## Per frame: the clock for the sparks and the flash of light on the park.
## tick and fraction are the park's; motion is 1, or less with reduce motion.
func update_view(tick: int, fraction: float, motion: float) -> void:
	set_time(game_seconds(tick, fraction), motion)


## Same as update_view(), with game seconds.
func set_time(now: float, motion: float) -> void:
	if _sparks == null:
		return
	_now = now
	_motion = motion
	_spark_mat.set_shader_parameter("now", now)
	_spark_mat.set_shader_parameter("motion", motion)
	_smoke_mat.set_shader_parameter("now", now)
	# An empty sky draws nothing: the pools are never culled, and their
	# idle quads still cost the graphics chip every frame.
	_sparks.visible = in_air()
	_smoke.visible = now <= _smoke_until
	_update_flash()


## True while a shell is climbing, bursting or fading, so the camera keeps
## room for the sky.
func in_air() -> bool:
	return _sparks != null and _now <= _busy_until + 1.0


## How many sparks the pool holds (the cap) and how many are still alive.
func spark_cap() -> int:
	return SPARK_CAP


func live_sparks() -> int:
	if _sparks == null:
		return 0
	var n: int = 0
	for i: int in SPARK_CAP:
		var t: float = _now - spark_start[i]
		if spark_life[i] > 0.0 and t >= 0.0 and t <= spark_life[i]:
			n += 1
	return n


# Shell shapes ---------------------------------------------------------------

## The rising shell: a dim warm spark that climbs to the burst point, with a
## few embers falling off behind it. A comet is only this, bright.
func _lift(rng: RandomNumberGenerator, t0: float, from: Vector3, to: Vector3, rise: float, comet: bool, c: Color) -> void:
	var k: float = 0.6
	# Start speed so that with drag k and gravity it arrives at the top.
	var h: float = to.y - from.y
	var e: float = exp(-k * rise)
	var a: float = (1.0 - e) / k
	var vy: float = (h + GRAVITY * (rise / k - a / k)) / a
	var vx: float = (to.x - from.x) / a
	var vz: float = (to.z - from.z) / a
	var head: Color = c if comet else Color(1.0, 0.62, 0.22)
	_spark(t0, rise, from, Vector3(vx, vy, vz), k, GRAVITY, 0.55 if comet else 0.36, 0.7 if comet else 0.5, head, c, LOOK_HEAD if comet else LOOK_LIFT, rng.randf())
	var embers: int = 16 if comet else 10
	for i: int in embers:
		var ts: float = rise * float(i) / float(embers)
		var e2: float = exp(-k * ts)
		var a2: float = (1.0 - e2) / k
		var p: Vector3 = from + Vector3(vx, vy, vz) * a2 - Vector3(0.0, GRAVITY * (ts / k - a2 / k), 0.0)
		var drift: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 1.0), rng.randf_range(-1.0, 1.0))
		_spark(t0 + ts, 0.9 + rng.randf() * 0.6, p, drift, 2.0, 3.0, 0.18 if comet else 0.13, 0.3, head, head, LOOK_LIFT, rng.randf())


## A round burst: sparks spread evenly over a sphere.
func _sphere(rng: RandomNumberGenerator, tb: float, at: Vector3, r: float, count: int, ca: Color, cb: Color, life: float, look: int, trail: float) -> void:
	var k: float = 1.6
	var speed: float = r * k * 1.05
	for i: int in count:
		var d: Vector3 = _fib_dir(i, count, rng.randf() * 0.25)
		var v: Vector3 = d * speed * rng.randf_range(0.9, 1.08)
		_spark(tb, life * rng.randf_range(0.85, 1.1), at, v, k, 2.5, 0.28, trail, ca, cb, look, rng.randf())


## A flat ring, tilted a little toward the camera's side.
func _ring(rng: RandomNumberGenerator, tb: float, at: Vector3, r: float, ca: Color, cb: Color) -> void:
	var k: float = 1.6
	var tilt: Basis = Basis(Vector3(1, 0, 0), rng.randf_range(0.6, 1.2)) * Basis(Vector3.UP, rng.randf() * TAU)
	var n: int = 90
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		var v: Vector3 = tilt * Vector3(cos(a), 0.0, sin(a)) * r * k * 1.05
		_spark(tb, 2.0, at, v, k, 1.5, 0.34, 0.22, ca, cb, LOOK_PLAIN, rng.randf())
	# A small bright heart in the middle.
	_sphere(rng, tb, at, r * 0.25, 20, cb, ca, 1.2, LOOK_PLAIN, 0.12)


## A willow: slow sparks with long trails that droop and hang.
func _willow(rng: RandomNumberGenerator, tb: float, at: Vector3, r: float, ca: Color, cb: Color) -> void:
	var k: float = 1.1
	var n: int = 170
	for i: int in n:
		var d: Vector3 = _fib_dir(i, n, 0.2)
		var v: Vector3 = d * r * k * 0.95 * rng.randf_range(0.9, 1.05)
		_spark(tb, 5.0 * rng.randf_range(0.9, 1.1), at, v, k, 5.0, 0.3, 1.3, ca, cb, LOOK_PLAIN, rng.randf())


## A palm: a few thick arms, each a line of sparks with long trails.
func _palm(rng: RandomNumberGenerator, tb: float, at: Vector3, r: float, ca: Color, cb: Color) -> void:
	var k: float = 1.2
	var arms: int = 10
	for j: int in arms:
		var d: Vector3 = _fib_dir(j, arms, rng.randf()) * Vector3(1.0, 0.5, 1.0) + Vector3(0.0, 0.45, 0.0)
		d = d.normalized()
		for i: int in 14:
			var f: float = 0.45 + 0.6 * float(i) / 13.0
			var v: Vector3 = d * r * k * 1.1 * f + Vector3(rng.randf_range(-0.4, 0.4), 0.0, rng.randf_range(-0.4, 0.4))
			_spark(tb, 3.2, at, v, k, 5.5, 0.6 - 0.02 * float(i), 0.9, ca, cb, LOOK_PLAIN, rng.randf())


## A strobe: points that spread, hang and blink slowly.
func _strobe(rng: RandomNumberGenerator, tb: float, at: Vector3, r: float, ca: Color, _cb: Color) -> void:
	var k: float = 2.4
	for i: int in 36:
		var d: Vector3 = _fib_dir(i, 36, rng.randf() * 0.4)
		var v: Vector3 = d * r * k * rng.randf_range(0.6, 1.0)
		var white: Color = ca.lerp(Color.WHITE, 0.7)
		_spark(tb, 3.2, at, v, k, 0.8, 0.3, 0.02, white, white, LOOK_STROBE, rng.randf())


## A ground fountain: a spray of sparks for 4 s.
func _fountain(rng: RandomNumberGenerator, t0: float, at: Vector3, r: float, ca: Color, cb: Color) -> void:
	var n: int = 180
	var speed: float = clampf(r, 3.0, 12.0) * 1.4
	for i: int in n:
		var ts: float = 4.0 * float(i) / float(n)
		var a: float = rng.randf() * TAU
		var spread: float = rng.randf_range(0.0, 0.32)
		var v: Vector3 = Vector3(cos(a) * spread, 1.0, sin(a) * spread).normalized() * speed * rng.randf_range(0.8, 1.05)
		_spark(t0 + ts, 1.3, at + Vector3(0, 0.3, 0), v, 0.8, GRAVITY, 0.14, 0.1, ca.lerp(Color.WHITE, 0.3), cb, LOOK_PLAIN, rng.randf())
	for f: int in 4:
		_flash(t0 + float(f), at + Vector3(0, 2.0, 0), ca, 0.25)


## Smoke left where a shell burst: a few soft puffs that drift with the wind.
func _puffs(rng: RandomNumberGenerator, tb: float, at: Vector3, r: float, c: Color) -> void:
	var mm: MultiMesh = _smoke.multimesh
	for i: int in 4:
		var off: Vector3 = Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.35, 0.25), rng.randf_range(-0.45, 0.45)) * r
		var drift: Vector3 = Vector3(0.9, 0.25, 0.5) * rng.randf_range(0.6, 1.2)
		var basis: Basis = Basis(drift, Vector3(tb, 9.0, r * rng.randf_range(0.8, 1.15)), Vector3.ZERO)
		_smoke_until = maxf(_smoke_until, tb + 9.0 + 1.0)
		mm.set_instance_transform(_next_smoke, Transform3D(basis, at + off))
		mm.set_instance_color(_next_smoke, c)
		_next_smoke = (_next_smoke + 1) % SMOKE_CAP


# Pieces ---------------------------------------------------------------------

## Low graphics on or off.
func set_low(low: bool) -> void:
	_spark_skip = low
	_spark_limit = SPARK_CAP / 2 if low else SPARK_CAP
	_next_spark = _next_spark % _spark_limit
	if _sparks != null:
		_sparks.multimesh.visible_instance_count = _spark_limit


func _spark(t: float, life: float, p0: Vector3, v0: Vector3, drag: float, gravity: float, size: float, trail: float, ca: Color, cb: Color, look: int, rand: float) -> void:
	_spark_n += 1
	_busy_until = maxf(_busy_until, t + life)
	if _spark_skip and _spark_n % 2 == 0:
		return
	var mm: MultiMesh = _sparks.multimesh
	var basis: Basis = Basis(v0, Vector3(t, life, drag), Vector3(gravity, size, trail))
	mm.set_instance_transform(_next_spark, Transform3D(basis, p0))
	mm.set_instance_color(_next_spark, Color(ca.r, ca.g, ca.b, float(look) / 4.0))
	mm.set_instance_custom_data(_next_spark, Color(cb.r, cb.g, cb.b, rand))
	spark_start[_next_spark] = t
	spark_life[_next_spark] = life
	spark_velocity[_next_spark] = v0
	_next_spark = (_next_spark + 1) % _spark_limit


## Evenly spread directions on a sphere (a Fibonacci spiral), with a little
## jitter so no two bursts match.
static func _fib_dir(i: int, n: int, jitter: float) -> Vector3:
	var y: float = 1.0 - 2.0 * (float(i) + 0.5) / float(n)
	var rr: float = sqrt(maxf(1.0 - y * y, 0.0))
	var a: float = float(i) * 2.39996 + jitter * 6.0
	return Vector3(cos(a) * rr, y, sin(a) * rr).normalized()


func _flash(t: float, at: Vector3, c: Color, strength: float) -> void:
	_flashes.append([t, at, c, strength])
	if _flashes.size() > 24:
		_flashes.pop_front()


## The light of the bursts on the park: the four strongest bursts now
## glowing, each in its own color, so the ground, paths and water show pools
## of the colors above them. A burst's light rises in a blink and lasts
## about as long as its sparks (slower and softer with reduce motion, so it
## never strobes).
func _update_flash() -> void:
	# The list is never pruned by time (it holds the last 24 bursts), so a
	# preview that scrubs back in time still finds its light.
	var lights: Array[Array] = []
	var soft: bool = _motion < 0.5
	for f: Array in _flashes:
		var age: float = _now - float(f[0])
		if age > 4.0 or age < 0.0:
			continue
		var rise: float = smoothstep(0.0, 0.25 if soft else 0.05, age)
		var fall: float = exp(-age * (0.8 if soft else 1.0))
		var s: float = float(f[3]) * rise * fall * (0.45 if soft else 1.0)
		if s > 0.002:
			lights.append([s, f[1], f[2]])
	if lights.is_empty():
		_clear_flash()
		return
	lights.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var more: PackedVector4Array = PackedVector4Array()
	var more_col: PackedVector3Array = PackedVector3Array()
	more.resize(3)
	more_col.resize(3)
	for i: int in range(1, mini(lights.size(), 4)):
		more[i - 1] = _light_vec(lights[i])
		more_col[i - 1] = _light_col(lights[i])
	var v: Vector4 = _light_vec(lights[0])
	var c3: Vector3 = _light_col(lights[0])
	for kind: String in FLASH_ON:
		var m: ShaderMaterial = ModelStyle.shared(kind)
		m.set_shader_parameter("burst_light", v)
		m.set_shader_parameter("burst_color", c3)
		m.set_shader_parameter("burst_more", more)
		m.set_shader_parameter("burst_more_color", more_col)
	_smoke_mat.set_shader_parameter("burst_light", v)
	_smoke_mat.set_shader_parameter("burst_color", c3)
	_flash_set = true


static func _light_vec(l: Array) -> Vector4:
	var p: Vector3 = l[1]
	return Vector4(p.x, p.y, p.z, float(l[0]) * 1.4)


## Full strength color, so a red burst lights the ground red.
static func _light_col(l: Array) -> Vector3:
	var c: Color = l[2]
	var top: float = maxf(c.r, maxf(c.g, c.b))
	return Vector3(c.r, c.g, c.b) / maxf(top, 0.05)


## A view that goes away leaves no burst light on the shared materials.
func _exit_tree() -> void:
	_clear_flash()


func _clear_flash() -> void:
	if not _flash_set:
		return
	var none: PackedVector4Array = PackedVector4Array()
	none.resize(3)
	for kind: String in FLASH_ON:
		ModelStyle.shared(kind).set_shader_parameter("burst_light", Vector4.ZERO)
		ModelStyle.shared(kind).set_shader_parameter("burst_more", none)
	if _smoke_mat != null:
		_smoke_mat.set_shader_parameter("burst_light", Vector4.ZERO)
	_flash_set = false


func _pool(label: String, count: int, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.get_mesh_arrays())
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	# Instances carry numbers, not real transforms, so give the pool a big
	# box of its own: it is never culled.
	mm.custom_aabb = AABB(Vector3(-4000, -200, -4000), Vector3(8000, 1400, 8000))
	for i: int in count:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-1000.0, 0.0, 1.0), Vector3.ZERO), Vector3.ZERO))
		mm.set_instance_color(i, Color(0, 0, 0, 0))
		mm.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = label
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = mm.custom_aabb
	add_child(mmi)
	return mmi
