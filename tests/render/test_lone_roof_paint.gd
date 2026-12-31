# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A lone roof laid in several shades of one color takes a player color whole:
## every slope cell in those shades is in paint slot 0, and the bright patches
## and the rusty sheet keep their own color.

const K = preload("res://src/models/scenery/scenery_kit.gd")

## model id -> [shades that take paint, colors that must not].
const ROOFS: Dictionary = {
	"castle_roof_tile": [["#CC3A32", "#D84A3E", "#BC3030", "#DE5A48"], []],
	"west_roof_tin": [["#A9B8CE", "#93A5C0"], ["#C8603A"]],
	"west_roof_shingle": [["#B07A4E", "#8E5F3B", "#C99565", "#A06A43"], []],
	"spooky_roof_slate": [["#4F4390", "#6256B0", "#3E3475"], []],
	"spooky_roof_patched": [["#4A3F96", "#5B4AA8", "#3E3475"], ["#E58A2E", "#2FAEA6", "#B04E9A", "#D6A83A"]],
	"pirate_roof_thatch": [["#F0CF7A", "#E0B55A", "#F7DE96", "#D9A84A"], []],
}


func _near(c: Color, hex: String) -> bool:
	var h: Color = K.mt(hex)
	return absf(c.r - h.r) < 0.006 and absf(c.g - h.g) < 0.006 and absf(c.b - h.b) < 0.006


func test_every_shade_of_a_lone_roof_is_in_slot_zero() -> void:
	var style: ModelStyle = ModelStyle.new()
	for model: String in ROOFS:
		var res: ModelResult = SceneryModels.build(model, {"piece": "roof", "posts": false}, style)
		assert_not_null(res, model + " builds")
		if res == null:
			continue
		var c: PackedColorArray = res.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var painted: int = 0
		var missed: int = 0
		var wrong: int = 0
		for col: Color in c:
			var slot: int = MeshKit.slot_of(col.a)
			if slot == 0:
				painted += 1
			for hex: String in (ROOFS[model][0] as Array):
				if _near(col, hex) and slot != 0:
					missed += 1
			for hex: String in (ROOFS[model][1] as Array):
				if _near(col, hex) and slot == 0:
					wrong += 1
		assert_true(painted > 100, "%s: %d vertices take paint" % [model, painted])
		assert_eq(missed, 0, model + ": no slope shade is left out")
		assert_eq(wrong, 0, model + ": patches keep their color")


func test_paint_shades_marks_only_the_given_shades() -> void:
	var kit: MeshKit = MeshKit.new()
	kit.quad_flat(Vector3.ZERO, Vector3.RIGHT, Vector3(1, 0, 1), Vector3.BACK, K.mt("#AA0000"), Vector3.UP)
	var from: int = kit.cols.size()
	kit.quad_flat(Vector3.ZERO, Vector3.RIGHT, Vector3(1, 0, 1), Vector3.BACK, K.mt("#AA0000"), Vector3.UP)
	kit.quad_flat(Vector3.ZERO, Vector3.RIGHT, Vector3(1, 0, 1), Vector3.BACK, K.mt("#00AA00"), Vector3.UP)
	var shades: Array[Color] = [K.mt("#AA0000")]
	K.paint_shades(kit, from, shades)
	for i: int in kit.cols.size():
		var want: int = 0 if i >= from and i < from * 2 else -1
		assert_eq(MeshKit.slot_of(kit.cols[i].a), want, "vertex %d" % i)
	assert_near(kit.paint_lum.x, MeshKit.lum(K.mt("#AA0000")), 0.0001, "slot 0 keeps the shade's lightness")
