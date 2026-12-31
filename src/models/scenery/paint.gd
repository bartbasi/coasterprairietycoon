# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Paint slots for the scenery and path items (docs/design/FEATURES.md, F1).
## Plants, rocks and water have none. Each row is [slot, own color as sRGB hex,
## finish]; a slot marks every vertex of that color in the model. The names of
## the slots are in each item's "paint_slots" in data/scenery, in the same order.
## Walls, roofs and edges have one slot (slot 0), the main color of the piece.

const PaintRides: GDScript = preload("res://src/models/rides/paint.gd")

## model id -> rows. Finish: 0.8 gloss, 0.6 metal, 1.0 matte.
const TABLE: Dictionary = {
	"fence_picket": [[0, "ffffff", 0.8], [0, "fff6e5", 0.8], [1, "38b6ff", 0.8]],
	"fence_plain": [[0, "9a6642", 1.0], [0, "6e4530", 1.0]],
	"bench": [[0, "ff6b57", 0.8], [1, "22305c", 0.6]],
	"litter_bin": [[0, "12b5b0", 0.8]],
	"lamp": [[0, "22305c", 0.6]],
	"planter": [[0, "38b6ff", 0.8]],
	"picnic_table": [[0, "9a6642", 1.0], [0, "6e4530", 1.0], [1, "38b6ff", 0.8]],
	"parasol_table": [[0, "ff6b57", 0.8], [1, "9a6642", 1.0], [1, "6e4530", 1.0]],
	"drinking_fountain": [[0, "3fa34d", 0.8], [1, "e0cba8", 1.0]],
	"text_sign": [[1, "9a6642", 1.0], [1, "6e4530", 1.0]],
}

## The walls, roofs and edges: slot 0 is the main color of the piece.
const MAIN: Array[String] = [
	"candy_edge_icing", "candy_roof_gumdrop", "candy_roof_icing",
	"candy_wall_door", "candy_wall_frosting", "candy_wall_wafer",
	"candy_wall_window", "castle_edge_eave", "castle_roof_cone",
	"castle_roof_tile", "castle_wall_battlement", "castle_wall_gate",
	"castle_wall_slit", "castle_wall_timber", "fair_edge_valance",
	"fair_roof_canopy", "fair_roof_pennant", "fair_wall_canvas",
	"fair_wall_door", "fair_wall_plank", "fair_wall_window",
	"jungle_edge_lintel", "jungle_roof_leaf", "jungle_roof_slab",
	"jungle_wall_carved", "jungle_wall_door", "jungle_wall_vines",
	"jungle_wall_window", "pirate_edge_rail", "pirate_roof_sail",
	"pirate_roof_thatch", "pirate_wall_door", "pirate_wall_harbor",
	"pirate_wall_hull", "pirate_wall_window", "roof_flat",
	"roof_path_glass", "roof_path_pergola", "roof_path_shelter",
	"space_edge_trim", "space_roof_dome", "space_roof_hatch",
	"space_wall_door", "space_wall_glass", "space_wall_panel",
	"spooky_edge_gutter", "spooky_roof_patched", "spooky_roof_slate",
	"spooky_wall_brick", "spooky_wall_crooked", "spooky_wall_door",
	"wall_brick", "west_edge_false_front", "west_roof_shingle",
	"west_roof_tin", "west_wall_adobe", "west_wall_door",
	"west_wall_plank", "west_wall_window_plank",
]


## Marks the slots of the model in place. Safe to call on any model.
static func apply(model_id: String, res: ModelResult) -> void:
	if MAIN.has(model_id):
		PaintRides.apply_main(res)
		return
	if res == null or not TABLE.has(model_id):
		return
	PaintRides.apply_rows(res, TABLE[model_id])
