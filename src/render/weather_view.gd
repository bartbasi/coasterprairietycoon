# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Draws the park's weather (DESIGN 16): rain streaks with splashes, wet
## shining paths and a darker, cooler light; soft falling snow with a white
## dusting on everything that faces up; cloud shadows that drift on cloudy
## days; a soft lightning glow in storms. It reads park.weather and never
## changes the park.
##
## Changes fade over FADE_S seconds of game time. The weather clock stops
## while the game is paused, so the rain, the splashes and the clouds stop
## too. With weather off, or on a clear day, the view hides its drops and
## stops touching the materials, so it costs nothing.
##
## Falling drops are one mesh moved on the graphics card
## (shaders/precip.gdshader). Wet ground, splashes, snow cover and cloud
## shadows are drawn by the shared surface shaders
## (shaders/weather.gdshaderinc), driven by a few uniforms set here.

const PRECIP_SHADER: Shader = preload("res://shaders/precip.gdshader")
const LightingView = preload("res://src/render/lighting_view.gd")

## Game seconds a change takes to fade in or out.
const FADE_S: float = 1.5
## Drops in the rain mesh and flakes in the snow mesh.
const RAIN_DROPS: int = 1600
const SNOW_FLAKES: int = 1100
## The drop box is this many times the camera's view height across, and this
## many times it tall.
const BOX_SCALE: float = 2.6
const TALL_SCALE: float = 0.8
## Seconds between lightning glows in a storm, at least and at most.
const FLASH_GAP_MIN: float = 7.0
const FLASH_GAP_MAX: float = 16.0
## Drop colors, sRGB, with their opacity.
const RAIN_TINT: Color = Color(0.88, 0.94, 1.0, 0.55)
const SNOW_TINT: Color = Color(1.0, 1.0, 1.0, 0.95)
## Materials that include the weather uniforms.
const SURFACES: Array[String] = ["solid", "ground", "foliage", "evergreen", "water"]
## Materials that read the mask (snow, and puddles in the rain).
const MASKED: Array[String] = ["solid", "ground", "foliage", "evergreen"]

var park: Park
var lighting: LightingView

## What is shown now, each 0 to 1, fading toward the targets.
var wet: float = 0.0
var rain: float = 0.0
var snowfall: float = 0.0
var snow_cover: float = 0.0
var clouds: float = 0.0
var gloom: float = 0.0
var flash: float = 0.0

var _rain_mi: MeshInstance3D
var _snow_mi: MeshInstance3D
var _rain_mat: ShaderMaterial
var _snow_mat: ShaderMaterial
## The weather clock in seconds. Runs on real time while the game runs, so
## drops fall at the same pace at every game speed, and stops on pause.
var _clock: float = 0.0
var _last_game_s: float = -1.0
var _active: bool = false
var _next_flash: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## What stands on each tile: red a path, green a tree, building or ride. Made
## when the park opens and kept up to date: the snow and the rain's puddles
## read it, and the ground's soft shade along path edges.
var _mask: Image
var _mask_tex: ImageTexture
## True while the ride camera is inside a tunnel (src/render/underground_view.gd):
## no rain or snow falls around the eye.
var sheltered: bool = false


func setup(shown: Park, light: LightingView) -> void:
	park = shown
	lighting = light
	for child: Node in get_children():
		child.queue_free()
	_rain_mat = _precip_material(false)
	_snow_mat = _precip_material(true)
	_rain_mi = _precip_layer("Rain", RAIN_DROPS, _rain_mat, 11)
	_snow_mi = _precip_layer("Snow", SNOW_FLAKES, _snow_mat, 12)
	_rng.seed = 77
	_mask = null
	_mask_tex = null
	_build_mask()
	_next_flash = FLASH_GAP_MIN
	_last_game_s = -1.0
	# A loaded park shows its weather at once, with no fade.
	var t: Dictionary = targets()
	wet = float(t["wet"])
	rain = float(t["rain"])
	snowfall = float(t["snowfall"])
	snow_cover = float(t["snow_cover"])
	clouds = float(t["clouds"])
	gloom = float(t["gloom"])
	flash = 0.0
	_active = true
	_push(Vector3.ZERO, 40.0, 800.0)
	_active = _any()
	if not _active:
		_clear()


## What each effect should be for the park's weather now. All 0 with weather
## off.
func targets() -> Dictionary:
	var out: Dictionary = {"wet": 0.0, "rain": 0.0, "snowfall": 0.0, "snow_cover": 0.0, "clouds": 0.0, "gloom": 0.0}
	if park == null or not park.weather.is_on():
		return out
	var w: Weather = park.weather
	match w.kind:
		Weather.Kind.PARTLY_CLOUDY:
			out["clouds"] = 0.9
		Weather.Kind.OVERCAST:
			out["clouds"] = 0.4
			out["gloom"] = 0.45
		Weather.Kind.LIGHT_RAIN:
			out["clouds"] = 0.3
			out["gloom"] = 0.6
		Weather.Kind.HEAVY_RAIN:
			out["clouds"] = 0.25
			out["gloom"] = 0.8
		Weather.Kind.STORM:
			out["clouds"] = 0.25
			out["gloom"] = 1.0
	if w.raining():
		var strength: float = 1.0 if w.heavy() else 0.5
		if w.snow():
			# Snow days stay bright: less gloom than rain.
			out["snowfall"] = strength
			out["snow_cover"] = 0.55 + 0.45 * strength
			out["gloom"] = float(out["gloom"]) * 0.45
			# Paths look a little wet under the snow.
			out["wet"] = 0.3
		else:
			out["rain"] = strength
			out["wet"] = 0.7 + 0.3 * strength
	return out


## Called by the park view every frame. game_s is the game clock in seconds
## (ticks plus the fraction); it stands still while the game is paused.
## focus is the camera focus and view_m the camera's view height in meters.
## px_per_m is screen pixels per meter.
func update_view(delta: float, game_s: float, focus: Vector3, view_m: float, px_per_m: float) -> void:
	if park == null:
		return
	# An exact compare: the clock grows all game, and a tolerance that grows
	# with it took every frame for a pause once the park was a month old.
	var paused: bool = _last_game_s >= 0.0 and game_s == _last_game_s
	var game_dt: float = clampf(game_s - _last_game_s, 0.0, 2.0) if _last_game_s >= 0.0 else 0.0
	_last_game_s = game_s
	if paused:
		# Frozen, but the drop box still follows a camera that pans.
		if _active:
			_push(focus, view_m, px_per_m)
		return
	var t: Dictionary = targets()
	var on_target: bool = true
	var step: float = game_dt / FADE_S
	for key: String in ["wet", "rain", "snowfall", "snow_cover", "clouds", "gloom"]:
		var now: float = float(get(key))
		var goal: float = float(t[key])
		if not is_equal_approx(now, goal):
			set(key, move_toward(now, goal, step))
			on_target = false
	var want: bool = _any() or not on_target
	if not want:
		if _active:
			_clear()
			_active = false
		return
	_active = true
	_clock += clampf(delta, 0.0, 0.1)
	_lightning(game_dt)
	_push(focus, view_m, px_per_m)


func _any() -> bool:
	return wet + rain + snowfall + snow_cover + clouds + gloom + flash > 0.0005


## A soft lightning glow now and then in a storm, never with reduced motion.
func _lightning(game_dt: float) -> void:
	var storm: bool = park.weather.is_on() and park.weather.kind == Weather.Kind.STORM and not park.weather.snow()
	flash = maxf(0.0, flash - game_dt * 3.0)
	if not storm or ModelStyle.motion() < 0.99:
		flash = 0.0
		return
	_next_flash -= game_dt
	if _next_flash <= 0.0:
		flash = 1.0
		_next_flash = _rng.randf_range(FLASH_GAP_MIN, FLASH_GAP_MAX)


## Paths, scenery, rides or stalls changed in these world chunks: the snow
## mask follows, if there is one. Called by the park view.
func refresh_mask(chunks: Array[Vector2i]) -> void:
	if _mask == null or park == null:
		return
	var w: World = park.world
	for c: Vector2i in chunks:
		for ty: int in range(c.y * World.CHUNK, mini((c.y + 1) * World.CHUNK, w.height)):
			for tx: int in range(c.x * World.CHUNK, mini((c.x + 1) * World.CHUNK, w.width)):
				var v: Vector2i = _mask_value(w, Vector2i(tx, ty))
				_mask.set_pixel(tx, ty, Color8(v.x, v.y, 0))
	_mask_tex.update(_mask)


## Builds the snow mask for the whole map and hands it to the materials.
func _build_mask() -> void:
	var w: World = park.world
	var data: PackedByteArray = PackedByteArray()
	data.resize(w.width * w.height * 2)
	for ty: int in w.height:
		for tx: int in w.width:
			var t: Vector2i = Vector2i(tx, ty)
			if not w.has_elements(t):
				continue
			var v: Vector2i = _mask_value(w, t)
			var i: int = (ty * w.width + tx) * 2
			data[i] = v.x
			data[i + 1] = v.y
	_mask = Image.create_from_data(w.width, w.height, false, Image.FORMAT_RG8, data)
	_mask_tex = ImageTexture.create_from_image(_mask)
	var size: Vector2 = Vector2(w.width, w.height) * World.TILE
	for kind: String in MASKED:
		var m: ShaderMaterial = ModelStyle.shared(kind)
		m.set_shader_parameter("w_mask", _mask_tex)
		m.set_shader_parameter("w_mask_rect", Vector4(0.0, 0.0, 1.0 / size.x, 1.0 / size.y))


## Path (0 or 255) and shelter (0 or 255) for one tile.
static func _mask_value(w: World, t: Vector2i) -> Vector2i:
	var path: int = 0
	var shelter: int = 0
	for e: Dictionary in w.elements_at(t):
		match int(e["kind"]):
			World.EL_PATH:
				path = 255
			World.EL_SCENERY, World.EL_STALL, World.EL_RIDE:
				shelter = 255
	return Vector2i(path, shelter)


## Sends the state to the materials, the drop meshes and the light.
func _push(focus: Vector3, view_m: float, px_per_m: float) -> void:
	for kind: String in SURFACES:
		var m: ShaderMaterial = ModelStyle.shared(kind)
		m.set_shader_parameter("w_wet", wet)
		m.set_shader_parameter("w_rain", rain)
		m.set_shader_parameter("w_snow", snow_cover)
		m.set_shader_parameter("w_clouds", clouds)
		m.set_shader_parameter("w_time", _clock)
	var box: float = maxf(view_m * BOX_SCALE, 20.0)
	var tall: float = maxf(view_m * TALL_SCALE, 8.0)
	var px: float = 1.0 / maxf(px_per_m, 0.001)
	for pair: Array in [[_rain_mi, _rain_mat, rain], [_snow_mi, _snow_mat, snowfall]]:
		var mi: MeshInstance3D = pair[0]
		var mat: ShaderMaterial = pair[1]
		var amount: float = float(pair[2])
		mi.visible = amount > 0.001 and not sheltered
		if not mi.visible:
			continue
		mat.set_shader_parameter("center", focus)
		mat.set_shader_parameter("box", box)
		mat.set_shader_parameter("tall", tall)
		mat.set_shader_parameter("amount", amount)
		mat.set_shader_parameter("w_time", _clock)
		# Drops catch less light at night.
		var tint: Color = RAIN_TINT if mat == _rain_mat else SNOW_TINT
		mat.set_shader_parameter("tint", Color(tint.r, tint.g, tint.b, tint.a * (1.0 - 0.5 * ModelStyle.night())))
		if mat == _rain_mat:
			# About 44 px long and 2 px wide on screen at any zoom.
			mat.set_shader_parameter("drop_len", 44.0 * px)
			mat.set_shader_parameter("drop_w", 1.5 * px)
		else:
			mat.set_shader_parameter("drop_w", 3.6 * px)
	if lighting != null:
		lighting.set_weather(gloom, flash)


## Weather off or clear: hide the drops and zero the uniforms once.
func _clear() -> void:
	for kind: String in SURFACES:
		var m: ShaderMaterial = ModelStyle.shared(kind)
		for key: String in ["w_wet", "w_rain", "w_snow", "w_clouds"]:
			m.set_shader_parameter(key, 0.0)
	if _rain_mi != null:
		_rain_mi.visible = false
		_snow_mi.visible = false
	if lighting != null:
		lighting.set_weather(0.0, 0.0)


func _precip_material(is_snow: bool) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = PRECIP_SHADER
	m.set_shader_parameter("snow", 1.0 if is_snow else 0.0)
	if is_snow:
		m.set_shader_parameter("tint", SNOW_TINT)
		m.set_shader_parameter("slant", Vector2(0.06, 0.03))
	else:
		m.set_shader_parameter("tint", RAIN_TINT)
		m.set_shader_parameter("slant", Vector2(0.3, 0.15))
	return m


## One quad per drop. Each quad's corners share a seed point in a unit box
## (the vertex), a random number in red (which drops show at a given amount)
## and a corner in UV.
func _precip_layer(label: String, count: int, mat: ShaderMaterial, seed_value: int) -> MeshInstance3D:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var verts: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	verts.resize(count * 4)
	uvs.resize(count * 4)
	cols.resize(count * 4)
	idx.resize(count * 6)
	var corners: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]
	for i: int in count:
		var s: Vector3 = Vector3(rng.randf(), rng.randf(), rng.randf())
		var r: float = rng.randf()
		for k: int in 4:
			verts[i * 4 + k] = s
			uvs[i * 4 + k] = corners[k]
			cols[i * 4 + k] = Color(r, 0.0, 0.0, 1.0)
		var b: int = i * 4
		var tri: PackedInt32Array = PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3])
		for k: int in 6:
			idx[i * 6 + k] = tri[k]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# The drops are placed in the shader, anywhere near the camera.
	mesh.custom_aabb = AABB(Vector3(-100000, -1000, -100000), Vector3(200000, 3000, 200000))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi
