# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The three art directions for the pitch: palettes in sRGB hex, shape knobs
## and lighting. Colors are turned linear where the meshes are built.


static func get_style(id: String) -> Dictionary:
	match id:
		"a":
			return _toybox()
		"b":
			return _inked()
		_:
			return _miniature()


static func _toybox() -> Dictionary:
	return {
		"id": "a", "name": "Toybox", "file": "a_toybox",
		# Shape knobs.
		"round": 1.0, "tube_sides": 10, "post": 1.6, "guest_scale": 1.18, "outline": false,
		"terrain_flat": false, "detail": 0, "path_top": 0.16, "sphere_sides": 12,
		# Ground.
		"grass": "#AAD480", "grass2": "#A0CC78", "grass_hi": "#C4E09A", "slope": "#98C472",
		"sand": "#E9C08A", "soil": "#E3A273", "soil2": "#D48E5F", "base": "#C98B5E",
		"path": "#F6DFB0", "path_edge": "#EBC88E",
		"water_deep": "#5DB4E0", "water_shallow": "#9BDCF2", "water_foam": "#F4FBFF",
		# Coaster.
		"rail": "#E5484D", "spine": "#E5484D", "tie": "#FFF3DF", "support": "#3D7DD8",
		"support_foot": "#2F64B3", "chain": "#4A4560", "brake": "#F7C548",
		"train_body": "#F7C548", "train_trim": "#E5484D", "train_seat": "#3D7DD8", "train_dark": "#4A4560",
		"bulb": "#FFF1C2", "ride_bulb": "#FFE7A3",
		# Station and queue.
		"deck": "#F4E2C4", "deck_side": "#EDBE86", "roof": "#F7C548", "roof2": "#FFFFFF",
		"post_col": "#3D7DD8", "fence": "#E5484D", "queue_post": "#E5484D", "queue_rail": "#FFF3DF",
		# Carousel.
		"canopy1": "#F27BA6", "canopy2": "#FFF3DF", "car_base": "#7A6CE0", "car_floor": "#FFF3DF",
		"car_pole": "#F7C548", "car_center": "#F27BA6", "car_trim": "#F7C548",
		"horses": ["#FFFFFF", "#F7C548", "#7FC8F8", "#F28A3B"], "saddle": "#E5484D",
		# Stall.
		"stall_body": "#4DB36B", "stall_trim": "#FFF3DF", "awning1": "#E5484D", "awning2": "#FFF3DF",
		"stall_roof": "#E5484D", "sign": "#FFF3DF", "icon1": "#F2C27F", "icon2": "#F27BA6",
		# Furniture.
		"bench_wood": "#F28A3B", "bench_metal": "#3D7DD8", "bin": "#4DB36B", "bin_lid": "#2E8A4E",
		"lamp_post": "#3D7DD8", "lamp_head": "#FFF1C2",
		# Plants.
		"trunk": "#B07A4F", "tree_a": "#6CC07A", "tree_b": "#4FA86A", "tree_c": "#F6A6C1",
		"bush": "#7FCB76", "bush2": "#5FB56C", "flower": ["#F27BA6", "#F7C548", "#FFFFFF"],
		# Guests.
		"shirts": ["#E5484D", "#3D7DD8", "#F7C548", "#4DB36B", "#F28A3B", "#F27BA6", "#7A6CE0", "#FFFFFF", "#35C2C1", "#C93C8B"],
		"pants": ["#3B4A6B", "#5B4A8B", "#6B4F3A", "#2F2F3A", "#4E7FB8", "#E9DCC4"],
		"skins": ["#F4CFA8", "#E0AC84", "#B97E58", "#7A4E33"],
		"hair": ["#3A2A20", "#6B4A2E", "#D9B45F", "#1E1A1A", "#A0522D"],
		# Light and sky.
		"bg_top": "#F9EBD7", "bg_bottom": "#F2D2C2", "night_top": "#2C2752", "night_bottom": "#6A4F86",
		"sun": "#FFF0D6", "sun_energy": 1.4, "sun_elev": 50.0, "sun_az": 120.0,
		"ambient": "#D2BFE6", "ambient_energy": 0.58, "fill": "#B9D2FF", "fill_energy": 0.32,
		"night_sun": "#8C9CFF", "night_sun_energy": 0.45, "night_ambient": "#6A5CA8", "night_ambient_energy": 0.5,
		"lamp_light": "#FFC977", "pool": "#FFB85C",
		"shadow_blur": 2.2, "shadow_soft": 0.0, "shadow_floor": 0.3,
	}


static func _inked() -> Dictionary:
	return {
		"id": "b", "name": "Inked poster", "file": "b_inked",
		"round": 0.0, "tube_sides": 6, "post": 1.0, "guest_scale": 1.1, "outline": true,
		"terrain_flat": true, "detail": 1, "path_top": 0.1, "sphere_sides": 7,
		# A fixed poster palette. Every surface uses one of these.
		"ink": "#2B2233",
		"grass": "#A9B86A", "grass2": "#A9B86A", "grass_hi": "#B9C47A", "slope": "#93A85E",
		"sand": "#E2C48E", "soil": "#B5683F", "soil2": "#8F4E33", "base": "#2B2233",
		"path": "#EBDDBE", "path_edge": "#2B2233",
		"water_deep": "#2F7F7A", "water_shallow": "#4E9E92", "water_foam": "#F1E4C8",
		"rail": "#C8452F", "spine": "#C8452F", "tie": "#2B2233", "support": "#F1E4C8",
		"support_foot": "#2B2233", "chain": "#2B2233", "brake": "#E3A833",
		"train_body": "#2D4B73", "train_trim": "#E3A833", "train_seat": "#C8452F", "train_dark": "#2B2233",
		"bulb": "#F6E7B0", "ride_bulb": "#F6D46B",
		"deck": "#F1E4C8", "deck_side": "#B5683F", "roof": "#C8452F", "roof2": "#F1E4C8",
		"post_col": "#2D4B73", "fence": "#2D4B73", "queue_post": "#2D4B73", "queue_rail": "#C8452F",
		"canopy1": "#C8452F", "canopy2": "#F1E4C8", "car_base": "#2D4B73", "car_floor": "#E3A833",
		"car_pole": "#E3A833", "car_center": "#2F7F7A", "car_trim": "#E3A833",
		"horses": ["#F1E4C8", "#E3A833", "#2F7F7A", "#F1E4C8"], "saddle": "#C8452F",
		"stall_body": "#2F7F7A", "stall_trim": "#F1E4C8", "awning1": "#E3A833", "awning2": "#F1E4C8",
		"stall_roof": "#C8452F", "sign": "#F1E4C8", "icon1": "#E3A833", "icon2": "#C8452F",
		"bench_wood": "#C8452F", "bench_metal": "#2B2233", "bin": "#2D4B73", "bin_lid": "#2B2233",
		"lamp_post": "#2B2233", "lamp_head": "#F6E7B0",
		"trunk": "#6B3F2A", "tree_a": "#5E7744", "tree_b": "#7E9450", "tree_c": "#3F5E3E",
		"bush": "#7E9450", "bush2": "#5E7744", "flower": ["#C8452F", "#E3A833", "#F1E4C8"],
		"shirts": ["#C8452F", "#2D4B73", "#E3A833", "#2F7F7A", "#F1E4C8", "#8E3B5E", "#D9783A"],
		"pants": ["#2B2233", "#2D4B73", "#6B3F2A", "#4B4A5E"],
		"skins": ["#F0C9A0", "#D69C72", "#A8693F", "#6E432B"],
		"hair": ["#2B2233", "#6B3F2A", "#E3A833", "#8F4E33"],
		"bg_top": "#EFE2C4", "bg_bottom": "#E6D3AC", "night_top": "#1A1E36", "night_bottom": "#3A3358",
		"sun": "#FFF3DE", "sun_energy": 1.0, "sun_elev": 42.0, "sun_az": 128.0,
		"ambient": "#8E7FAF", "ambient_energy": 0.62, "fill": "#000000", "fill_energy": 0.0,
		"night_sun": "#8FA3E0", "night_sun_energy": 0.6, "night_ambient": "#40478A", "night_ambient_energy": 0.55,
		"lamp_light": "#F6D46B", "pool": "#E3A833",
		"shadow_blur": 0.6, "shadow_soft": 0.0, "shadow_floor": 0.0,
	}


static func _miniature() -> Dictionary:
	return {
		"id": "c", "name": "Crisp miniature", "file": "c_miniature",
		"round": 0.12, "tube_sides": 7, "post": 0.65, "guest_scale": 1.08, "outline": false,
		"terrain_flat": false, "detail": 2, "path_top": 0.1, "sphere_sides": 9,
		"grass": "#5C8743", "grass2": "#6A934C", "grass_hi": "#7C9E57", "slope": "#7A7350",
		"sand": "#B9A47E", "soil": "#7A5B40", "soil2": "#5E4532", "base": "#3E3A36",
		"path": "#D3CBBB", "path_edge": "#A59D8F",
		"water_deep": "#427A8A", "water_shallow": "#62A0A6", "water_foam": "#C9D9D3",
		"rail": "#2E7FA0", "spine": "#2E7FA0", "tie": "#2E7FA0", "support": "#ECEAE3",
		"support_foot": "#A9A49A", "chain": "#3A3A3A", "brake": "#B8B8B0",
		"train_body": "#D9412F", "train_trim": "#F2F0EA", "train_seat": "#2D3138", "train_dark": "#3A3D42",
		"bulb": "#FFF3D6", "ride_bulb": "#FFE2A8",
		"deck": "#CFC9BD", "deck_side": "#9C9488", "roof": "#7E8B94", "roof2": "#B5483A",
		"post_col": "#E6E3DC", "fence": "#4A5560", "queue_post": "#4A5560", "queue_rail": "#C9CDD0",
		"canopy1": "#B83A3A", "canopy2": "#F1ECE2", "car_base": "#6E4E3A", "car_floor": "#A9835F",
		"car_pole": "#C9A24A", "car_center": "#F1ECE2", "car_trim": "#C9A24A",
		"horses": ["#F1ECE2", "#8B5A3C", "#D8C9A8", "#3B3B3B"], "saddle": "#B83A3A",
		"stall_body": "#E8E1D2", "stall_trim": "#2F5E73", "awning1": "#2F5E73", "awning2": "#F1ECE2",
		"stall_roof": "#4A5560", "sign": "#F1ECE2", "icon1": "#D8A85E", "icon2": "#C25B7A",
		"bench_wood": "#9A6B45", "bench_metal": "#3A3D42", "bin": "#3E5A48", "bin_lid": "#2E3B33",
		"lamp_post": "#2F3438", "lamp_head": "#FFF3D6",
		"trunk": "#6B5443", "tree_a": "#3F6B3A", "tree_b": "#5D8C3E", "tree_c": "#86A64C",
		"bush": "#557F3B", "bush2": "#6A9147", "flower": ["#C9475A", "#E8C547", "#F3F0E8"],
		"shirts": ["#C9473A", "#2F5E8C", "#E3B53E", "#4E8A5A", "#F2F0EA", "#7A4E8C", "#E07B39", "#3AA0A8", "#D96C8E"],
		"pants": ["#2E3646", "#4A4F5A", "#6B5B4A", "#3D5A80", "#C9BFA8"],
		"skins": ["#F1CBA8", "#D8A57E", "#AE7650", "#704630"],
		"hair": ["#2A211C", "#5A3E2B", "#C9A35E", "#8A8A8A", "#9A4E2A"],
		"bg_top": "#E3E9EC", "bg_bottom": "#C3CED3", "night_top": "#151C28", "night_bottom": "#2E3A4D",
		"sun": "#FFF2E0", "sun_energy": 1.65, "sun_elev": 46.0, "sun_az": 112.0,
		"ambient": "#B7CBE0", "ambient_energy": 0.48, "fill": "#C8DAF0", "fill_energy": 0.25,
		"night_sun": "#7C93CC", "night_sun_energy": 0.5, "night_ambient": "#3A4C70", "night_ambient_energy": 0.6,
		"lamp_light": "#FFD08A", "pool": "#FFC070",
		"shadow_blur": 1.0, "shadow_soft": 1.2, "shadow_floor": 0.0,
	}


## A palette entry as a linear color.
static func lin(style: Dictionary, key: String) -> Color:
	return Color.html(str(style[key])).srgb_to_linear()


## A palette list as linear colors.
static func lin_list(style: Dictionary, key: String) -> PackedColorArray:
	var out: PackedColorArray = PackedColorArray()
	var list: Array = style[key]
	for v: Variant in list:
		out.append(Color.html(str(v)).srgb_to_linear())
	return out
