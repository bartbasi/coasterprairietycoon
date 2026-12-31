# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Night dress for the flat rides that read weakest in the dark: a ring of
## chasing glow bulbs along the edge of the base and a spinning glow topper,
## either a star on a pole at the back corner or a tilted ring of bulbs over
## the middle. Added as parts after the ride is built, inside its footprint
## (the box of its own mesh), so saved parks stand where they stood. Pure
## code, no scene access.

## ride model id -> [topper ("star" or "halo"), bulb colors, topper height]
const TABLE: Dictionary = {
	"hedge_maze": ["none", ["mint", "yellow"], 0.0],
	"mini_golf": ["none", ["sun", "mint"], 0.0],
	"fun_house": ["none", ["hot_pink", "yellow"], 0.0],
	"spiral_slide": ["none", ["sky", "hot_pink"], 0.0],
	"observation_tower": ["halo", ["yellow", "sky"], 0.0],
	"motion_simulator": ["halo", ["mint", "sky"], 0.0],
	"spinning_cups": ["halo", ["hot_pink", "yellow"], 0.0],
	"carousel": ["halo", ["yellow", "hot_pink"], 0.0],
	"twisting_arm": ["star", ["hot_pink", "sky"], 6.5],
	"swing_tower": ["halo", ["orange", "yellow"], 0.0],
}


static func apply(model_id: String, res: ModelResult) -> void:
	if res == null or res.mesh == null:
		return
	_light_up(model_id, res)
	if not TABLE.has(model_id):
		return
	var row: Array = TABLE[model_id]
	var names: Array = row[1]
	var cols: Array[Color] = []
	for n: Variant in names:
		cols.append(SceneryKit.gw(str(n)))
	var box: AABB = res.mesh.get_aabb()
	var x0: float = box.position.x + 0.2
	var x1: float = box.end.x - 0.2
	var z0: float = box.position.z + 0.2
	var z1: float = box.end.z - 0.2
	# Chasing bulbs along the rim of the base.
	var kit: MeshKit = MeshKit.new()
	var corners: Array[Vector3] = [Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0), Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1)]
	var k: int = 0
	for i: int in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var count: int = maxi(2, int(a.distance_to(b) / 0.9))
		for j: int in count:
			var p: Vector3 = a.lerp(b, float(j) / float(count))
			SceneryKit.bulb(kit, Vector3(p.x, 0.25, p.z), 0.13, cols[k % cols.size()])
			k += 1
	# A neon strip along the edge of the base, so the ride has its own lit floor.
	var neon: Color = cols[0]
	kit.block(Vector3(x0 - 0.05, 0.05, z0 - 0.05), Vector3(x1 + 0.05, 0.16, z0 + 0.05), neon, 0.0)
	kit.block(Vector3(x0 - 0.05, 0.05, z1 - 0.05), Vector3(x1 + 0.05, 0.16, z1 + 0.05), neon, 0.0)
	kit.block(Vector3(x0 - 0.05, 0.05, z0), Vector3(x0 + 0.05, 0.16, z1), neon, 0.0)
	kit.block(Vector3(x1 - 0.05, 0.05, z0), Vector3(x1 + 0.05, 0.16, z1), neon, 0.0)
	var topper: String = str(row[0])
	var top: float = box.end.y
	var cx: float = (box.position.x + box.end.x) * 0.5
	var cz: float = (box.position.z + box.end.z) * 0.5
	if topper == "none":
		pass
	elif topper == "star":
		var h: float = float(row[2])
		if h <= 0.0:
			h = minf(maxf(top * 0.8, 4.0), 7.0)
		var px: float = x0 + 0.5
		var pz: float = z0 + 0.5
		kit.cylinder(Vector3(px, 0.0, pz), Vector3(px, h, pz), 0.07, 0.05, 5, SceneryKit.me("navy"), true, false)
		var sk: MeshKit = MeshKit.new()
		sk.star(Transform3D.IDENTITY, 1.1, 0.14, SceneryKit.gw(str(names[0])))
		sk.star(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.14)), 0.6, 0.08, SceneryKit.gw(str(names[1])))
		ContentUtil.add_part(res, sk, Transform3D(Basis.IDENTITY, Vector3(px, h + 1.0, pz)), -1, "spin", Vector3.UP, 1.4, 0.0, 0.0)
	else:
		var hk: MeshKit = MeshKit.new()
		for i2: int in 10:
			var ang: float = TAU * float(i2) / 10.0
			SceneryKit.bulb(hk, Vector3(cos(ang) * 1.1, 0.0, sin(ang) * 1.1), 0.1, cols[i2 % cols.size()])
		hk.torus(Transform3D.IDENTITY, 1.1, 0.03, SceneryKit.me("navy"), 14, 4)
		ContentUtil.add_part(res, hk, Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(cx, top + 0.9, cz)), -1, "spin", Vector3.UP, 1.2, 0.0, 0.0)
	ContentUtil.add_part(res, kit, Transform3D.IDENTITY, -1, "bob", Vector3.UP, 0.0, 0.0, 0.0)



## Night light from within: glow points over the base of any flat ride that has
## fewer than six (a ride with a lit canopy of its own keeps its own). The
## hedge maze gets a spread of lamps down its alleys.
static func _light_up(model_id: String, res: ModelResult) -> void:
	if res.lights.size() >= 6:
		return
	var box: AABB = res.mesh.get_aabb()
	var cx: float = (box.position.x + box.end.x) * 0.5
	var cz: float = (box.position.z + box.end.z) * 0.5
	var hx: float = (box.end.x - box.position.x) * 0.5
	var hz: float = (box.end.z - box.position.z) * 0.5
	var out: Array[Vector3] = []
	for p: Vector3 in res.lights:
		out.append(p)
	if model_id == "hedge_maze":
		for ix: int in 3:
			for iz: int in 3:
				out.append(Vector3(cx + (float(ix) - 1.0) * hx * 0.55, 1.4, cz + (float(iz) - 1.0) * hz * 0.55))
	else:
		var y: float = clampf(box.end.y * 0.2, 0.9, 2.0)
		for sx: float in [-0.6, 0.6]:
			for sz: float in [-0.6, 0.6]:
				out.append(Vector3(cx + sx * hx, y, cz + sz * hz))
		out.append(Vector3(cx, minf(box.end.y * 0.5, 4.0), cz))
	res.lights = out
