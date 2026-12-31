# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StallLooks
extends RefCounted
## The body shape and the colors of every food stall and shop. The hero on the
## roof comes from the stall_*.gd builders. Walls and awnings differ between
## stalls that sit next to each other in the build menu (alphabetical), and
## the six body shapes are spread by kind: house, kiosk (round), cart,
## tower (tall and narrow), open (counter under a canopy) and box.
## "spin" turns the hero slowly, "steam" adds rising puffs.

## id -> [body, wall, awn_a, awn_b, roof, spin, steam]
const TABLE: Dictionary = {
	"balloon_shop": ["cart", "#12B5B0", "#FF6B57", "#FFFFFF", "#FF6B57", false, false],
	"burger_stall": ["house", "#F0353F", "#FFD02E", "#FFFFFF", "#FF9326", true, false],
	"candy_apple_stall": ["cart", "#B02A52", "#FF8FC4", "#FFFFFF", "#FF8FC4", true, false],
	"chicken_stall": ["house", "#22305C", "#FF9326", "#FFF6E5", "#FF9326", false, true],
	"coffee_stall": ["cup", "#6B3A22", "#E9A950", "#FFF6E5", "#E9A950", false, true],
	"cotton_candy_stall": ["kiosk", "#38B6FF", "#FF8FC4", "#FFFFFF", "#FF8FC4", false, false],
	"donut_stall": ["kiosk", "#E9A950", "#E83E9C", "#FFFFFF", "#E83E9C", false, false],
	"fries_stall": ["tower", "#FF9326", "#F0353F", "#FFFFFF", "#F0353F", false, true],
	"hat_shop": ["open", "#1F8A70", "#FFD02E", "#FFFFFF", "#FFD02E", false, false],
	"hot_chocolate_stall": ["house", "#C0432E", "#FFF6E5", "#8A4B2A", "#5A2E1B", false, false],
	"hotdog_stall": ["cart", "#FFD02E", "#F0353F", "#FFFFFF", "#F0353F", false, true],
	"ice_cream_stall": ["kiosk", "#FF8FC4", "#4EDBA6", "#FFFFFF", "#4EDBA6", true, false],
	"lemonade_stall": ["lemon", "#FFD02E", "#3FA34D", "#FFFFFF", "#3FA34D", false, false],
	"noodle_stall": ["house", "#8450E6", "#FF9326", "#FFF6E5", "#FF9326", false, false],
	"pizza_stall": ["house", "#3FA34D", "#F0353F", "#FFFFFF", "#F0353F", true, true],
	"plush_shop": ["open", "#B58CFF", "#4EDBA6", "#FFFFFF", "#4EDBA6", false, false],
	"popcorn_stall": ["box", "#F0353F", "#F0353F", "#FFFFFF", "#FFFFFF", false, false],
	"pretzel_stall": ["cart", "#2B5BE3", "#FFD02E", "#FFFFFF", "#FFD02E", false, false],
	"soft_drink_stall": ["tower", "#4EDBA6", "#F0353F", "#FFFFFF", "#F0353F", false, false],
	"sunglasses_shop": ["tower", "#E83E9C", "#FF9326", "#FFFFFF", "#FF9326", false, false],
	"taco_stall": ["open", "#FF6B57", "#3FA34D", "#FFF6E5", "#3FA34D", false, false],
	"tshirt_shop": ["open", "#F4F4F4", "#2B5BE3", "#FFFFFF", "#2B5BE3", false, false],
}


## The look of a stall id as options for StallBooth.build, or an empty
## dictionary for an id that keeps its own colors and body.
static func look(id: String) -> Dictionary:
	if not TABLE.has(id):
		return {}
	var row: Array = TABLE[id]
	return {
		"body_kind": str(row[0]),
		"body": StallKit.g(str(row[1])),
		"awn_a": StallKit.c(str(row[2])),
		"awn_b": StallKit.c(str(row[3])),
		"roof": StallKit.c(str(row[4])),
		"no_hero": ["lemon", "cup"].has(str(row[0])),
		"spin": bool(row[5]),
		"steam": bool(row[6]),
	}
