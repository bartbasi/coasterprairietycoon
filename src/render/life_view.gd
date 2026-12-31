# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name LifeView
extends Node3D
## Life away from the paths, by day: a loose flock of birds circling high
## up, butterflies over the lawn and one balloon drifting across the map.
## Two draw calls, no shadows. Everything moves from the view clock alone,
## so it reads the park and never changes it. Hidden at night and in rain;
## reduce motion slows it down like every other animation.

const BIRDS: int = 7
const BUTTERFLIES: int = 12
## Butterflies live in cells of this many meters, so they stay put in the
## world while the camera pans.
const FLUTTER_CELL: float = 26.0
const BIRD_HEIGHT: float = 26.0

var park: Park
var _wings: MultiMeshInstance3D
var _balloon: MeshInstance3D
var _t: float = 0.0


func setup(shown: Park, style: ModelStyle) -> void:
	park = shown
	for child: Node in get_children():
		child.queue_free()
	# One wing pair: tips up at y 1, flapped by scaling y per instance.
	var kit: MeshKit = MeshKit.new()
	var white: Color = ModelStyle.matte(Color.WHITE)
	# Dark wing tips (the instance color tints the rest): a gull from above,
	# and butterflies with dark edges. All one color, a bird read as a
	# stray arrow mark on the lawn.
	var dark: Color = ModelStyle.matte(style.color("navy"))
	for side: float in [-1.0, 1.0]:
		var a: Vector3 = Vector3(0.0, 0.0, -0.35)
		var c: Vector3 = Vector3(0.0, 0.0, 0.35)
		var tip: Vector3 = Vector3(side, 1.0, 0.1)
		var m1: Vector3 = a.lerp(tip, 0.62)
		var m2: Vector3 = c.lerp(tip, 0.62)
		kit.tri_flat(a, m1, m2, white, Vector3.UP)
		kit.tri_flat(a, m2, c, white, Vector3.UP)
		kit.tri_flat(m1, tip, m2, dark, Vector3.UP)
		kit.tri_flat(m2, m1, a, white, Vector3.DOWN)
		kit.tri_flat(c, m2, a, white, Vector3.DOWN)
		kit.tri_flat(m2, tip, m1, dark, Vector3.DOWN)
	# A slim body and tail on the flapping line (y 0, so the flap leaves it
	# alone): from above a bird reads as a bird, not a scrap of paper.
	var head: Vector3 = Vector3(0.0, 0.0, 0.6)
	var tail: Vector3 = Vector3(0.0, 0.0, -0.75)
	for side: float in [-1.0, 1.0]:
		kit.tri_flat(head, Vector3(side * 0.12, 0.0, 0.0), tail, white, Vector3.UP)
		kit.tri_flat(tail, Vector3(side * 0.12, 0.0, 0.0), head, white, Vector3.DOWN)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = kit.build(false)
	mm.instance_count = BIRDS + BUTTERFLIES
	var candy: PackedColorArray = style.color_list("candy")
	for i: int in mm.instance_count:
		# Birds are a soft grey white with dark tips: plain white read as
		# litter on the grass, plain slate as stray marks.
		var c: Color = Color(0.86, 0.88, 0.92) if i < BIRDS else candy[i % candy.size()]
		mm.set_instance_color(i, c)
	_wings = MultiMeshInstance3D.new()
	_wings.name = "Wings"
	_wings.multimesh = mm
	_wings.material_override = style.material()
	_wings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wings)
	var b: MeshKit = MeshKit.new()
	b.sphere(Vector3(0.0, 1.6, 0.0), 1.0, ModelStyle.gloss(style.color("red")), 8, 6, false, Vector3(1.0, 1.15, 1.0))
	b.cylinder(Vector3(0.0, 0.85, 0.0), Vector3(0.0, 1.25, 0.0), 0.45, 0.85, 8, ModelStyle.gloss(style.color("sun")), false, false)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.15, 0.0)), Vector3(0.32, 0.22, 0.32), ModelStyle.matte(style.color("wood")))
	_balloon = MeshInstance3D.new()
	_balloon.name = "Balloon"
	_balloon.mesh = b.build(false)
	_balloon.material_override = style.material()
	_balloon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_balloon)
	visible = false


## Per frame. focus is the camera focus, night 0 to 1, rain 0 to 1.
func update_view(delta: float, focus: Vector3, night: float, rain: float, motion: float) -> void:
	visible = park != null and _wings != null and night < 0.35 and rain < 0.05
	if not visible:
		return
	_t += delta * motion
	var mm: MultiMesh = _wings.multimesh
	var w: World = park.world
	# Birds: a loose flock wheeling round a point that wanders slowly.
	var hub: Vector3 = Vector3(focus.x + sin(_t * 0.031) * 40.0, 0.0, focus.z + cos(_t * 0.023) * 40.0)
	for i: int in BIRDS:
		var a: float = _t * 0.22 + float(i) * 0.5
		var rad: float = 16.0 + float(i % 3) * 3.0
		var p: Vector3 = hub + Vector3(cos(a) * rad, BIRD_HEIGHT + sin(_t * 0.7 + float(i)) * 1.5, sin(a) * rad)
		var heading: Vector3 = Vector3(-sin(a), 0.0, cos(a))
		var flap: float = sin(_t * 7.0 + float(i) * 1.3) * 0.7 if (i + int(_t * 0.4)) % 3 != 0 else 0.15
		mm.set_instance_transform(i, _wing_xf(p, heading, 1.1, flap))
	# Butterflies: each cell near the focus holds one, fluttering round its
	# middle near the grass.
	var cx: int = floori(focus.x / FLUTTER_CELL)
	var cz: int = floori(focus.z / FLUTTER_CELL)
	for k: int in BUTTERFLIES:
		var cell: Vector2i = Vector2i(cx - 2 + k % 4, cz - 1 + k / 4)
		var h: int = absi(cell.x * 73856093 ^ cell.y * 19349663)
		var mid: Vector2 = (Vector2(cell) + Vector2(float(h % 97) / 97.0, float(h % 89) / 89.0)) * FLUTTER_CELL
		var s: float = _t * (0.5 + float(h % 7) * 0.05) + float(h % 13)
		var at: Vector2 = mid + Vector2(sin(s) * 2.5 + sin(s * 2.3) * 0.8, cos(s * 0.8) * 2.0)
		var y: float = w.ground_at(at.x, at.y) + 0.8 + sin(s * 3.1) * 0.35
		var dir: Vector3 = Vector3(cos(s) * 2.5, 0.0, -sin(s * 0.8) * 1.6)
		mm.set_instance_transform(BIRDS + k, _wing_xf(Vector3(at.x, y, at.y), dir, 0.3, sin(_t * 16.0 + float(k)) * 0.9))
	# The balloon drifts across the whole map and comes round again.
	var span: Vector2 = Vector2(float(w.width), float(w.height)) * World.TILE
	if span.x > 0.0:
		var u: float = fposmod(_t * 0.9, span.x + 80.0) - 40.0
		var bz: float = span.y * 0.35 + sin(_t * 0.05) * span.y * 0.1
		_balloon.position = Vector3(u, 30.0 + sin(_t * 0.3) * 2.0, bz)


static func _wing_xf(p: Vector3, heading: Vector3, size: float, flap: float) -> Transform3D:
	var fwd: Vector3 = heading.normalized() if heading.length_squared() > 0.0001 else Vector3.FORWARD
	var right: Vector3 = Vector3.UP.cross(fwd).normalized()
	var b: Basis = Basis(right * size, Vector3.UP * size * flap, fwd * size)
	return Transform3D(b, p)
