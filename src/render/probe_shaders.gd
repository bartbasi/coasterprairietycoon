# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Variants of the solid material's shader (shaders/solid.gdshaderinc) for the
## render probe (src/render/render_probe.gd), made from its own text when
## asked, so the shipped shaders carry nothing for the probe. On the phone the
## graphics driver refuses one pipeline of every mesh format drawn with the
## solid shader. Each variant leaves out one suspect; the one the driver
## takes names the cause:
##     copy                  the shader as it is (it should be refused)
##     no light              without the shared light() (bright_light), which
##                           the renderer's all in one shader writes out once
##                           for every kind of light
##     no ground             without the ground's detail (grass, paint, shore,
##                           stone, snow, lava): a much shorter fragment
##     no light no ground    both
##     no instance uniforms  the per node values as plain uniforms
## and, to measure one change of 2026-12-26 on the ground material:
##     old noise             the ground noise worked out from hashes again
## A variant whose text could not be cut (the shader changed since) comes
## back empty, and the probe says so.

const SOLID_INC: ShaderInclude = preload("res://shaders/solid.gdshaderinc")
const LIGHT_INC: ShaderInclude = preload("res://shaders/bright_light.gdshaderinc")
const ANIM_INC: ShaderInclude = preload("res://shaders/scenery_anim.gdshaderinc")

const CANDIDATES: Array[String] = ["copy", "no light", "no ground", "no light no ground", "no instance uniforms"]

const LIGHT_LINE: String = "#include \"res://shaders/bright_light.gdshaderinc\""
const ANIM_LINE: String = "#include \"res://shaders/scenery_anim.gdshaderinc\""
const NEW_NOISE: String = "\treturn textureLod(noise_map, (i + f + 0.5) / NOISE_N, 0.0).r;"
const OLD_NOISE: String = "\treturn mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);"
## Four noises in one read (vnoise4).
const NEW_NOISE4: String = "\treturn textureLod(noise_map, (i + f + 0.5) / NOISE_N, 0.0);"
const OLD_NOISE4: String = "\treturn vec4(vnoise(p), vnoise(p + 31.0), vnoise(p + 57.0), vnoise(p + 83.0));"
const NEW_FLOWERS: String = "vec4 hh = texelFetch(noise_map, ivec2(mod(cell, NOISE_N)), 0);"
const OLD_FLOWERS: String = "vec4 hh = vec4(hash12(cell + 11.0), hash12(cell + 3.1), hash12(cell + 7.7), hash12(cell + 1.3));"
const GROUND_START: String = "\tif (ground) {\n\t\tvec2 q = v_world.xz;"


## The full shader text of a variant, or "" when it could not be made.
static func code(name: String) -> String:
	var body: String = SOLID_INC.code
	match name:
		"copy":
			pass
		"no light":
			body = _no_light(body)
		"no ground":
			body = _no_ground(body)
		"no light no ground":
			body = _no_ground(_no_light(body))
		"flat noise":
			# For measuring only: the ground's value noise costs nothing.
			var fn: String = "float vnoise(vec2 p) {"
			if not body.contains(fn):
				return ""
			var fn4: String = "vec4 vnoise4(vec2 p) {"
			if not body.contains(fn4):
				return ""
			body = body.replace(fn, fn + "\n\treturn 0.5;").replace(fn4, fn4 + "\n\treturn vec4(0.5);")
		"old noise":
			# The ground noise as before 2026-12-26: hashes worked out on every pixel.
			if not body.contains(NEW_NOISE) or not body.contains(NEW_NOISE4) or not body.contains(NEW_FLOWERS):
				return ""
			body = body.replace(NEW_NOISE, OLD_NOISE).replace(NEW_NOISE4, OLD_NOISE4).replace(NEW_FLOWERS, OLD_FLOWERS)
		"no instance uniforms":
			if not body.contains(ANIM_LINE):
				return ""
			body = body.replace(ANIM_LINE, ANIM_INC.code).replace("instance uniform", "uniform")
		_:
			return ""
	if body == "":
		return ""
	return "shader_type spatial;\n" + body


## A new Shader with the variant's text, or null.
static func make(name: String) -> Shader:
	var text: String = code(name)
	if text == "":
		return null
	var s: Shader = Shader.new()
	s.code = text
	return s


static func _no_light(body: String) -> String:
	if body == "" or not body.contains(LIGHT_LINE):
		return ""
	var light: String = _cut_block(LIGHT_INC.code, "void light() {")
	if light == "":
		return ""
	return body.replace(LIGHT_LINE, light)


static func _no_ground(body: String) -> String:
	if body == "":
		return ""
	return _cut_block(body, GROUND_START)


## text without the block that starts at the first start (which holds its
## opening brace) and ends at the brace that closes it. "" if not found.
static func _cut_block(text: String, start: String) -> String:
	var at: int = text.find(start)
	if at < 0:
		return ""
	var open: int = text.find("{", at)
	var depth: int = 0
	for i: int in range(open, text.length()):
		var ch: String = text[i]
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return text.substr(0, at) + text.substr(i + 1)
	return ""
