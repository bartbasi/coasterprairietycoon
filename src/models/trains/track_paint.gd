# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Player colors for coasters and other tracked rides (FEATURES F1), in the
## order of PaintPalette.TRACK_SLOTS: 0 the rails, 1 the spine (and ties),
## 2 the supports, 3 the train. The track looks are built in their own
## colors (the look's "rail", "support" and "train_color"); this marks the
## finished triangles by those colors, so the look builders stay as they are:
## the rail color itself is the rails, its lighter and darker copies (ties,
## spine, walkways, frames) the spine, the support color and its copies the
## supports, and on a car the train color and its copies the train. A builder
## may mark parts itself first (MeshKit.paint_from()); marked parts are left
## alone. Unpainted, every vertex is as it was.

## Slot numbers, by the names in PaintPalette.TRACK_SLOTS (a test ties them).
const RAILS: int = 0
const SPINE: int = 1
const SUPPORTS: int = 2
const TRAIN: int = 3
## A copy of a color counts from this much darker to this much lighter.
const SHADE_MIN: float = 0.5
const SHADE_MAX: float = 1.25
## How close the color's make up must be (color over luminance).
const HUE_GAP: float = 0.05


## The own luminance per slot for a look: the shader keeps each vertex as
## light or dark against these (the spine's own is the rail color, so ties
## stay darker than the rails in any color).
static func lum_of(look: Dictionary) -> Vector4:
	var rail: float = maxf(MeshKit.lum(look.get("rail", Color.WHITE) as Color), 0.0001)
	var support: float = maxf(MeshKit.lum(look.get("support", Color.WHITE) as Color), 0.0001)
	var train: float = maxf(MeshKit.lum(look.get("train_color", Color.WHITE) as Color), 0.0001)
	return Vector4(rail, rail, support, train)


## Marks a track kit (track, stations, the bold far track) by the look's
## rail and support colors.
## from: the first vertex to look at (the ones before are marked already).
static func mark_track(kit: MeshKit, look: Dictionary, from: int = 0) -> void:
	var rail: Color = look.get("rail", Color.WHITE) as Color
	var support: Color = look.get("support", Color.WHITE) as Color
	var lums: Vector4 = lum_of(look)
	# A piece has some 3,000 vertices and a handful of colors, one after the other in
	# long runs: each color is judged once. Vertex by vertex this was four fifths of
	# the time a piece took to build.
	var cols: PackedColorArray = kit.cols
	var known: Dictionary[Color, Color] = {}
	var last: Color = Color(-1.0, -1.0, -1.0, -1.0)
	var marked: Color = last
	for i: int in range(maxi(0, from), cols.size()):
		var c: Color = cols[i]
		if c != last:
			last = c
			if known.has(c):
				marked = known[c]
			else:
				marked = _marked(c, rail, support)
				known[c] = marked
		if marked != c:
			cols[i] = marked
	kit.cols = cols
	for s: int in 3:
		if kit.paint_lum[s] <= 0.0:
			kit.paint_lum[s] = lums[s]


## A car mesh with the train color and its copies marked as the train slot.
## The same mesh comes back when nothing on it has the train color. A mesh
## built with its triangle lists kept (MeshKit.keep_lists()) is read from
## them: reading a mesh back from the server off the main thread holds the
## main thread up for about two frames.
static func mark_car(mesh: ArrayMesh, look: Dictionary) -> ArrayMesh:
	if mesh == null:
		return mesh
	var train: Color = look.get("train_color", Color.WHITE) as Color
	var surfaces: Array = []
	var any: bool = false
	var kept: Array = MeshKit.kept_lists(mesh)
	var from_kept: bool = kept.size() == 3 and mesh.get_surface_count() == 1
	var marked: PackedColorArray = PackedColorArray()
	for s: int in mesh.get_surface_count():
		var arrays: Array = []
		if from_kept:
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = kept[0]
			arrays[Mesh.ARRAY_NORMAL] = kept[1]
			# As the mesh stores them, as a read back would give them.
			arrays[Mesh.ARRAY_COLOR] = MeshKit.as_stored(kept[2] as PackedColorArray)
		else:
			arrays = mesh.surface_get_arrays(s)
		# The server can give nothing usable back (see MeshKit.lists_of()):
		# then the car stays as it was.
		if arrays.size() != Mesh.ARRAY_MAX or not (arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array):
			return mesh
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
		for i: int in cols.size():
			var c: Color = cols[i]
			if _paintable(c) and kin(c, train) > 0.0:
				c.a = MeshKit.finish_of(c.a) - MeshKit.PAINT_STEP * float(TRAIN + 1)
				cols[i] = c
				any = true
		arrays[Mesh.ARRAY_COLOR] = cols
		marked = cols
		surfaces.append([mesh.surface_get_primitive_type(s), arrays])
	if not any:
		return mesh
	var out: ArrayMesh = MeshKit.serial_mesh(surfaces)
	# The old mesh's lists have the colors from before the train was marked:
	# the new mesh keeps its own.
	for key: StringName in mesh.get_meta_list():
		if key != &"tris":
			out.set_meta(key, mesh.get_meta(key))
	if from_kept:
		out.set_meta("tris", [kept[0], kept[1], marked])
	return out


## How light c is against own (0.5 to 1.25) when it is a lighter or darker
## copy of it, else -1.
static func kin(c: Color, own: Color) -> float:
	var l: float = MeshKit.lum(c)
	var ol: float = MeshKit.lum(own)
	if l < 0.003 or ol < 0.003:
		return -1.0
	var k: float = l / ol
	if k < SHADE_MIN or k > SHADE_MAX:
		return -1.0
	if absf(c.r / l - own.r / ol) > HUE_GAP or absf(c.g / l - own.g / ol) > HUE_GAP or absf(c.b / l - own.b / ol) > HUE_GAP:
		return -1.0
	return k


## Painted, lacquered, metal and matte parts; never glass, lamps or water,
## and never a part already marked.
static func _paintable(c: Color) -> bool:
	return MeshKit.finish_of(c.a) >= 0.5 and MeshKit.slot_of(c.a) < 0


## The color as mark_track() leaves it: with its slot, or as it was.
static func _marked(c: Color, rail: Color, support: Color) -> Color:
	if not _paintable(c):
		return c
	var slot: int = -1
	var k: float = kin(c, rail)
	if k > 0.0:
		slot = RAILS if absf(k - 1.0) < 0.02 else SPINE
	elif kin(c, support) > 0.0:
		slot = SUPPORTS
	if slot < 0:
		return c
	return Color(c.r, c.g, c.b, MeshKit.finish_of(c.a) - MeshKit.PAINT_STEP * float(slot + 1))
