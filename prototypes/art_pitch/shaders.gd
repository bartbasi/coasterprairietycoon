# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Shader code and materials for the art pitch. One spatial template covers
## the world, guests, water and bulbs; defines pick the style and the variant.
## Each style uses a handful of shared materials, never one per object.

const Styles = preload("res://prototypes/art_pitch/styles.gd")

const SPATIAL: String = """
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform float night = 0.0;
uniform float shadow_floor = 0.0;
uniform vec3 shade_color = vec3(0.3);
uniform vec3 shirts[12];
uniform vec3 pants[8];
uniform vec3 skins[4];
uniform vec3 hairs[6];
uniform vec3 deep = vec3(0.1, 0.3, 0.4);
uniform vec3 shallow = vec3(0.3, 0.6, 0.7);
uniform vec3 foam = vec3(0.9);
uniform float glow = 4.0;

varying vec3 v_col;
varying vec3 v_world;

void vertex() {
	v_col = COLOR.rgb;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef GUEST
	int si = int(INSTANCE_CUSTOM.r + 0.5);
	int pi = int(INSTANCE_CUSTOM.g + 0.5);
	int ki = int(INSTANCE_CUSTOM.b + 0.5);
	int hi = int(INSTANCE_CUSTOM.a + 0.5);
	float other = max(0.0, 1.0 - COLOR.r - COLOR.g - COLOR.b);
	v_col = shirts[si] * COLOR.r + pants[pi] * COLOR.g + skins[ki] * COLOR.b + hairs[hi] * other;
#endif
}

void fragment() {
	vec3 albedo = v_col;
#ifdef WATER
	float d = COLOR.a;
#ifdef STYLE_A
	albedo = mix(shallow, deep, smoothstep(0.08, 0.9, d));
	float ripple = sin(v_world.x * 0.9 + sin(v_world.z * 0.55) * 1.6) * sin(v_world.z * 0.8 + v_world.x * 0.2);
	albedo = mix(albedo, shallow * 1.12, smoothstep(0.78, 0.86, ripple) * 0.7);
	albedo = mix(albedo, foam, 1.0 - smoothstep(0.035, 0.07, d));
#endif
#ifdef STYLE_B
	albedo = d < 0.22 ? shallow : deep;
	float row = fract(v_world.z * 0.3 + 0.15 * sin(v_world.x * 0.25));
	float dash = step(0.55, sin(v_world.x * 0.7 + floor(v_world.z * 0.3) * 2.1));
	float stroke = dash * (1.0 - smoothstep(0.04, 0.07, abs(row - 0.5))) * step(0.3, d);
	albedo = mix(albedo, foam, stroke);
	albedo = mix(albedo, foam, 1.0 - step(0.045, d));
#endif
#ifdef STYLE_C
	albedo = mix(shallow, deep, smoothstep(0.0, 1.0, d) * 0.8);
	albedo = mix(albedo, foam, (1.0 - smoothstep(0.0, 0.035, d)) * 0.7);
	vec3 nw = normalize(vec3(sin(v_world.x * 3.1 + v_world.z * 1.2) * 0.012 + sin(v_world.z * 5.3) * 0.008, 1.0, cos(v_world.z * 2.7 - v_world.x * 0.9) * 0.012));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
#endif
#endif
	ALBEDO = albedo;
#ifdef STYLE_C
#ifdef WATER
	ROUGHNESS = 0.18;
	SPECULAR = 0.45;
#else
	ROUGHNESS = 0.82;
	SPECULAR = 0.3;
#endif
#else
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
#endif
#ifdef BULB
	EMISSION = albedo * night * glow;
#endif
#ifdef GUEST
	EMISSION = albedo * night * 0.3;
#endif
}

#ifdef STYLE_A
void light() {
	// Soft wrapped light, like painted wood or clay. Shadows only dim.
	float ndl = dot(NORMAL, LIGHT);
	float wrap = clamp((ndl + 0.4) / 1.4, 0.0, 1.0);
	float sh = mix(shadow_floor, 1.0, ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * wrap * sh;
}
#endif

#ifdef STYLE_B
void light() {
	// Three flat bands: shade, half tone and full light. The shade band
	// carries a fine printed dot screen. All light is done here, so the
	// shade color stands in for ambient light.
	float ndl = dot(NORMAL, LIGHT);
	float sh = smoothstep(0.4, 0.6, ATTENUATION);
	float l = ndl * sh;
	float band = smoothstep(0.02, 0.06, l) * 0.5 + smoothstep(0.22, 0.26, l) * 0.5;
	vec2 g = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy / 5.0;
	vec2 f = fract(g) - 0.5;
	float dots = 1.0 - smoothstep(0.24, 0.32, length(f));
	float shade = 1.0 - dots * 0.28 * (1.0 - step(0.25, band));
	DIFFUSE_LIGHT += shade_color * shade + LIGHT_COLOR / PI * band;
}
#endif
"""

const OUTLINE: String = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec3 ink = vec3(0.02);
uniform float width_px = 1.6;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 vn = mat3(MODELVIEW_MATRIX) * CUSTOM0.xyz;
	vec2 dir = (PROJECTION_MATRIX * vec4(vn, 0.0)).xy;
	float len = length(dir);
	if (len > 0.00001) {
		dir /= len;
	}
	clip.xy += dir * width_px * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	ALBEDO = ink;
}
"""

const HALO: String = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tint = vec3(1.0, 0.8, 0.5);
uniform float night = 0.0;
uniform float hard = 0.0;

void vertex() {
	// Face the camera, keep the instance size, and sit a little in front.
	float s = length(MODEL_MATRIX[0].xyz);
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 p = center + vec3(VERTEX.xy * s, 0.6);
	POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float a;
	if (hard > 0.5) {
		a = (1.0 - step(0.62, r)) * 0.35 + (1.0 - step(0.32, r)) * 0.45;
	} else {
		a = pow(max(0.0, 1.0 - r), 2.2);
	}
	ALBEDO = tint * a * night;
}
"""

const POOL: String = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform float night = 0.0;
uniform float hard = 0.0;
uniform float strength = 0.6;

void fragment() {
	float a = COLOR.a;
	float f;
	if (hard > 0.5) {
		f = step(0.18, a) * 0.55 + step(0.55, a) * 0.45;
	} else {
		f = a * a * (3.0 - 2.0 * a);
	}
	ALBEDO = COLOR.rgb * f * night * strength;
}
"""

const SKY: String = """
shader_type sky;

uniform vec3 top = vec3(0.8);
uniform vec3 bottom = vec3(0.6);

void sky() {
	float t;
	if (AT_CUBEMAP_PASS) {
		t = clamp(EYEDIR.y * 0.5 + 0.5, 0.0, 1.0);
	} else {
		t = 1.0 - SCREEN_UV.y;
	}
	COLOR = mix(bottom, top, t);
}
"""


static func _shader(code: String, defines: PackedStringArray) -> Shader:
	var head: String = ""
	for d: String in defines:
		head += "#define %s\n" % d
	var sh: Shader = Shader.new()
	# The defines go after the shader_type line.
	var first_break: int = code.find("\n", code.find("shader_type"))
	sh.code = code.substr(0, first_break + 1) + head + code.substr(first_break + 1)
	return sh


static func _vec3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


static func _vec3_list(style: Dictionary, key: String, count: int) -> PackedVector3Array:
	var cols: PackedColorArray = Styles.lin_list(style, key)
	var out: PackedVector3Array = PackedVector3Array()
	for i: int in count:
		var c: Color = cols[i % cols.size()]
		out.append(Vector3(c.r, c.g, c.b))
	return out


## Builds every material a style needs. Keys: solid, thin, guest, water,
## bulb, pool, halo, sky.
static func make(style: Dictionary) -> Dictionary:
	var tag: String = "STYLE_" + str(style["id"]).to_upper()
	var out: Dictionary = {}
	var shade: Vector3 = _vec3(Styles.lin(style, "ambient")) * float(style["ambient_energy"])
	for kind: String in ["solid", "thin", "guest", "water", "bulb"]:
		var defines: PackedStringArray = PackedStringArray([tag])
		if kind == "guest":
			defines.append("GUEST")
		elif kind == "water":
			defines.append("WATER")
		elif kind == "bulb":
			defines.append("BULB")
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = _shader(SPATIAL, defines)
		m.set_shader_parameter("shadow_floor", float(style["shadow_floor"]))
		m.set_shader_parameter("shade_color", shade)
		if kind == "guest":
			m.set_shader_parameter("shirts", _vec3_list(style, "shirts", 12))
			m.set_shader_parameter("pants", _vec3_list(style, "pants", 8))
			m.set_shader_parameter("skins", _vec3_list(style, "skins", 4))
			m.set_shader_parameter("hairs", _vec3_list(style, "hair", 6))
		if kind == "water":
			m.set_shader_parameter("deep", _vec3(Styles.lin(style, "water_deep")))
			m.set_shader_parameter("shallow", _vec3(Styles.lin(style, "water_shallow")))
			m.set_shader_parameter("foam", _vec3(Styles.lin(style, "water_foam")))
		out[kind] = m
	if bool(style["outline"]):
		var ol: ShaderMaterial = ShaderMaterial.new()
		ol.shader = _shader(OUTLINE, PackedStringArray())
		ol.set_shader_parameter("ink", _vec3(Styles.lin(style, "ink")))
		(out["solid"] as ShaderMaterial).next_pass = ol
		(out["guest"] as ShaderMaterial).next_pass = ol
		out["outline"] = ol
	var hard: float = 1.0 if str(style["id"]) == "b" else 0.0
	var halo: ShaderMaterial = ShaderMaterial.new()
	halo.shader = _shader(HALO, PackedStringArray())
	halo.set_shader_parameter("tint", _vec3(Styles.lin(style, "lamp_light")))
	halo.set_shader_parameter("hard", hard)
	out["halo"] = halo
	var pool: ShaderMaterial = ShaderMaterial.new()
	pool.shader = _shader(POOL, PackedStringArray())
	pool.set_shader_parameter("hard", hard)
	out["pool"] = pool
	var sky: ShaderMaterial = ShaderMaterial.new()
	sky.shader = _shader(SKY, PackedStringArray())
	out["sky"] = sky
	return out


## Day (0) or dusk (1) on every material that cares.
static func set_night(mats: Dictionary, style: Dictionary, amount: float) -> void:
	for key: String in ["solid", "thin", "guest", "water", "bulb", "halo", "pool"]:
		(mats[key] as ShaderMaterial).set_shader_parameter("night", amount)
	var shade_key: String = "night_ambient" if amount > 0.5 else "ambient"
	var energy_key: String = "night_ambient_energy" if amount > 0.5 else "ambient_energy"
	var shade: Vector3 = _vec3(Styles.lin(style, shade_key)) * float(style[energy_key])
	for key: String in ["solid", "thin", "guest", "water", "bulb"]:
		(mats[key] as ShaderMaterial).set_shader_parameter("shade_color", shade)
	var top: String = "night_top" if amount > 0.5 else "bg_top"
	var bottom: String = "night_bottom" if amount > 0.5 else "bg_bottom"
	(mats["sky"] as ShaderMaterial).set_shader_parameter("top", _vec3(Styles.lin(style, top)))
	(mats["sky"] as ShaderMaterial).set_shader_parameter("bottom", _vec3(Styles.lin(style, bottom)))
	if mats.has("outline"):
		var ink: Color = Styles.lin(style, "ink")
		(mats["outline"] as ShaderMaterial).set_shader_parameter("ink", _vec3(ink))
