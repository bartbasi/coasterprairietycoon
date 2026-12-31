# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SceneryModels
extends RefCounted
## Model builders for scenery and path items, by model id. General items live
## in plants.gd and props.gd. Each theme has its own file, theme_<name>.gd,
## whose build(id, style) returns null for an id it does not know.

const PAINT: GDScript = preload("res://src/models/scenery/paint.gd")
const PLANTS: GDScript = preload("res://src/models/scenery/plants.gd")
const PROPS: GDScript = preload("res://src/models/scenery/props.gd")
const THEME_FAIR: GDScript = preload("res://src/models/scenery/theme_fair.gd")
const THEME_WEST: GDScript = preload("res://src/models/scenery/theme_west.gd")
const THEME_PIRATE: GDScript = preload("res://src/models/scenery/theme_pirate.gd")
const THEME_SPACE: GDScript = preload("res://src/models/scenery/theme_space.gd")
const THEME_JUNGLE: GDScript = preload("res://src/models/scenery/theme_jungle.gd")
const THEME_CASTLE: GDScript = preload("res://src/models/scenery/theme_castle.gd")
const THEME_SPOOKY: GDScript = preload("res://src/models/scenery/theme_spooky.gd")
const THEME_CANDY: GDScript = preload("res://src/models/scenery/theme_candy.gd")
const LANDMARKS: GDScript = preload("res://src/models/scenery/landmarks.gd")
const NATURE: GDScript = preload("res://src/models/scenery/nature.gd")
const FUN: GDScript = preload("res://src/models/scenery/fun.gd")

## Themed builders by theme prefix.
const THEMES: Dictionary = {
	"fair": THEME_FAIR,
	"west": THEME_WEST,
	"pirate": THEME_PIRATE,
	"space": THEME_SPACE,
	"jungle": THEME_JUNGLE,
	"castle": THEME_CASTLE,
	"spooky": THEME_SPOOKY,
	"candy": THEME_CANDY,
	"landmarks": LANDMARKS,
	"nature": NATURE,
	"fun": FUN,
}

## id -> [builder, kind]. A themed piece is [theme name, its own id].
const ITEMS: Dictionary = {
	"tree_oak": ["plants", "oak"],
	"tree_maple": ["plants", "maple"],
	"tree_pine": ["plants", "pine"],
	"tree_birch": ["plants", "birch"],
	"tree_blossom": ["plants", "blossom"],
	"bush_round": ["plants", "bush"],
	"hedge": ["plants", "hedge"],
	"flower_bed": ["plants", "flower_bed"],
	"rock_small": ["props", "rock_small"],
	"rock_large": ["props", "rock_large"],
	"fence_plain": ["props", "fence_plain"],
	"fence_picket": ["props", "fence_picket"],
	"text_sign": ["props", "text_sign"],
	"queue_mister": ["props", "mister"],
	"bench": ["props", "bench"],
	"litter_bin": ["props", "bin"],
	"picnic_table": ["props", "table"],
	"parasol_table": ["props", "table"],
	"drinking_fountain": ["props", "drink_fountain"],
	"lamp": ["props", "lamp"],
	"signpost": ["wall_extras", "signpost"],
	"wall_awning": ["wall_extras", "wall_awning"],
	"poster_fair": ["wall_extras", "poster_fair"],
	"poster_west": ["wall_extras", "poster_west"],
	"poster_pirate": ["wall_extras", "poster_pirate"],
	"poster_space": ["wall_extras", "poster_space"],
	"poster_jungle": ["wall_extras", "poster_jungle"],
	"poster_castle": ["wall_extras", "poster_castle"],
	"poster_spooky": ["wall_extras", "poster_spooky"],
	"poster_candy": ["wall_extras", "poster_candy"],
	"neon_star": ["wall_extras", "neon_star"],
	"neon_arrow": ["wall_extras", "neon_arrow"],
	"neon_heart": ["wall_extras", "neon_heart"],
	"neon_bolt": ["wall_extras", "neon_bolt"],
	"neon_rocket": ["wall_extras", "neon_rocket"],
	"neon_icecream": ["wall_extras", "neon_icecream"],
	"neon_note": ["wall_extras", "neon_note"],
	"rose_bed": ["plants", "rose_bed"],
	"statue_plain": ["props", "statue"],
	"wall_brick": ["props", "wall_brick"],
	"roof_flat": ["props", "roof_flat"],
	"fountain_small": ["props", "fountain"],
	"fountain_large": ["props", "fountain"],
	"fountain_jets": ["props", "jets"],
	"planter": ["props", "planter"],
	"lily_pads": ["props", "lily"],
	"pier_post": ["props", "pier"],
	"queue_screen": ["props", "screen"],
	"launch_pad": ["props", "launch"],
	"fair_booth": ["fair", "fair_booth"],
	"fair_light_arch": ["fair", "fair_light_arch"],
	"fair_organ": ["fair", "fair_organ"],
	"fair_roof_canopy": ["fair", "fair_roof_canopy"],
	"fair_roof_pennant": ["fair", "fair_roof_pennant"],
	"fair_ticket_box": ["fair", "fair_ticket_box"],
	"fair_tree_ball": ["fair", "fair_tree_ball"],
	"fair_tree_cone": ["fair", "fair_tree_cone"],
	"fair_edge_valance": ["fair", "fair_edge_valance"],
	"fair_wall_window": ["fair", "fair_wall_window"],
	"fair_wall_door": ["fair", "fair_wall_door"],
	"fair_wall_canvas": ["fair", "fair_wall_canvas"],
	"fair_wall_plank": ["fair", "fair_wall_plank"],
	"west_barrels": ["west", "west_barrels"],
	"west_cactus": ["west", "west_cactus"],
	"west_dry_pine": ["west", "west_dry_pine"],
	"west_ore_cart": ["west", "west_ore_cart"],
	"west_roof_shingle": ["west", "west_roof_shingle"],
	"west_roof_tin": ["west", "west_roof_tin"],
	"west_store_front": ["west", "west_store_front"],
	"west_edge_false_front": ["west", "west_edge_false_front"],
	"west_wall_window_plank": ["west", "west_wall_window_plank"],
	"west_wall_door": ["west", "west_wall_door"],
	"west_wall_adobe": ["west", "west_wall_adobe"],
	"west_wall_plank": ["west", "west_wall_plank"],
	"west_water_tower": ["west", "west_water_tower"],
	"pirate_anchor": ["pirate", "pirate_anchor"],
	"pirate_cannon": ["pirate", "pirate_cannon"],
	"pirate_chest": ["pirate", "pirate_chest"],
	"pirate_palm": ["pirate", "pirate_palm"],
	"pirate_palm_lean": ["pirate", "pirate_palm_lean"],
	"pirate_roof_sail": ["pirate", "pirate_roof_sail"],
	"pirate_roof_thatch": ["pirate", "pirate_roof_thatch"],
	"pirate_shipwreck": ["pirate", "pirate_shipwreck"],
	"pirate_edge_rail": ["pirate", "pirate_edge_rail"],
	"pirate_wall_window": ["pirate", "pirate_wall_window"],
	"pirate_wall_door": ["pirate", "pirate_wall_door"],
	"pirate_wall_harbor": ["pirate", "pirate_wall_harbor"],
	"pirate_wall_hull": ["pirate", "pirate_wall_hull"],
	"space_beacon": ["space", "space_beacon"],
	"space_crystal_tree": ["space", "space_crystal_tree"],
	"space_dish": ["space", "space_dish"],
	"space_glow_fern": ["space", "space_glow_fern"],
	"space_robot": ["space", "space_robot"],
	"space_rocket": ["space", "space_rocket"],
	"space_roof_dome": ["space", "space_roof_dome"],
	"space_roof_hatch": ["space", "space_roof_hatch"],
	"space_edge_trim": ["space", "space_edge_trim"],
	"space_wall_door": ["space", "space_wall_door"],
	"space_wall_glass": ["space", "space_wall_glass"],
	"space_wall_panel": ["space", "space_wall_panel"],
	"jungle_banyan": ["jungle", "jungle_banyan"],
	"jungle_bridge_post": ["jungle", "jungle_bridge_post"],
	"jungle_fern_palm": ["jungle", "jungle_fern_palm"],
	"jungle_pillar": ["jungle", "jungle_pillar"],
	"jungle_roof_leaf": ["jungle", "jungle_roof_leaf"],
	"jungle_roof_slab": ["jungle", "jungle_roof_slab"],
	"jungle_stone_head": ["jungle", "jungle_stone_head"],
	"jungle_edge_lintel": ["jungle", "jungle_edge_lintel"],
	"jungle_wall_window": ["jungle", "jungle_wall_window"],
	"jungle_wall_door": ["jungle", "jungle_wall_door"],
	"jungle_wall_carved": ["jungle", "jungle_wall_carved"],
	"jungle_wall_vines": ["jungle", "jungle_wall_vines"],
	"jungle_waterfall_rock": ["jungle", "jungle_waterfall_rock"],
	"castle_apple_tree": ["castle", "castle_apple_tree"],
	"castle_banner": ["castle", "castle_banner"],
	"castle_catapult": ["castle", "castle_catapult"],
	"castle_knight": ["castle", "castle_knight"],
	"castle_poplar": ["castle", "castle_poplar"],
	"castle_roof_cone": ["castle", "castle_roof_cone"],
	"castle_roof_tile": ["castle", "castle_roof_tile"],
	"castle_edge_eave": ["castle", "castle_edge_eave"],
	"castle_wall_slit": ["castle", "castle_wall_slit"],
	"castle_wall_gate": ["castle", "castle_wall_gate"],
	"castle_wall_battlement": ["castle", "castle_wall_battlement"],
	"castle_wall_timber": ["castle", "castle_wall_timber"],
	"castle_well": ["castle", "castle_well"],
	"spooky_cauldron": ["spooky", "spooky_cauldron"],
	"spooky_ghost": ["spooky", "spooky_ghost"],
	"spooky_lantern": ["spooky", "spooky_lantern"],
	"spooky_pumpkins": ["spooky", "spooky_pumpkins"],
	"spooky_roof_patched": ["spooky", "spooky_roof_patched"],
	"spooky_roof_slate": ["spooky", "spooky_roof_slate"],
	"spooky_twisted_tree": ["spooky", "spooky_twisted_tree"],
	"spooky_edge_gutter": ["spooky", "spooky_edge_gutter"],
	"spooky_wall_door": ["spooky", "spooky_wall_door"],
	"spooky_wall_brick": ["spooky", "spooky_wall_brick"],
	"spooky_wall_crooked": ["spooky", "spooky_wall_crooked"],
	"spooky_willow": ["spooky", "spooky_willow"],
	"candy_cane_arch": ["candy", "candy_cane_arch"],
	"candy_cupcake_house": ["candy", "candy_cupcake_house"],
	"candy_floss_tree": ["candy", "candy_floss_tree"],
	"candy_gummy_bear": ["candy", "candy_gummy_bear"],
	"candy_lollipop": ["candy", "candy_lollipop"],
	"candy_lollipop_tree": ["candy", "candy_lollipop_tree"],
	"candy_roof_gumdrop": ["candy", "candy_roof_gumdrop"],
	"candy_roof_icing": ["candy", "candy_roof_icing"],
	"candy_edge_icing": ["candy", "candy_edge_icing"],
	"candy_wall_window": ["candy", "candy_wall_window"],
	"candy_wall_door": ["candy", "candy_wall_door"],
	"candy_wall_frosting": ["candy", "candy_wall_frosting"],
	"candy_wall_wafer": ["candy", "candy_wall_wafer"],
	"windmill_farm": ["landmarks", "windmill_farm"],
	"lighthouse": ["landmarks", "lighthouse"],
	"balloon_tethered": ["landmarks", "balloon_tethered"],
	"clock_tower": ["landmarks", "clock_tower"],
	"bridge_ruin": ["landmarks", "bridge_ruin"],
	"canyon_rock_arch": ["landmarks", "canyon_rock_arch"],
	"sea_serpent": ["landmarks", "sea_serpent"],
	"ice_swan": ["landmarks", "ice_swan"],
	"reeds": ["nature", "reeds"],
	"driftwood": ["nature", "driftwood"],
	"rowing_boat": ["nature", "rowing_boat"],
	"hay_cart": ["nature", "hay_cart"],
	"popcorn_cart_prop": ["fun", "popcorn_cart_prop"],
	"balloon_arch": ["fun", "balloon_arch"],
	"bunting_line": ["fun", "bunting_line"],
	"photo_wall": ["fun", "photo_wall"],
	"giant_chair": ["fun", "giant_chair"],
	"hedge_rabbit": ["fun", "hedge_rabbit"],
	"hedge_swan": ["fun", "hedge_swan"],
	"hedge_elephant": ["fun", "hedge_elephant"],
	"fountain_dancing": ["fun", "fountain_dancing"],
	"stage_small": ["fun", "stage_small"],
	"roof_path_shelter": ["fun", "roof_path_shelter"],
	"roof_path_pergola": ["fun", "roof_path_pergola"],
	"roof_path_glass": ["fun", "roof_path_glass"],

}


## Returns null for an id this folder does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not ITEMS.has(model_id):
		return null
	var entry: Array = ITEMS[model_id]
	if entry[0] == "wall_extras":
		return WallExtras.build(model_id, style, params)
	if THEMES.has(entry[0]):
		var themed: GDScript = THEMES[entry[0]]
		var made: ModelResult = themed.call("build", model_id, style, params)
		PAINT.apply(model_id, made)
		return made
	var merged: Dictionary = params.duplicate()
	merged["kind"] = entry[1]
	if model_id == "fountain_large":
		merged["size"] = "2x2"
	if entry[0] == "plants":
		return PLANTS.build(merged, style)
	var prop: ModelResult = PROPS.build(merged, style)
	PAINT.apply(model_id, prop)
	return prop
