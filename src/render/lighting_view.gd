# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## Sun, sky and the night glow of lamps. There is no ambient light from the
## environment: the shared light function adds the sky and ground fill
## (shaders/bright_light.gdshaderinc), so the shade stays colorful.
##
## By night, lamps, stalls and rides light what is around them through a
## small light map (shaders/night_light.gdshaderinc), so there is no real
## light per lamp to pay for: warm pools on the ground, color on the rides
## next to them and wavering reflections in the water.

const SKY_SHADER: Shader = preload("res://shaders/sky.gdshader")

var sun: DirectionalLight3D
var env: Environment
var _sky_mat: ShaderMaterial
var _halos: MultiMeshInstance3D
## Map size in meters, for the light map. Set by the park view.
var map_size: Vector2 = Vector2.ZERO
var _light_tex: ImageTexture
## The light map as last built, kept on the CPU for checks.
var light_image: Image
var _light_from: int = -1
var _candy: PackedColorArray = PackedColorArray()
var _night: float = 0.0
var _points: PackedVector3Array = PackedVector3Array()
## The order the lights are splatted in: by place, not by their index, so a
## texel adds up the same lights in the same order whatever order they came in.
## Floats added in another order can round differently.
var _order: PackedInt32Array = PackedInt32Array()
## The light map's values (see _build_light_map()), kept so a change splats
## only the texels round the lights that came or went.
var _rgb: PackedFloat32Array = PackedFloat32Array()
var _map_w: int = 0
var _map_h: int = 0
## Each light as last splatted: [position, festive] -> how many.
var _splatted: Dictionary[Array, int] = {}
## Light maps made whole (x) and in part (y), for tests.
var light_builds: Vector2i = Vector2i.ZERO
## More lights changed at once than this: the whole map is made again.
const LIGHTS_PARTIAL_MOST: int = 48
## Weather: 0 clear to 1 storm dark, and a soft lightning glow 0 to 1.
var _gloom: float = 0.0
var _low: bool = false
var _flash: float = 0.0
## Sun shadow opacity on a clear day.
const SHADOW_OPACITY: float = 0.85
## Cool grey blue the sun and sky lean to under heavy cloud.
const GLOOM_SUN: String = "#C7D6EE"
const GLOOM_SKY_TOP: String = "#93B3D6"
const GLOOM_SKY_BOTTOM: String = "#C9D7E4"
## Light map texels per meter, and how far one light reaches (meters).
const LIGHT_TEXELS_PER_M: float = 0.5
const LIGHT_REACH: float = 9.0
## Lamp light, sRGB, and how strong it is at the lamp's foot.
const LAMP_LIGHT: String = "#FFC266"
const LAMP_STRENGTH: float = 1.2
## Meters across a lamp's halo quad. Small and soft: the bulb is the light.
const HALO_SIZE: float = 1.3
## Materials that read the light map.
const LIT: Array[String] = ["solid", "ground", "foliage", "evergreen", "water"]


func setup() -> void:
	for child: Node in get_children():
		child.queue_free()
	_points = PackedVector3Array()
	_order = PackedInt32Array()
	_light_from = -1
	_rgb = PackedFloat32Array()
	_splatted.clear()
	_candy = ModelStyle.new().color_list("candy")
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = CameraRig.DISTANCE + 380.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	sun.shadow_opacity = SHADOW_OPACITY
	add_child(sun)
	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "Environment"
	env = Environment.new()
	var sky: Sky = Sky.new()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# Linear keeps the palette exact (the light is tuned to stay under 1);
	# a touch of saturation and contrast makes the candy colors pop.
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.03
	# Glow only shows at night (bulbs and neon), and is off by day so the day
	# frame pays nothing for it.
	env.glow_enabled = false
	# Only the small levels 2 and 3: a tight soft glow round bulbs and signs,
	# not a wash over the whole ride. The default uses 3 and 5, so this is
	# also fewer passes on the phone.
	env.glow_intensity = 0.6
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	for level: int in 7:
		env.set_glow_level(level, [0.0, 0.6, 1.0, 0.0, 0.0, 0.0, 0.0][level])
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	we.environment = env
	add_child(we)
	_halos = _quad_layer("Halos", ModelStyle.shared("halo"), _quad_mesh())
	set_night(0.0)


## Day (0) to night (1), with at_dawn true while the night ends, which
## picks the dawn colors over the dusk ones. The rest of the world follows
## through ModelStyle.
func set_night(amount: float, at_dawn: bool = false) -> void:
	_night = clampf(amount, 0.0, 1.0)
	ModelStyle.set_night(_night, at_dawn)
	_apply_light()
	env.glow_enabled = _night > 0.3 and not _low
	_halos.visible = _night > 0.01


## The Low graphics setting: no glow pass at night (the lamp halos stay).
func set_low(on: bool) -> void:
	_low = on
	env.glow_enabled = _night > 0.3 and not _low


## Weather light, set by the weather view: gloom 0 (clear) to 1 (storm) makes
## the sun weaker and cooler, the shadows softer and the sky greyer. flash is
## a soft lightning glow, 0 to 1, never brighter than a little lift.
func set_weather(gloom: float, flash: float) -> void:
	var g: float = clampf(gloom, 0.0, 1.0)
	var f: float = clampf(flash, 0.0, 1.0)
	if is_equal_approx(g, _gloom) and is_equal_approx(f, _flash):
		return
	_gloom = g
	_flash = f
	_apply_light()


func gloom() -> float:
	return _gloom


func _apply_light() -> void:
	var n: float = _night
	var g: float = _gloom
	var sun_col: Color = ModelStyle.sun_color_at(n)
	sun.light_color = sun_col.lerp(Color.html(GLOOM_SUN), g * 0.45)
	# Rain is soft light, not dusk: about four fifths of the day's light.
	sun.light_energy = ModelStyle.sun_energy_at(n) * (1.0 - 0.4 * g) + _flash * 0.25
	# Under rain clouds the light is soft and shadowless: shadows fade out as
	# the gloom comes in, and the shadow pass is skipped once they are gone,
	# which pays for the rain.
	var shade_k: float = 1.0 - smoothstep(0.1, 0.4, g)
	sun.shadow_opacity = SHADOW_OPACITY * shade_k * (1.0 - 0.3 * n)
	sun.shadow_enabled = shade_k > 0.01
	var elev: float = deg_to_rad(ModelStyle.sun_elevation_at(n))
	var az: float = deg_to_rad(ModelStyle.SUN_AZIMUTH)
	var dir: Vector3 = Vector3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az))
	sun.global_transform = Transform3D(Basis.IDENTITY, Vector3.ZERO).looking_at(-dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
	var top: Color = ModelStyle.sky_top_at(n)
	var bottom: Color = ModelStyle.sky_bottom_at(n)
	top = top.lerp(ModelStyle.hex_lin(GLOOM_SKY_TOP) * (1.0 - n * 0.8), g * 0.7)
	bottom = bottom.lerp(ModelStyle.hex_lin(GLOOM_SKY_BOTTOM) * (1.0 - n * 0.7), g * 0.5)
	_sky_mat.set_shader_parameter("top", Vector3(top.r, top.g, top.b))
	_sky_mat.set_shader_parameter("bottom", Vector3(bottom.r, bottom.g, bottom.b))
	_sky_mat.set_shader_parameter("night", n)
	# A little less color and light under heavy cloud; a lightning glow lifts
	# the whole frame a touch, no more.
	# Rain is fresh, not grey: softer light with no shadows, wet shine and
	# puddles (shaders/weather.gdshaderinc), and colors still alive. A storm
	# is a little duller than light rain.
	env.adjustment_saturation = 1.06 - 0.14 * minf(g * 1.4, 1.0)
	env.adjustment_brightness = 1.0 - 0.08 * g + 0.1 * _flash


func night() -> float:
	return _night


## Lamp points for glows and the light map. Points from index color_from on
## (ride and stall lights) take a festive color each; the ones before are
## warm lamps. ground is kept for older callers.
func set_lamps(points: PackedVector3Array, _ground: Callable, color_from: int = -1) -> void:
	if points == _points and color_from == _light_from:
		return
	_points = points
	_light_from = color_from
	_order = _splat_order()
	var hm: MultiMesh = _halos.multimesh
	hm.instance_count = points.size()
	for i: int in points.size():
		hm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(HALO_SIZE, HALO_SIZE, HALO_SIZE)), points[i]))
	# The lights that came or went: only the texels they reach are made again.
	var now: Dictionary[Array, int] = {}
	for i: int in points.size():
		var key: Array = [points[i], color_from >= 0 and i >= color_from]
		now[key] = now.get(key, 0) + 1
	var changed: Array[Vector3] = []
	for key: Array in now:
		if now[key] != _splatted.get(key, 0):
			changed.append(key[0] as Vector3)
	for key: Array in _splatted:
		if not now.has(key):
			changed.append(key[0] as Vector3)
	_splatted = now
	var w: int = maxi(ceili(map_size.x * LIGHT_TEXELS_PER_M), 1)
	var h: int = maxi(ceili(map_size.y * LIGHT_TEXELS_PER_M), 1)
	if _rgb.is_empty() or w != _map_w or h != _map_h or changed.size() > LIGHTS_PARTIAL_MOST:
		_build_light_map()
		return
	if changed.is_empty():
		return
	var r: int = ceili(LIGHT_REACH * LIGHT_TEXELS_PER_M)
	var area: Rect2i = Rect2i()
	for p: Vector3 in changed:
		var c: Vector2i = Vector2i(roundi(p.x * LIGHT_TEXELS_PER_M - 0.5), roundi(p.z * LIGHT_TEXELS_PER_M - 0.5))
		var box: Rect2i = Rect2i(c - Vector2i(r, r), Vector2i(2 * r + 1, 2 * r + 1))
		area = box if area.size == Vector2i.ZERO else area.merge(box)
	_build_light_map(area)


## The light indexes sorted by place and kind. Equal keys splat the same
## values, so the order of the sums depends only on which lights there are.
func _splat_order() -> PackedInt32Array:
	var keys: Array = []
	keys.resize(_points.size())
	for i: int in _points.size():
		var p: Vector3 = _points[i]
		keys[i] = [p.x, p.z, p.y, 1 if _light_from >= 0 and i >= _light_from else 0, i]
	keys.sort()
	var out: PackedInt32Array = PackedInt32Array()
	out.resize(keys.size())
	for k: int in keys.size():
		out[k] = int((keys[k] as Array)[4])
	return out


## The color and strength of light point i (see set_lamps()), linear.
func light_color(i: int) -> Color:
	var warm: Color = Color(LAMP_LIGHT).srgb_to_linear() * LAMP_STRENGTH
	if _light_from < 0 or i < _light_from:
		return warm
	var p: Vector3 = _points[i]
	var h: int = absi(int(p.x * 7.0) * 31 + int(p.z * 7.0) * 17)
	return warm.lerp(_candy[h % _candy.size()] * 0.9, 0.45)


## Splats every light into the light map: soft round pools, added up, with
## the height of the lights in alpha. area (texels): only those texels are
## made again, from every light that reaches them, in the same order as a
## whole build (see _order), so they come out exactly the same. Empty: the whole map.
func _build_light_map(area: Rect2i = Rect2i()) -> void:
	if map_size.x <= 0.0 or map_size.y <= 0.0:
		return
	var w: int = maxi(ceili(map_size.x * LIGHT_TEXELS_PER_M), 1)
	var h: int = maxi(ceili(map_size.y * LIGHT_TEXELS_PER_M), 1)
	var whole: bool = area.size == Vector2i.ZERO or _rgb.size() != w * h * 4
	if whole:
		area = Rect2i(0, 0, w, h)
		_splatted.clear()
		for i: int in _points.size():
			var key: Array = [_points[i], _light_from >= 0 and i >= _light_from]
			_splatted[key] = _splatted.get(key, 0) + 1
	area = area.intersection(Rect2i(0, 0, w, h))
	light_builds += Vector2i(1, 0) if whole else Vector2i(0, 1)
	_map_w = w
	_map_h = h
	# Values go in already scaled for the bytes (color times 0.5, height over
	# 64), so the engine turns the floats into bytes in one call. A loop over
	# every texel in script took about 70 ms on a 128 tile park.
	var rgb: PackedFloat32Array = _rgb
	if whole:
		rgb = PackedFloat32Array()
		rgb.resize(w * h * 4)
	else:
		_rgb = PackedFloat32Array()
		for z: int in range(area.position.y, area.end.y):
			var k0: int = (z * w + area.position.x) * 4
			for k: int in range(k0, k0 + area.size.x * 4):
				rgb[k] = 0.0
	var r: int = ceili(LIGHT_REACH * LIGHT_TEXELS_PER_M)
	var reach: float = LIGHT_REACH * LIGHT_TEXELS_PER_M
	var reach2: float = reach * reach
	if _order.size() != _points.size():
		_order = _splat_order()
	for i: int in _order:
		var p: Vector3 = _points[i]
		var c: Color = light_color(i)
		var cr: float = c.r * 0.5
		var cg: float = c.g * 0.5
		var cb: float = c.b * 0.5
		var ca: float = p.y / 64.0
		var fx: float = p.x * LIGHT_TEXELS_PER_M - 0.5
		var fz: float = p.z * LIGHT_TEXELS_PER_M - 0.5
		var cx: int = roundi(fx)
		var cz: int = roundi(fz)
		var x0: int = maxi(cx - r, area.position.x)
		var x1: int = mini(cx + r + 1, area.end.x)
		if x0 >= x1 or cz + r < area.position.y or cz - r >= area.end.y:
			continue
		for z: int in range(maxi(cz - r, area.position.y), mini(cz + r + 1, area.end.y)):
			var dz: float = float(z) - fz
			var dz2: float = dz * dz
			var k: int = (z * w + x0) * 4
			for x: int in range(x0, x1):
				var dx: float = float(x) - fx
				var d2: float = dx * dx + dz2
				if d2 < reach2:
					var f: float = 1.0 - sqrt(d2) / reach
					f = f * f * (3.0 - 2.0 * f)
					rgb[k] += cr * f
					rgb[k + 1] += cg * f
					rgb[k + 2] += cb * f
					rgb[k + 3] = maxf(rgb[k + 3], ca * f)
				k += 4
	_rgb = rgb
	var img: Image = Image.create_from_data(w, h, false, Image.FORMAT_RGBAF, rgb.to_byte_array())
	img.convert(Image.FORMAT_RGBA8)
	light_image = img
	if _light_tex != null and _light_tex.get_width() == w and _light_tex.get_height() == h:
		_light_tex.update(img)
	else:
		_light_tex = ImageTexture.create_from_image(img)
	var rect: Vector4 = Vector4(0.0, 0.0, 1.0 / map_size.x, 1.0 / map_size.y)
	for kind: String in LIT:
		var m: ShaderMaterial = ModelStyle.shared(kind)
		m.set_shader_parameter("night_light", _light_tex)
		m.set_shader_parameter("night_light_rect", rect)


func _quad_layer(label: String, mat: Material, mesh: Mesh) -> MultiMeshInstance3D:
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = label
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


static func _quad_mesh() -> ArrayMesh:
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q.get_mesh_arrays())
	return m
