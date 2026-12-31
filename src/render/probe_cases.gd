# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Switches that the render probe (src/render/render_probe.gd) on the phone
## and the bench (tests/render/busy_bench.gd) on the PC turn on and off, to
## measure each against the picture as it is. A case changes only how the
## view draws, never the park, and off puts back what on found.
##
## The cases fall in three groups. What the sun's shadows cost, split into
## drawing the shadow map and reading it on every pixel. What the ground
## shader costs. And the changes of 2026-12-26 one by one, "old ..." putting
## back the way it was before, so the phone shows what each one saved.

const NAMES: Array[String] = [
	"no sun shadows",
	"shadow map only",
	"filter hard",
	"filter very low",
	"filter low",
	"atlas 2048",
	"filter hard atlas 2048",
	"ground casts none",
	"terrain plain",
	"terrain lite",
	"msaa off",
	"all old",
	"rides tiny",
	"crowd far",
	"rides cast none",
	"ride shadows rough",
	"models no ground",
]

const ProbeShaders = preload("res://src/render/probe_shaders.gd")
const ViewQuality = preload("res://src/render/view_quality.gd")
const MeshFar = preload("res://src/render/mesh_far.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")

const FILTER_SETTING: String = "rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"
const ATLAS_SETTING: String = "rendering/lights_and_shadows/directional_shadow/size"
const BITS_SETTING: String = "rendering/lights_and_shadows/directional_shadow/16_bits"

## The soft shadow filter quality to go back to: -1 the project setting
## (with the phone's .mobile value on the phone). The bench sets it when it
## picks another.
static var filter_base: int = -1
## What on found, by case name, for off to put back.
static var _held: Dictionary[String, Variant] = {}


## Turns one case on or off. False for a name it does not know, or a view
## that lacks what the case needs.
static func apply(view: ParkView, name: String, on: bool) -> bool:
	if view == null:
		return false
	var sun: DirectionalLight3D = view.lighting.sun if view.lighting != null else null
	match name:
		"no sun shadows":
			if sun == null:
				return false
			_flip_bool(name, on, sun, "shadow_enabled", false)
		"shadow map only":
			# Opacity 0 skips reading the map on every pixel; the map is still
			# drawn.
			if sun == null:
				return false
			_flip_float(name, on, sun, "shadow_opacity", 0.0)
		"filter hard", "filter very low", "filter low":
			var q: int = ["filter hard", "filter very low", "filter low"].find(name)
			ViewQuality.set_filter(q if on else _filter_base())
		"filter hard atlas 2048":
			apply(view, "filter hard", on)
			apply(view, "atlas 2048", on)
		"atlas 2048":
			var size: int = ViewQuality.atlas_now if ViewQuality.atlas_now >= 0 else int(ProjectSettings.get_setting_with_override(ATLAS_SETTING))
			if on:
				_held[name] = size
				ViewQuality.set_atlas(2048)
			elif _held.has(name):
				ViewQuality.set_atlas(int(_held[name]))
				_held.erase(name)
		"ground casts none":
			if view.terrain == null:
				return false
			for gi: GeometryInstance3D in _ground_nodes(view):
				var key: String = name + str(gi.get_instance_id())
				if on:
					_held[key] = gi.cast_shadow
					gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif _held.has(key):
					gi.cast_shadow = _held[key] as GeometryInstance3D.ShadowCastingSetting
					_held.erase(key)
		"all old":
			# Every change of 2026-12-26 put back at once.
			apply(view, "filter low", on)
			apply(view, "ground shader old noise", on)
		"rides tiny":
			# Every ride and stall mesh with the corners closer than 6 cm merged:
			# what detail under a pixel at the start zoom costs.
			if view.rides == null:
				return false
			_swap_meshes(name, on, view.rides, func(m: Mesh) -> Mesh: return MeshFar.tiny(m as ArrayMesh, 0.06) if m is ArrayMesh else m)
		"ride shadows rough":
			# The rides' shadow only copies merged at 35 cm instead of 20.
			if view.rides == null:
				return false
			var keep: Dictionary[Mesh, Mesh] = {}
			_swap_meshes(name, on, view.rides, func(m: Mesh) -> Mesh:
				if not (m is ArrayMesh):
					return m
				if not keep.has(m):
					keep[m] = MeshFar.cluster(m as ArrayMesh, 0.35)
				return keep[m], true)
		"crowd far":
			# The crowd drawn with its far figures.
			if view.crowd == null:
				return false
			var c: CrowdView = view.crowd
			var pairs: Dictionary = {c.guest_mid_mesh: c.guest_far_mesh, c.staff_mid_mesh: c.staff_far_mesh, c.guest_mesh: c.guest_far_mesh, c.staff_mesh: c.staff_far_mesh}
			_swap_meshes(name, on, view.crowd, func(m: Mesh) -> Mesh: return pairs.get(m, m))
		"rides cast none":
			if view.rides == null:
				return false
			for gi: Node in view.rides.find_children("*", "GeometryInstance3D", true, false):
				var g: GeometryInstance3D = gi as GeometryInstance3D
				var key: String = name + str(g.get_instance_id())
				# A shadow only copy (a ride's rough proxy) is hidden: turned to
				# "off" it would be drawn on screen over the model, which is what
				# made this case slower on the phone.
				var only: bool = g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				if on:
					_held[key] = [g.cast_shadow, g.visible]
					if only:
						g.visible = false
					else:
						g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif _held.has(key):
					g.cast_shadow = (_held[key] as Array)[0] as GeometryInstance3D.ShadowCastingSetting
					g.visible = bool((_held[key] as Array)[1])
					_held.erase(key)
		"models no ground":
			# The models' material drawn with the solid shader minus the
			# ground's code: what the ground's long branch costs every model.
			var sm: ShaderMaterial = ModelStyle.shared("solid")
			if on:
				var sh: Shader = ProbeShaders.make("no ground")
				if sh == null:
					return false
				_held[name] = sm.shader
				sm.shader = sh
			elif _held.has(name):
				sm.shader = _held[name] as Shader
				_held.erase(name)
		"terrain plain":
			_flip_param(name, on, ModelStyle.shared("ground"), "detail", 0.0)
		"terrain lite":
			_flip_param(name, on, ModelStyle.shared("ground"), "lite", 1.0)
		"msaa off":
			var vp: Viewport = view.get_viewport()
			if vp == null:
				return false
			if on:
				_held[name] = vp.msaa_3d
				vp.msaa_3d = Viewport.MSAA_DISABLED
			elif _held.has(name):
				vp.msaa_3d = _held[name] as Viewport.MSAA
				_held.erase(name)
		_:
			# "ground param <name> <value>": one value of the ground material.
			if name.begins_with("ground param "):
				var bits: PackedStringArray = name.split(" ")
				if bits.size() < 4:
					return false
				# The bench writes spaces for underscores: park on is park_on.
				_flip_param(name, on, ModelStyle.shared("ground"), "_".join(bits.slice(2, bits.size() - 1)), bits[bits.size() - 1].to_float())
				return true
			# "ground shader <variant>": the ground material drawn with one of
			# ProbeShaders' variants.
			if not name.begins_with("ground shader "):
				return false
			var m: ShaderMaterial = ModelStyle.shared("ground")
			if on:
				var s: Shader = ProbeShaders.make(name.trim_prefix("ground shader "))
				if s == null:
					return false
				_held[name] = m.shader
				m.shader = s
			elif _held.has(name):
				m.shader = _held[name] as Shader
				_held.erase(name)
	return true


static func _filter_base() -> int:
	return filter_base if filter_base >= 0 else int(ProjectSettings.get_setting_with_override(FILTER_SETTING))


## The terrain's ground meshes.
static func _ground_nodes(view: ParkView) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for chunk: Node in view.terrain.get_children():
		var g: GeometryInstance3D = chunk.get_node_or_null("Ground") as GeometryInstance3D
		if g != null:
			out.append(g)
	return out


## Every mesh under root, of mesh and multimesh nodes, put through swap (on)
## or back (off).
static func _swap_meshes(name: String, on: bool, root: Node, swap: Callable, shadow_only: bool = false) -> void:
	for n: Node in root.find_children("*", "", true, false):
		if shadow_only and not (n is GeometryInstance3D and (n as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY):
			continue
		var key: String = name + str(n.get_instance_id())
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			if on and mi.mesh != null:
				_held[key] = mi.mesh
				mi.mesh = swap.call(mi.mesh) as Mesh
			elif not on and _held.has(key):
				mi.mesh = _held[key] as Mesh
				_held.erase(key)
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			if on and mm.mesh != null:
				_held[key] = mm.mesh
				mm.mesh = swap.call(mm.mesh) as Mesh
			elif not on and _held.has(key):
				mm.mesh = _held[key] as Mesh
				_held.erase(key)


static func _flip_bool(name: String, on: bool, obj: Object, prop: String, value: bool) -> void:
	if on:
		_held[name] = obj.get(prop)
		obj.set(prop, value)
	elif _held.has(name):
		obj.set(prop, _held[name])
		_held.erase(name)


static func _flip_float(name: String, on: bool, obj: Object, prop: String, value: float) -> void:
	if on:
		_held[name] = obj.get(prop)
		obj.set(prop, value)
	elif _held.has(name):
		obj.set(prop, _held[name])
		_held.erase(name)


static func _flip_param(name: String, on: bool, m: ShaderMaterial, param: String, value: float) -> void:
	if on:
		_held[name] = m.get_shader_parameter(param)
		m.set_shader_parameter(param, value)
	elif _held.has(name):
		m.set_shader_parameter(param, _held[name])
		_held.erase(name)
