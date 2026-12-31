# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Paint slots for the flat rides (docs/design/FEATURES.md, F1). After a model is
## built, every vertex whose color is the slot's own color (or a lighter or
## darker side of it, same finish) is marked as that slot, in the base mesh and
## in every moving part (MeshKit.paint_color). A model with no row here, or a
## slot with no row, stays vertex for vertex as it was. The names of the slots
## are in each ride's "paint_slots" in data/rides, in the same order.
##
## model id -> [[slot, own color as sRGB hex, finish], ...]. The finish is the
## vertex alpha: 0.8 gloss, 0.6 metal, 0.4 glass, 1.0 matte.

const TABLE: Dictionary = {
	"big_wheel": [[0, "2a5ae3", 0.8], [1, "ff6a56", 0.8], [2, "f2b132", 0.6], [3, "fff6e5", 0.8]],
	"bumper_boats": [[0, "fff6e5", 0.8], [1, "0d87c8", 0.8], [2, "f2b132", 0.6], [3, "ff6a56", 0.8]],
	"bumper_cars": [[0, "834fe6", 0.8], [1, "2a5ae3", 0.8], [2, "f2b132", 0.6], [3, "38b6ff", 0.8]],
	"carousel": [[0, "38b6ff", 0.8], [1, "fff6e5", 0.8], [2, "f2b132", 0.6], [3, "e83d9b", 0.8]],
	"cinema_3d": [[0, "2a5ae3", 1.0], [1, "f0353d", 0.8], [2, "f2b132", 0.6], [3, "ffd02a", 1.0]],
	"circus_tent": [[0, "f0353d", 1.0], [1, "fff6e5", 1.0], [2, "2a5ae3", 0.8], [3, "ffd02a", 1.0]],
	"flip_gondola": [[0, "ff8fc4", 0.8], [1, "4ddba6", 0.8], [2, "f2b132", 0.6], [3, "ffdbea", 0.8]],
	"freefall_tower": [[0, "834fe6", 0.8], [1, "e83d9b", 0.8], [2, "f2b132", 0.6], [3, "d8d0f5", 0.8]],
	"fun_house": [[0, "ffd02a", 1.0], [1, "0db4af", 1.0], [2, "f2b132", 0.6], [3, "ff9322", 1.0]],
	"great_pendulum": [[0, "ffffff", 0.8], [1, "ff9322", 0.8], [2, "f2b132", 0.6], [3, "e83d9b", 0.8]],
	"haunted_house": [[0, "834fe6", 1.0], [1, "2a5ae3", 1.0], [2, "f2b132", 0.6], [3, "cfc8bc", 1.0]],
	"hedge_maze": [[0, "e83d9b", 0.8], [1, "ffffff", 0.8]],
	"looping_ship": [[0, "ff6a56", 0.8], [1, "0db4af", 0.8], [2, "f2b132", 0.6], [3, "ffffff", 0.8]],
	"mini_golf": [[0, "ffffff", 0.8], [1, "ffd02a", 1.0], [2, "ff6a56", 1.0]],
	"motion_simulator": [[0, "38b6ff", 0.8], [1, "ff6a56", 0.8], [2, "f2b132", 0.6], [3, "ffd97c", 0.8]],
	"observation_tower": [[0, "4ddba6", 0.8], [1, "ff6a56", 0.8], [2, "f2b132", 0.6], [3, "38b6ff", 0.8]],
	"rising_ring": [[0, "ff9322", 0.8], [1, "834fe6", 0.8], [2, "f2b132", 0.6], [3, "38b6ff", 0.8]],
	"rocket_tower": [[0, "f0353d", 0.8], [1, "ff9322", 0.8], [2, "f2b132", 0.6], [3, "38b6ff", 0.8]],
	"rowing_boats": [[0, "f0353d", 0.8], [1, "ffd02a", 0.8], [2, "f2b132", 0.6], [3, "89552e", 0.8]],
	"spin_drum": [[0, "2a5ae3", 0.8], [1, "8d9bea", 0.8], [2, "f2b132", 0.6], [3, "38b6ff", 0.8]],
	"spinning_cups": [[0, "0db4af", 0.8], [1, "fff6e5", 0.8], [2, "f2b132", 0.6], [3, "834fe6", 0.8]],
	"spiral_slide": [[0, "e83d9b", 0.8], [1, "38b6ff", 0.8], [2, "f2b132", 0.6], [3, "4ddba6", 0.8]],
	"swan_boats": [[0, "ff8fc4", 0.8], [1, "834fe6", 0.8], [2, "f2b132", 0.6], [3, "89552e", 0.8]],
	"swing_tower": [[0, "ffffff", 0.8], [1, "4ddba6", 0.8], [2, "e83d9b", 0.8], [3, "ffd02a", 0.8]],
	"swinging_ship": [[0, "2a5ae3", 0.8], [1, "fff6e5", 1.0], [2, "f2b132", 0.6], [3, "38b6ff", 0.8]],
	"twisting_arm": [[0, "834fe6", 0.8], [1, "ff8fc4", 0.8], [2, "f2b132", 0.6], [3, "ffdbea", 0.8]],
}


## Marks the slots of the model in place. Safe to call on any model.
static func apply(model_id: String, res: ModelResult) -> void:
	if res == null or not TABLE.has(model_id):
		return
	apply_rows(res, TABLE[model_id])


## The same for any rows ([[slot, hex, finish], ...]). Used by the stall table too.
static func apply_rows(res: ModelResult, rows: Array) -> void:
	if res == null:
		return
	if res.mesh != null:
		res.mesh = _painted(res.mesh, rows)
	for part: Dictionary in res.parts:
		var m: Variant = part.get("mesh")
		if m is ArrayMesh:
			part["mesh"] = _painted(m as ArrayMesh, rows)


## The mesh with the rows' colors marked as slots. Reads the mesh's kept
## triangle lists when it has them (built on a worker), so nothing is read
## back from the server there (MeshKit.lists_of()).
static func _painted(mesh: ArrayMesh, rows: Array) -> ArrayMesh:
	var lists: Array = MeshKit.lists_of(mesh)
	if lists.is_empty():
		return mesh
	var kit: MeshKit = MeshKit.new()
	kit.verts = lists[0]
	kit.norms = lists[1]
	# As the mesh stores them, so the kept lists mark the same vertices a
	# read back would.
	kit.cols = MeshKit.as_stored(lists[2] as PackedColorArray)
	for row: Array in rows:
		var fin: float = float(row[2])
		var own: Color
		if row[1] is Color:
			own = row[1]
		else:
			own = Color.html("#" + str(row[1])).srgb_to_linear()
		own.a = fin
		# A mesh keeps its vertex colors in 8 bits per channel, so a color given
		# as a hex is set to the nearest color the mesh really has, when one of
		# the same finish is close.
		var best: float = 0.0006
		var snapped: Color = own
		for i: int in range(0, kit.cols.size(), 3):
			var vc: Color = kit.cols[i]
			if absf(MeshKit.finish_of(vc.a) - MeshKit.finish_of(fin)) > 0.01:
				continue
			var dr: float = vc.r - own.r
			var dg: float = vc.g - own.g
			var db: float = vc.b - own.b
			var dd: float = dr * dr + dg * dg + db * db
			if dd < best:
				best = dd
				snapped = vc
		snapped.a = fin
		kit.paint_color(int(row[0]), snapped)
	# build() keeps the new mesh's own lists where lists are kept; the old
	# mesh's lists have the colors before the paint, so they never come along.
	var out: ArrayMesh = kit.build()
	for key: StringName in mesh.get_meta_list():
		if key != &"paint_lum" and key != &"tris":
			out.set_meta(key, mesh.get_meta(key))
	return out


## Marks slot 0 as the main color of the model: the color group (same finish,
## same hue, any lightness) with the most surface in the base mesh, not
## counting glass and glow. For walls, roofs and edges that have one slot.
static func apply_main(res: ModelResult) -> void:
	if res == null or res.mesh == null or res.mesh.get_surface_count() != 1:
		return
	var lists: Array = MeshKit.lists_of(res.mesh)
	if lists.is_empty():
		return
	var v: PackedVector3Array = lists[0]
	var c: PackedColorArray = MeshKit.as_stored(lists[2] as PackedColorArray)
	var tri: PackedInt32Array = PackedInt32Array()
	for i: int in v.size():
		tri.append(i)
	var area: Dictionary = {}
	var best: Dictionary = {}
	var keys: Array[String] = []
	for t: int in tri.size() / 3:
		var a: int = tri[t * 3]
		var b: int = tri[t * 3 + 1]
		var d: int = tri[t * 3 + 2]
		var col: Color = c[a]
		var fin: float = MeshKit.finish_of(col.a)
		if fin > 0.3 and fin < 0.5 or fin < 0.3:
			continue
		var lum: float = maxf(0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b, 0.0001)
		var key: String = "%d_%d_%d_%d" % [roundi(fin * 5.0), roundi(col.r / lum * 3.0), roundi(col.g / lum * 3.0), roundi(col.b / lum * 3.0)]
		var ar: float = 0.5 * (v[b] - v[a]).cross(v[d] - v[a]).length()
		if not area.has(key):
			area[key] = 0.0
			best[key] = [0.0, col]
			keys.append(key)
		area[key] = float(area[key]) + ar
		if ar > float((best[key] as Array)[0]):
			best[key] = [ar, col]
	var top: String = ""
	for key: String in keys:
		if top == "" or float(area[key]) > float(area[top]):
			top = key
	if top == "":
		return
	var own: Color = (best[top] as Array)[1]
	apply_rows(res, [[0, Color(own.r, own.g, own.b), MeshKit.finish_of(own.a)]])
