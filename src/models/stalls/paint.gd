# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Paint slots for the stalls, shops and facilities (docs/design/FEATURES.md,
## F1). Slot 0 is the wall color, slot 1 the awning, and a roof slot only where
## the roof has a color of its own. The names are in each stall's "paint_slots"
## in data/stalls, in the same order. A slot marks the vertices of its own color
## in both the gloss and the matte finish, so the sign pictures keep theirs.

const PaintRides: GDScript = preload("res://src/models/rides/paint.gd")

## stall id -> own colors as sRGB hex, in slot order.
const TABLE: Dictionary = {
	"balloon_shop": ["12b5b0", "ff6b57"],
	"burger_stall": ["f0353f", "ffd02e", "ff9326"],
	"candy_apple_stall": ["b02a52", "ff8fc4"],
	"cash_machine": ["2a5ae3", "ffd02a"],
	"chicken_stall": ["22305c", "ff9326"],
	"coffee_stall": ["6b3a22", "e9a950"],
	"cotton_candy_stall": ["38b6ff", "ff8fc4"],
	"donut_stall": ["e9a950", "e83e9c"],
	"first_aid": ["ffffff", "e84249"],
	"fries_stall": ["ff9326", "f0353f"],
	"hat_shop": ["1f8a70", "ffd02e"],
	"hot_chocolate_stall": ["c0432e", "fff6e5", "5a2e1b"],
	"hotdog_stall": ["ffd02e", "f0353f"],
	"ice_cream_stall": ["ff8fc4", "4edba6"],
	"info_kiosk": ["ffd02a", "0db4af"],
	"lemonade_stall": ["ffd02e", "3fa34d"],
	"noodle_stall": ["8450e6", "ff9326"],
	"photo_booth": ["ff9322", "222e5c"],
	"pizza_stall": ["3fa34d", "f0353f"],
	"plush_shop": ["b58cff", "4edba6"],
	"popcorn_stall": ["f0353f", "ffffff"],
	"pretzel_stall": ["2b5be3", "ffd02e"],
	"restroom": ["ffd02a", "2a5ae3"],
	"soft_drink_stall": ["4edba6", "f0353f"],
	"sunglasses_shop": ["e83e9c", "ff9326"],
	"taco_stall": ["ff6b57", "3fa34d"],
	"tshirt_shop": ["f4f4f4", "2b5be3"],
}


## Marks the slots of the model in place. Safe to call on any model.
static func apply(model_id: String, res: ModelResult) -> void:
	if res == null or not TABLE.has(model_id):
		return
	var rows: Array = []
	var colors: Array = TABLE[model_id]
	for slot: int in colors.size():
		for finish: float in [0.8, 1.0]:
			rows.append([slot, colors[slot], finish])
	PaintRides.apply_rows(res, rows)
