# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ModelStyle
extends RefCounted
## The art direction (docs/art/DIRECTION.md, "Bright day at the fair"):
## palette, finishes and shared materials. Builders take every color from here
## by name, through color(), which returns a linear color ready for MeshKit
## vertex colors. Wrap a color in matte(), gloss(), metal(), glass() or glow()
## to pick its finish.
##
## Palette keys (DIRECTION.md has the hex table):
##   red, coral, orange, sun, gold, mint, teal, sky, royal, violet, magenta,
##   pink, white, warm_white, navy
##   grass_a, grass_b (mowing stripes), grass_wild (outside the park)
##   leaf_a, leaf_b, leaf_c, leaf_d, blossom_a, blossom_b, blossom_c
##   paving, paving_joint, queue, water_shallow, water_deep, foam
##   wood, wood_light, stone, stone_dark, rock, rock_dark, earth, earth_dark,
##   sand, bulb, bulb_warm
## Older names still work and point at the new colors:
##   ink (navy), cream (warm white), mustard (sun), blue (royal), plum (violet),
##   slate, sage, sage_light, sage_dark, olive, olive_light, pine, path,
##   white_paper
## Role keys (use these when one fits, so a palette change stays in one place):
##   ground: grass, grass_light, grass_dark, short_grass, slope, cliff,
##     cliff_dark, rock, dirt, sand
##   paths: path, path_edge, path_joint, curb, queue_path, queue_edge, road,
##     road_edge, road_line
##   track: rail, spine, tie, support, support_foot, chain, brake, lift, track_bed
##   trains: train_body, train_trim, train_seat, train_dark
##   buildings: deck, deck_side, roof, roof_trim, post, fence, wall, window
##   queue: queue_post, queue_rail
##   rides: canopy_a, canopy_b, ride_base, ride_floor, ride_pole, ride_center, ride_trim
##   stalls: stall_body, stall_trim, awning_a, awning_b, stall_roof, sign, icon_a, icon_b
##   furniture: bench_wood, bench_metal, bin, bin_lid, lamp_post, lamp_head
##   plants: trunk, tree_a, tree_b, tree_c, tree_d, bush, bush_dark,
##     flower_a, flower_b, flower_c
## Lists (color_list()): shirts, pants, skins, hair, flowers, accents, leaves,
##   blossoms, candy (bright colors for bunting, flags and bulbs)

## Shape knobs. Builders read these instead of hard coding.
const BEVEL: float = 0.06
const TUBE_SIDES: int = 10
const SPHERE_SIDES: int = 14
const SPHERE_RINGS: int = 9
## Ink outlines are off in this direction. Kept so older callers still work.
const OUTLINE_PX: float = 0.0

## sRGB hex for every base color.
const BASE: Dictionary[String, String] = {
	# The direction palette.
	"red": "#F0353F",
	"coral": "#FF6B57",
	"orange": "#FF9326",
	"sun": "#FFD02E",
	"gold": "#F2B134",
	"mint": "#4EDBA6",
	"teal": "#12B5B0",
	"sky": "#38B6FF",
	"royal": "#2B5BE3",
	"violet": "#8450E6",
	"magenta": "#E83E9C",
	"pink": "#FF8FC4",
	"white": "#FFFFFF",
	"warm_white": "#FFF6E5",
	"navy": "#22305C",
	"grass_a": "#62BA4A",
	"grass_b": "#53AB43",
	"grass_wild": "#3D8842",
	"leaf_a": "#3FA34D",
	"leaf_b": "#63BF4B",
	"leaf_c": "#2E8B57",
	"leaf_d": "#A4D65E",
	"blossom_a": "#FF8FB8",
	"blossom_b": "#FFC2D9",
	"blossom_c": "#FFD166",
	"paving": "#F4E3C3",
	"paving_joint": "#DCC49A",
	"queue": "#B03C6E",
	"water_shallow": "#4FD6E0",
	"water_deep": "#1488C8",
	"foam": "#FFFFFF",
	# Supporting tones, kept few and bright.
	"wood": "#A0613B",
	"wood_light": "#D9975A",
	"stone": "#E9DCCB",
	"stone_dark": "#BFAE9C",
	"rock": "#C8B8A6",
	"rock_dark": "#9C8A84",
	"earth": "#D9A066",
	"earth_dark": "#B07A4E",
	"sand": "#F7DFA6",
	"bulb": "#FFF4C2",
	"bulb_warm": "#FFD66B",
	"slate": "#5A6894",
	# Older names, now on the new palette.
	"ink": "#22305C",
	"cream": "#FFF6E5",
	"white_paper": "#FFFFFF",
	"mustard": "#FFD02E",
	"blue": "#2B5BE3",
	"plum": "#8450E6",
	"sage": "#7FCB4F",
	"sage_light": "#8ED65C",
	"sage_dark": "#6DBD45",
	"olive": "#3FA34D",
	"olive_light": "#63BF4B",
	"pine": "#2E8B57",
	"path": "#F4E3C3",
}

## Role names pointing at base colors.
const ROLES: Dictionary[String, String] = {
	"grass": "grass_a", "grass_light": "sage_light", "grass_dark": "grass_b", "slope": "grass_b",
	"cliff": "earth", "cliff_dark": "earth_dark", "dirt": "earth", "short_grass": "sage_light",
	"path_edge": "white", "path_joint": "paving_joint", "curb": "warm_white",
	"queue_path": "queue", "queue_edge": "white",
	"road": "slate", "road_edge": "white", "road_line": "sun",
	"rail": "red", "spine": "red", "tie": "navy", "support": "white", "support_foot": "slate", "track_bed": "slate",
	"chain": "navy", "brake": "sun", "lift": "navy",
	"train_body": "sun", "train_trim": "red", "train_seat": "royal", "train_dark": "navy",
	"deck": "warm_white", "deck_side": "royal", "roof": "red", "roof_trim": "white", "post": "royal",
	"fence": "white", "wall": "warm_white", "window": "sky",
	"queue_post": "white", "queue_rail": "sun",
	"canopy_a": "red", "canopy_b": "white", "ride_base": "royal", "ride_floor": "sun",
	"ride_pole": "gold", "ride_center": "teal", "ride_trim": "gold",
	"stall_body": "teal", "stall_trim": "white", "awning_a": "sun", "awning_b": "white",
	"stall_roof": "red", "sign": "white", "icon_a": "sun", "icon_b": "red",
	"bench_wood": "wood_light", "bench_metal": "navy", "bin": "teal", "bin_lid": "white",
	"lamp_post": "navy", "lamp_head": "bulb",
	"trunk": "wood", "tree_a": "leaf_a", "tree_b": "leaf_b", "tree_c": "leaf_c", "tree_d": "leaf_d",
	"bush": "leaf_b", "bush_dark": "leaf_a",
	"flower_a": "blossom_a", "flower_b": "sun", "flower_c": "white",
	"pool": "bulb_warm", "lamp_light": "bulb_warm",
}

const LISTS: Dictionary[String, Array] = {
	# Shirts are the brightest colors, so a crowd reads as people, not a mass.
	# The guest shader expects 8 shirts and 4 of each other list.
	"shirts": ["#F0353F", "#FFD02E", "#38B6FF", "#4EDBA6", "#FF6B57", "#8450E6", "#FF8FC4", "#FFFFFF"],
	"pants": ["#2B5BE3", "#22305C", "#12B5B0", "#D9A066"],
	"skins": ["#F3CDA6", "#DDA27A", "#B07448", "#74482E"],
	"hair": ["#2A2238", "#6B3F2A", "#F2B134", "#B5532E"],
	"flowers": ["#FF8FB8", "#FFD166", "#FFFFFF", "#F0353F"],
	"accents": ["#F0353F", "#FFD02E", "#12B5B0", "#2B5BE3", "#FF9326"],
	"leaves": ["#3FA34D", "#63BF4B", "#2E8B57", "#A4D65E"],
	"blossoms": ["#FF8FB8", "#FFC2D9", "#FFD166"],
	"candy": ["#F0353F", "#FFD02E", "#38B6FF", "#4EDBA6", "#E83E9C", "#FF9326", "#8450E6", "#FFFFFF"],
}

## Light and sky (sRGB hex and energies), read by the lighting view.
const SKY_TOP: String = "#4DB7F5"
const SKY_BOTTOM: String = "#D9F3FF"
## A moonlit night: deep blue, bright enough to see the land and the guests.
const NIGHT_TOP: String = "#1C2A70"
const NIGHT_BOTTOM: String = "#4A54A8"
const SUN: String = "#FFF1DC"
const SUN_ENERGY: float = 0.95
const SUN_ELEVATION: float = 48.0
const SUN_AZIMUTH: float = 128.0
## Fill from the sky (on faces turned up) and bounce from the grass (on faces
## turned down). Shade is these, so it stays colorful.
const SHADE: String = "#9CC8F2"
const SHADE_ENERGY: float = 0.55
const BOUNCE: String = "#B8E09A"
const BOUNCE_ENERGY: float = 0.32
const NIGHT_SUN: String = "#A6BCFF"
const NIGHT_SUN_ENERGY: float = 0.4
const NIGHT_SUN_ELEVATION: float = 40.0
const NIGHT_SHADE: String = "#4A62D8"
const NIGHT_SHADE_ENERGY: float = 0.5
const NIGHT_BOUNCE: String = "#3A3488"
const NIGHT_BOUNCE_ENERGY: float = 0.22
## Dusk and dawn have their own colors, in two stops each (see twilight()):
## early (darkness about 0.25) and late (about 0.6). The land keeps its own
## colors; only the light changes. Dusk: a strong low honey sun on every
## face that looks its way (yellow enough that lit grass turns a warm yellow
## green and paths peach, never olive or pink) and long, clear blue shade,
## turning deeper orange as it sinks. Dawn: a
## pale clear sun and cool blue shade. The sky colors show at the far edges
## and in the water. Keys: sky top, horizon, sun, shade, bounce (sRGB), then
## sun energy, sun elevation (degrees), shade energy, bounce energy.
const DUSK_EARLY: Array = ["#6E9AE0", "#FFCB8C", "#FFC45E", "#6A9CF4", "#B0C8A0", 2.2, 15.0, 0.44, 0.24]
const DUSK_LATE: Array = ["#4E58B8", "#FF9C6C", "#FFA24E", "#6A88EC", "#A0A898", 1.6, 11.0, 0.46, 0.24]
const DAWN_EARLY: Array = ["#86BCF4", "#FFE2EA", "#FFE6D2", "#A4C8FA", "#B8E0B0", 1.1, 20.0, 0.56, 0.3]
const DAWN_LATE: Array = ["#4A6CC8", "#F8B8D0", "#FFD0DC", "#86A6F0", "#90B0C0", 0.8, 14.0, 0.5, 0.25]
## The surface grade (see night_grade()): moonlit blue by night. Late in the
## dusk it leans violet, late in the dawn a clear blue.
const NIGHT_GRADE: Vector3 = Vector3(0.6, 0.86, 1.28)
const DUSK_GRADE: Vector3 = Vector3(0.9, 0.84, 1.3)
const DAWN_GRADE: Vector3 = Vector3(0.72, 0.92, 1.4)

const SOLID_SHADER: Shader = preload("res://shaders/solid.gdshader")
## Every model's shader: solid without the ground's part (2026-12-28).
const SOLID_MODEL_SHADER: Shader = preload("res://shaders/solid_model.gdshader")
## The ground noise texture: its size (NOISE_N in the shader) and seed.
const NOISE_SIZE: int = 128
const NOISE_SEED: int = 20261226
const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")
const BULB_SHADER: Shader = preload("res://shaders/bulb.gdshader")
const WATER_SHADER: Shader = preload("res://shaders/water.gdshader")
const GHOST_SHADER: Shader = preload("res://shaders/ghost.gdshader")
const HALO_SHADER: Shader = preload("res://shaders/halo.gdshader")
const POOL_SHADER: Shader = preload("res://shaders/pool.gdshader")
const HEADLIGHT_SHADER: Shader = preload("res://shaders/headlight.gdshader")
## Variants for parks with underground building (set_underground).
const SOLID_UG_SHADER: Shader = preload("res://shaders/solid_ug.gdshader")
## A ride being moved, where it stands (faint()).
const SOLID_FAINT_SHADER: Shader = preload("res://shaders/solid_faint.gdshader")
const SOLID_UG_CUT_SHADER: Shader = preload("res://shaders/solid_ug_cut.gdshader")
const WATER_UG_CUT_SHADER: Shader = preload("res://shaders/water_ug_cut.gdshader")

## Shared materials, made once for the whole game.
static var _materials: Dictionary[String, ShaderMaterial] = {}
static var _noise_tex: ImageTexture = null
## The material of picture(), made on first use.
static var _picture: ShaderMaterial = null
## The faint copies of the model material (a ride, a coaster's track), and
## the names of their values.
static var _faint: ShaderMaterial = null
static var _faint_track: ShaderMaterial = null
static var _faint_keys: PackedStringArray = PackedStringArray()
static var _warned: Dictionary[String, bool] = {}
static var _night: float = 0.0
static var _lamp_front: Vector3 = Vector3(0.0, 0.0, 1.0e6)
static var _lamp_mats: Array[WeakRef] = []
## True while the night is ending (dawn), false while it falls (dusk).
static var _dawn: bool = false
static var _motion: float = 1.0
## Underground building: on for the park shown, its textures, and the
## underground view's circle (x, z, radius, 1 while on).
static var _ug_on: bool = false
## True once warm_underground() ran in this run of the game.
static var _ug_warm: bool = false
static var _ug_params: Dictionary[String, Variant] = {}
static var _ug_cut: Vector4 = Vector4.ZERO
## Other materials that took the underground values through apply_night()
## (the figures), so the view's circle reaches them as it moves.
static var _ug_others: Array[WeakRef] = []

## Same knobs as the constants, for builders that hold a style instance.
var bevel: float = BEVEL
var tube_sides: int = TUBE_SIDES
var sphere_sides: int = SPHERE_SIDES
var sphere_rings: int = SPHERE_RINGS


## A palette color by name, linear. An unknown key gives a loud magenta so a
## typo shows in screenshots, plus one warning.
func color(key: String) -> Color:
	return ModelStyle.lin(key)


## A list of linear colors (see the list names at the top).
func color_list(key: String) -> PackedColorArray:
	var out: PackedColorArray = PackedColorArray()
	if not LISTS.has(key):
		_warn(key)
		out.append(Color(1.0, 0.0, 1.0))
		return out
	for hex: Variant in LISTS[key]:
		out.append(Color.html(str(hex)).srgb_to_linear())
	return out


## One entry of a list, wrapping around.
func pick(key: String, index: int) -> Color:
	var list: PackedColorArray = color_list(key)
	return list[posmod(index, list.size())]


static func lin(key: String) -> Color:
	var hex: String = ""
	if BASE.has(key):
		hex = BASE[key]
	elif ROLES.has(key) and BASE.has(ROLES[key]):
		hex = BASE[ROLES[key]]
	else:
		_warn(key)
		return Color(1.0, 0.0, 1.0)
	return Color.html(hex).srgb_to_linear()


## Surface finishes (docs/art/DIRECTION.md). The finish travels in the vertex
## color's alpha and the solid shader reads it, so a model with many finishes is
## still one mesh with one material. Use whole faces of one finish.
const FINISH_MATTE: float = 1.0
const FINISH_GLOSS: float = 0.8
const FINISH_METAL: float = 0.6
const FINISH_GLASS: float = 0.4
const FINISH_GLOW: float = 0.2
## Moving water in scenery models. Only the solid material reads it.
const FINISH_FLOW: float = 0.0
## Neon tubes for signs: grey glass by day, shining in their own color at
## night. Only the solid material reads it. It is never painted.
const FINISH_NEON: float = 0.06
## A train car's head or tail lamp (CarLamps): it glows like glow, never
## takes paint (its alpha sits past the four paint steps of glow), and on a
## car copy the solid shader shows it only on the car its role names: head
## lamps (light ones) on a train's first car, tail lamps (red ones) on its
## last. One 8 bit step, so it survives stored vertex colors exactly.
const FINISH_LAMP: float = 27.0 / 255.0


## Cloth, stone, plaster, leaves.
static func matte(c: Color) -> Color:
	return Color(c, FINISH_MATTE)


## The paint code of a player's colors for the shaders (paint.gdshaderinc):
## 0 when every slot keeps the model's own color, else 1 plus the sum of
## (color index + 1) * 25^slot. paint: four color indices, -1 for own.
static func paint_code(paint: PackedInt32Array) -> float:
	var code: int = 0
	var step: int = 1
	for k: int in mini(paint.size(), 4):
		var i: int = paint[k]
		if i >= 0 and i < 24:
			code += (i + 1) * step
		step *= 25
	return 0.0 if code == 0 else float(code + 1)


## Painted and lacquered parts, with a clean highlight.
static func gloss(c: Color) -> Color:
	return Color(c, FINISH_GLOSS)


## Chrome, brass and steel, with a sky reflection.
static func metal(c: Color) -> Color:
	return Color(c, FINISH_METAL)


## Windows and domes: opaque, reflecting the sky, lit from inside at night.
static func glass(c: Color) -> Color:
	return Color(c, FINISH_GLASS)


## Bulbs and neon: bright by day, glowing at night.
static func glow(c: Color) -> Color:
	return Color(c, FINISH_GLOW)


## A train car's head or tail lamp (FINISH_LAMP).
static func lamp(c: Color) -> Color:
	return Color(c, FINISH_LAMP)


## Moving water in scenery (fountains, falls, pools): bright streaks run down
## steep faces and rings spread across flat ones, with drifting glints, all in
## the solid shader. It stops when motion is reduced.
static func flow(c: Color) -> Color:
	return Color(c, FINISH_FLOW)


## Neon tubes (sign letters, outlines): grey glass by day, their own color
## shining at night, when the lamps come on.
static func neon(c: Color) -> Color:
	return Color(c, FINISH_NEON)


## A palette color with a finish in one call: ModelStyle.lin_f("gold", FINISH_METAL).
static func lin_f(key: String, finish: float) -> Color:
	return Color(lin(key), finish)


static func hex_lin(hex: String) -> Color:
	return Color.html(hex).srgb_to_linear()


static func _warn(key: String) -> void:
	# Picture workers build models too; only the main thread writes the table.
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	if _warned.has(key):
		return
	_warned[key] = true
	push_warning("ModelStyle: no color named '%s'" % key)


## The one shared vertex color material. It reads the finish from vertex
## alpha. There is no outline pass any more; the name stays for callers.
func material() -> Material:
	return ModelStyle.shared("solid")


## The same material. Kept for callers that used the no outline version.
func material_plain() -> Material:
	return ModelStyle.shared("plain")


## Lamp heads and ride bulbs: the whole mesh glows at night, whatever its alpha.
## New models should use the glow finish on the solid material instead.
func material_bulb() -> Material:
	return ModelStyle.shared("bulb")


## The ground's noise (vnoise in shaders/solid.gdshaderinc): 128 by 128
## texels. Red is the shader's old hash of the texel's place, so the grass,
## the swells and the cloud shadows inside that range look as they did when
## the shader worked the hash out on every pixel. Green, blue and alpha are
## random bytes from a fixed seed (the meadow flowers).
static func noise_texture() -> ImageTexture:
	if _noise_tex == null:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = NOISE_SEED
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(NOISE_SIZE * NOISE_SIZE * 4)
		# hash12() written out here: a call per texel costs as much again.
		for y: int in NOISE_SIZE:
			var ay: float = fposmod(float(y) * 0.1031, 1.0)
			for x: int in NOISE_SIZE:
				var ax: float = fposmod(float(x) * 0.1031, 1.0)
				var d: float = ax * (ay + 33.33) + ay * (ax + 33.33) + ax * (ax + 33.33)
				var i: int = (y * NOISE_SIZE + x) * 4
				bytes.encode_u32(i, rng.randi())
				bytes[i] = roundi(fposmod((ax + ay + 2.0 * d) * (ax + d), 1.0) * 255.0)
		_noise_tex = ImageTexture.create_from_image(Image.create_from_data(NOISE_SIZE, NOISE_SIZE, false, Image.FORMAT_RGBA8, bytes))
	return _noise_tex


## hash12 of shaders/solid.gdshaderinc, 0 to 1.
static func hash12(px: float, py: float) -> float:
	var ax: float = fposmod(px * 0.1031, 1.0)
	var ay: float = fposmod(py * 0.1031, 1.0)
	var az: float = ax
	var d: float = ax * (ay + 33.33) + ay * (az + 33.33) + az * (ax + 33.33)
	ax += d
	ay += d
	az += d
	return fposmod((ax + ay) * az, 1.0)


## Named shared materials: solid, plain, ground (solid with fine grass
## variation, for terrain), foliage (solid that sways in the
## wind, for trees, bushes and grass), bulb, water, outline, halo, pool,
## ghost_ok, ghost_bad.
static func shared(kind: String) -> ShaderMaterial:
	if _materials.is_empty():
		_make_materials()
	if not _materials.has(kind):
		return _materials["plain"]
	return _materials[kind]


static func _make_materials() -> void:
	var outline: ShaderMaterial = ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter("ink", _v3(lin("ink")))
	outline.set_shader_parameter("width_px", OUTLINE_PX)
	_materials["outline"] = outline
	var solid: ShaderMaterial = ShaderMaterial.new()
	solid.shader = SOLID_MODEL_SHADER
	_materials["solid"] = solid
	# One material for both names, so models and terrain batch together.
	_materials["plain"] = solid
	var ground: ShaderMaterial = ShaderMaterial.new()
	ground.shader = SOLID_SHADER
	ground.set_shader_parameter("detail", 1.0)
	ground.set_shader_parameter("noise_map", noise_texture())
	_materials["ground"] = ground
	var foliage: ShaderMaterial = ShaderMaterial.new()
	foliage.shader = SOLID_MODEL_SHADER
	foliage.set_shader_parameter("sway", 1.0)
	foliage.set_shader_parameter("rim_k", 0.3)
	_materials["foliage"] = foliage
	# Pines, palms and cacti: they sway like other plants, but keep their
	# green through autumn (the seasons in shaders/solid.gdshader).
	var evergreen: ShaderMaterial = ShaderMaterial.new()
	evergreen.shader = SOLID_MODEL_SHADER
	evergreen.set_shader_parameter("sway", 1.0)
	evergreen.set_shader_parameter("evergreen", 1.0)
	evergreen.set_shader_parameter("rim_k", 0.3)
	_materials["evergreen"] = evergreen
	var bulb: ShaderMaterial = ShaderMaterial.new()
	bulb.shader = BULB_SHADER
	_materials["bulb"] = bulb
	var water: ShaderMaterial = ShaderMaterial.new()
	water.shader = WATER_SHADER
	water.set_shader_parameter("deep", _v3(lin("water_deep")))
	water.set_shader_parameter("shallow", _v3(lin("water_shallow")))
	water.set_shader_parameter("foam", _v3(lin("foam")))
	_materials["water"] = water
	for kind: String in ["ghost_ok", "ghost_bad"]:
		var g: ShaderMaterial = ShaderMaterial.new()
		g.shader = GHOST_SHADER
		g.set_shader_parameter("refused", 1.0 if kind == "ghost_bad" else 0.0)
		g.set_shader_parameter("ink", _v3(lin("ink")))
		g.set_shader_parameter("ok_tint", _v3(lin("white")))
		g.set_shader_parameter("bad_tint", _v3(lin("red")))
		g.render_priority = 1
		_materials[kind] = g
	var halo: ShaderMaterial = ShaderMaterial.new()
	halo.shader = HALO_SHADER
	halo.set_shader_parameter("tint", _v3(lin("lamp_light")))
	_materials["halo"] = halo
	var pool: ShaderMaterial = ShaderMaterial.new()
	pool.shader = POOL_SHADER
	_materials["pool"] = pool
	var headlight: ShaderMaterial = ShaderMaterial.new()
	headlight.shader = HEADLIGHT_SHADER
	_materials["headlight"] = headlight
	for kind: String in ["solid", "ground", "foliage", "evergreen", "bulb", "water", "halo", "pool", "headlight"]:
		apply_night(_materials[kind])
	for kind: String in ["solid", "ground", "foliage", "evergreen", "ghost_ok", "ghost_bad"]:
		(_materials[kind] as ShaderMaterial).set_shader_parameter("paint_colors", paint_colors())


## The player's palette (PaintPalette) in linear color, for the shaders.
static func paint_colors() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in PaintPalette.count():
		var c: Color = PaintPalette.color_of(i).srgb_to_linear()
		out.append(Vector3(c.r, c.g, c.b))
	out.resize(24)
	return out


## Day (0) to night (1) on every shared material that cares, with dawn true
## while the night ends. Other views (guests) register their own materials
## through apply_night().
static func set_night(amount: float, at_dawn: bool = false) -> void:
	_night = clampf(amount, 0.0, 1.0)
	_dawn = at_dawn
	if _materials.is_empty():
		_make_materials()
	for kind: String in ["solid", "ground", "foliage", "evergreen", "bulb", "water", "halo", "pool", "headlight"]:
		apply_night(_materials[kind])


## The model material for pictures in panels: always broad day and never cut
## by the underground view, whatever the park's clock and tunnels do.
## It is not in _materials, because everything in there follows the clock.
static func picture() -> ShaderMaterial:
	if _picture == null:
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = SOLID_MODEL_SHADER
		var was: Array = [_night, _dawn, _golden, _ug_on]
		_night = 0.0
		_dawn = false
		_golden = 0.0
		_ug_on = false
		apply_night(m)
		_night = was[0]
		_dawn = was[1]
		_golden = was[2]
		_ug_on = was[3]
		m.set_shader_parameter("paint_colors", paint_colors())
		_picture = m
	return _picture


## The model material drawn see through and pale, for a ride being moved
## (ParkView.set_ride_faint()): 38 percent solid, or 55 for a coaster's
## track, whose thin rails would vanish on grass. It casts no shadow. Not in
## _materials: sync_faint() copies the light, weather and season from the
## model material, once a frame while it is in use.
static func faint(track: bool = false) -> ShaderMaterial:
	if _faint == null:
		_faint = ShaderMaterial.new()
		_faint.shader = SOLID_FAINT_SHADER
		_faint_track = ShaderMaterial.new()
		_faint_track.shader = SOLID_FAINT_SHADER
		_faint_track.set_shader_parameter("faint_alpha", 0.55)
		for u: Dictionary in SOLID_FAINT_SHADER.get_shader_uniform_list():
			_faint_keys.append(str(u["name"]))
	return _faint_track if track else _faint


## The model material thinning out near the ride camera's eye, for the
## station of the ride being ridden (shaders/solid_near.gdshader). Not in
## _materials: set_near_eye() copies the model material's values onto it,
## once a frame while it is in use.
static func near_fade() -> ShaderMaterial:
	if _near == null:
		_near = ShaderMaterial.new()
		_near.shader = SOLID_NEAR_SHADER
		for u: Dictionary in SOLID_NEAR_SHADER.get_shader_uniform_list():
			_near_keys.append(str(u["name"]))
	return _near


## Moves near_fade()'s eye (radius in meters) and brings its light, weather
## and season up to the model material's.
static func set_near_eye(eye: Vector3, radius: float) -> void:
	var to: ShaderMaterial = near_fade()
	var from: ShaderMaterial = shared("solid")
	for key: String in _near_keys:
		var v: Variant = from.get_shader_parameter(key)
		if v != null and to.get_shader_parameter(key) != v:
			to.set_shader_parameter(key, v)
	to.set_shader_parameter("near_fade_eye", Vector4(eye.x, eye.y, eye.z, radius))


const SOLID_NEAR_SHADER: Shader = preload("res://shaders/solid_near.gdshader")
static var _near: ShaderMaterial = null
static var _near_keys: PackedStringArray = PackedStringArray()


## Copies every value of the model material onto both faint() materials.
static func sync_faint() -> void:
	var from: ShaderMaterial = shared("solid")
	faint()
	for key: String in _faint_keys:
		var v: Variant = from.get_shader_parameter(key)
		if v == null:
			continue
		for to: ShaderMaterial in [_faint, _faint_track]:
			if to.get_shader_parameter(key) != v:
				to.set_shader_parameter(key, v)


static func night() -> float:
	return _night


static var _golden: float = 0.0


static func dawn() -> bool:
	return _dawn


## How much of the dusk or dawn look shows at a night amount: none by day
## and at full night, all of it from about 0.2 to 0.6.
static func dusk(n: float) -> float:
	var plain: float = smoothstep(0.0, 0.2, n) * (1.0 - smoothstep(0.62, 0.97, n))
	return maxf(plain, _golden * (1.0 - smoothstep(0.8, 0.98, n)))


## The golden hour, 0 to 1, set by the park view from the clock: the dusk
## (or dawn) light shows before the sim's dusk starts and stays until deep
## into it. The view sets set_night() again after changing it.
static func set_golden(amount: float) -> void:
	_golden = clampf(amount, 0.0, 1.0)


static func golden() -> float:
	return _golden


## A twilight value at a night amount: early stop to late stop (dusk or
## dawn). i indexes the stop arrays; colors come back linear, numbers as
## Color(v, v, v).
static func twilight(n: float, i: int, at_dawn: bool) -> Color:
	var a: Array = DAWN_EARLY if at_dawn else DUSK_EARLY
	var b: Array = DAWN_LATE if at_dawn else DUSK_LATE
	var t: float = smoothstep(0.2, 0.62, n)
	if a[i] is String:
		return hex_lin(str(a[i])).lerp(hex_lin(str(b[i])), t)
	var v: float = lerpf(float(a[i]), float(b[i]), t)
	return Color(v, v, v)


## Day to night, through the twilight look: plain blend, then the twilight
## colors laid over it by dusk(n).
static func _through(day: Color, night_c: Color, n: float, i: int, at_dawn: bool) -> Color:
	return day.lerp(night_c, n).lerp(twilight(n, i, at_dawn), dusk(n))


static func _through_f(day: float, night_v: float, n: float, i: int, at_dawn: bool) -> float:
	return lerpf(lerpf(day, night_v, n), twilight(n, i, at_dawn).r, dusk(n))


## Sky at the top and at the horizon for a night amount, linear. at_dawn
## picks the dawn colors; by default the ones set with set_night().
static func sky_top_at(n: float, at_dawn: int = -1) -> Color:
	return _through(hex_lin(SKY_TOP), hex_lin(NIGHT_TOP), n, 0, _pick(at_dawn))


static func sky_bottom_at(n: float, at_dawn: int = -1) -> Color:
	return _through(hex_lin(SKY_BOTTOM), hex_lin(NIGHT_BOTTOM), n, 1, _pick(at_dawn))


## Sun (by night the moon) color (sRGB), energy and elevation in degrees.
static func sun_color_at(n: float, at_dawn: int = -1) -> Color:
	return _through(hex_lin(SUN), hex_lin(NIGHT_SUN), n, 2, _pick(at_dawn)).linear_to_srgb()


static func sun_energy_at(n: float, at_dawn: int = -1) -> float:
	return _through_f(SUN_ENERGY, NIGHT_SUN_ENERGY, n, 5, _pick(at_dawn))


static func sun_elevation_at(n: float, at_dawn: int = -1) -> float:
	return _through_f(SUN_ELEVATION, NIGHT_SUN_ELEVATION, n, 6, _pick(at_dawn))


## The surface grade at a night amount: tint in xyz, amount in w.
static func night_grade(n: float, at_dawn: bool) -> Vector4:
	var tint: Vector3 = NIGHT_GRADE.lerp(DAWN_GRADE if at_dawn else DUSK_GRADE, dusk(n) * 0.3)
	# None in the bright part of dusk and dawn, so grass stays green and
	# paths stay cream; it grows only as night comes on.
	var amount: float = smoothstep(0.5, 1.0, n) * 0.62
	return Vector4(tint.x, tint.y, tint.z, amount)


static func _pick(at_dawn: int) -> bool:
	return _dawn if at_dawn < 0 else at_dawn == 1


## The lamps coming on at dusk: a front that spreads from the park gate
## (gate, in meters on the ground), radius meters out. Past it lamps, bulbs
## and their light are off; 1e6 means all on. Shaders: lamp_front.
static func set_lamp_front(gate: Vector2, radius: float) -> void:
	var v: Vector3 = Vector3(gate.x, gate.y, radius)
	if v == _lamp_front:
		return
	_lamp_front = v
	if _materials.is_empty():
		_make_materials()
	for kind: String in _materials:
		_materials[kind].set_shader_parameter("lamp_front", v)
	var kept: Array[WeakRef] = []
	for r: WeakRef in _lamp_mats:
		var m: ShaderMaterial = r.get_ref() as ShaderMaterial
		if m != null:
			m.set_shader_parameter("lamp_front", v)
			kept.append(r)
	_lamp_mats = kept


## A view's own material that follows the lamp front (night bulbs). Held
## weakly, so a closed view's material goes with it.
static func add_lamp_material(m: ShaderMaterial) -> void:
	var kept: Array[WeakRef] = []
	for r: WeakRef in _lamp_mats:
		if r.get_ref() != null and r.get_ref() != m:
			kept.append(r)
	kept.append(weakref(m))
	_lamp_mats = kept
	m.set_shader_parameter("lamp_front", _lamp_front)


static func lamp_front() -> Vector3:
	return _lamp_front


## Motion scale for shader animation (water, bulbs, flags): 1 normal, lower
## with reduce motion.
static func set_motion(amount: float) -> void:
	_motion = clampf(amount, 0.0, 1.0)
	if _materials.is_empty():
		_make_materials()
	for kind: String in ["solid", "ground", "foliage", "evergreen", "bulb", "water", "halo", "pool"]:
		_materials[kind].set_shader_parameter("motion", _motion)


static func motion() -> float:
	return _motion


## The Low graphics setting on or off: the ground material draws less.
static func set_lite(on: bool) -> void:
	if _materials.is_empty():
		_make_materials()
	_materials["ground"].set_shader_parameter("lite", 1.0 if on else 0.0)


## Sets night, motion and the fill colors on one material that includes the
## shared light (shaders/bright_light.gdshaderinc). Materials without those
## uniforms ignore them.
static func apply_night(m: ShaderMaterial) -> void:
	m.set_shader_parameter("night", _night)
	m.set_shader_parameter("motion", _motion)
	m.set_shader_parameter("night_grade", night_grade(_night, _dawn))
	var dk: float = dusk(_night)
	var day_shade: Vector3 = _v3(hex_lin(SHADE)) * SHADE_ENERGY
	var night_shade: Vector3 = _v3(hex_lin(NIGHT_SHADE)) * NIGHT_SHADE_ENERGY
	var tw_shade: Vector3 = _v3(twilight(_night, 3, _dawn)) * twilight(_night, 7, _dawn).r
	m.set_shader_parameter("shade_color", day_shade.lerp(night_shade, _night).lerp(tw_shade, dk))
	var day_bounce: Vector3 = _v3(hex_lin(BOUNCE)) * BOUNCE_ENERGY
	var night_bounce: Vector3 = _v3(hex_lin(NIGHT_BOUNCE)) * NIGHT_BOUNCE_ENERGY
	var tw_bounce: Vector3 = _v3(twilight(_night, 4, _dawn)) * twilight(_night, 8, _dawn).r
	m.set_shader_parameter("bounce_color", day_bounce.lerp(night_bounce, _night).lerp(tw_bounce, dk))
	var top: Color = sky_top_at(_night)
	var bottom: Color = sky_bottom_at(_night)
	# A warm glow from the low sky over everything at dusk (not dawn).
	var warm: float = 0.0 if _dawn else dk * (1.0 - smoothstep(0.3, 0.7, _night))
	m.set_shader_parameter("warm_tint", Vector3(0.15, 0.1, 0.015) * warm)
	# Late in the dusk the low orange sun and the blue shade together turn
	# the lawn grey olive: the ground keeps its green (see solid.gdshaderinc).
	m.set_shader_parameter("dusk_green", 0.0 if _dawn else dk * smoothstep(0.25, 0.55, _night) * (1.0 - smoothstep(0.75, 0.95, _night)))
	m.set_shader_parameter("sky_top", _v3(top))
	m.set_shader_parameter("sky_horizon", _v3(bottom))
	m.set_shader_parameter("haze_color", _v3(bottom))
	if _ug_on:
		for key: String in _ug_params:
			m.set_shader_parameter(key, _ug_params[key])
		m.set_shader_parameter("ug_cut", _ug_cut)
		if not _materials.values().has(m):
			var known: bool = false
			for i: int in range(_ug_others.size() - 1, -1, -1):
				var o: Object = _ug_others[i].get_ref()
				if o == null:
					_ug_others.remove_at(i)
				elif o == m:
					known = true
			if not known:
				_ug_others.append(weakref(m))
	m.set_shader_parameter("ug_on", 1.0 if _ug_on else 0.0)


## Underground building for the park shown (src/render/underground_view.gd).
## On, the shared models use the variants of the solid shader that know about
## tunnels, and the ground the one that opens at tunnel mouths. Off, the
## plain shaders, so a park without underground building pays nothing.
## heights: corner heights (RH), holes: one texel per tile (R8), tiles: the
## map size in tiles. Views with their own materials (the figures) get the
## values through apply_night().
static func set_underground(on: bool, heights: Texture2D = null, holes: Texture2D = null, tiles: Vector2 = Vector2.ONE) -> void:
	if _materials.is_empty():
		_make_materials()
	_ug_on = on
	_ug_cut = Vector4.ZERO
	_ug_params.clear()
	_ug_others.clear()
	if on:
		_ug_params = {"ug_height": heights, "ug_holes": holes, "ug_soft": holes, "ug_tiles": tiles}
	_ug_shaders()
	for kind: String in ["solid", "ground", "foliage", "evergreen", "water"]:
		var m: ShaderMaterial = _materials[kind]
		for key: String in _ug_params:
			m.set_shader_parameter(key, _ug_params[key])
		m.set_shader_parameter("ug_cut", _ug_cut)
		m.set_shader_parameter("ug_on", 1.0 if on else 0.0)


## Makes the underground shader variants ready before they are needed: the
## first switch to them cost 40 to 65 ms in the frame something first went
## under the ground. A park that allows digging calls it while it opens.
## Once a run.
static func warm_underground() -> void:
	if _ug_warm:
		return
	_ug_warm = true
	for sh: Shader in [SOLID_UG_SHADER, SOLID_UG_CUT_SHADER, WATER_UG_CUT_SHADER]:
		var throwaway: ShaderMaterial = ShaderMaterial.new()
		throwaway.shader = sh


## The underground view's circle: center x and z and radius in meters, w 1
## while on. Models switch to the variant that can cut while it is on.
static func set_underground_cut(cut: Vector4) -> void:
	if _materials.is_empty():
		_make_materials()
	var was: bool = _ug_cut.w > 0.5
	_ug_cut = cut if _ug_on else Vector4.ZERO
	if was != (_ug_cut.w > 0.5):
		_ug_shaders()
	for kind: String in ["solid", "ground", "foliage", "evergreen", "water"]:
		_materials[kind].set_shader_parameter("ug_cut", _ug_cut)
	for r: WeakRef in _ug_others:
		var o: ShaderMaterial = r.get_ref() as ShaderMaterial
		if o != null:
			o.set_shader_parameter("ug_cut", _ug_cut)


## The ride camera's eye and the light the rider's car carries in a tunnel
## (0 when nobody rides). Only tunnel parts use it.
static func set_underground_eye(eye: Vector3, light: float) -> void:
	if _materials.is_empty():
		_make_materials()
	var v: Vector4 = Vector4(eye.x, eye.y, eye.z, light if _ug_on else 0.0)
	if v == _ug_eye:
		return
	_ug_eye = v
	for kind: String in ["solid", "ground", "foliage", "evergreen", "water"]:
		_materials[kind].set_shader_parameter("ug_eye", v)


static var _ug_eye: Vector4 = Vector4.ZERO


static func underground_on() -> bool:
	return _ug_on


## The corner height texture set by set_underground(), or null.
static func underground_heights() -> Texture2D:
	return _ug_params.get("ug_height") as Texture2D if _ug_on else null


static func _ug_shaders() -> void:
	var cut: bool = _ug_on and _ug_cut.w > 0.5
	# Underground parks keep the full shader on models too: its tunnel
	# light and cuts are in the same variants as the ground's.
	var solid: Shader = SOLID_MODEL_SHADER
	if _ug_on:
		solid = SOLID_UG_CUT_SHADER if cut else SOLID_UG_SHADER
	for kind: String in ["solid", "foliage", "evergreen"]:
		if _materials[kind].shader != solid:
			_materials[kind].shader = solid
	var ground: Shader = SOLID_UG_CUT_SHADER if _ug_on else SOLID_SHADER
	if _materials["ground"].shader != ground:
		_materials["ground"].shader = ground
	var water: Shader = WATER_UG_CUT_SHADER if cut else WATER_SHADER
	if _materials["water"].shader != water:
		_materials["water"].shader = water


static func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## Outlines are off in this direction. Kept so callers still work; it does
## nothing.
static func set_outline_px(_px: float) -> void:
	pass


## Haze over land far outside the map (world meters), so the land past the
## edge fades into the sky. Set by the terrain view.
static func set_haze(map_rect: Rect2, start: float, end: float) -> void:
	if _materials.is_empty():
		_make_materials()
	var r: Vector4 = Vector4(map_rect.position.x, map_rect.position.y, map_rect.end.x, map_rect.end.y)
	for kind: String in ["solid", "ground", "foliage", "evergreen", "water"]:
		_materials[kind].set_shader_parameter("map_rect", r)
		_materials[kind].set_shader_parameter("haze_start", start)
		_materials[kind].set_shader_parameter("haze_end", end)


## Haze by distance from the camera (world meters), for the ride camera's
## level view. end 0 turns it off, which is how the park camera draws.
static func set_view_haze(start: float, end: float) -> void:
	if _materials.is_empty():
		_make_materials()
	for kind: String in ["solid", "ground", "foliage", "evergreen", "water"]:
		_materials[kind].set_shader_parameter("view_haze_start", start)
		_materials[kind].set_shader_parameter("view_haze_end", end)
