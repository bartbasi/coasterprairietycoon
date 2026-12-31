# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StallModels
extends RefCounted
## Model builders for stalls, shops and facilities, by model id. Every id uses
## the one stall builder with its own sign pictogram. Restrooms and the first
## aid room use the small building shape.

const STALL: GDScript = preload("res://src/models/stalls/stall.gd")
const SPECIAL: GDScript = preload("res://src/models/stalls/special_board.gd")
const PAINT: GDScript = preload("res://src/models/stalls/paint.gd")
const EXTRAS: GDScript = preload("res://src/models/stalls/extras.gd")

## id -> params for the builder. "sign" names the pictogram.
const SIGNS: Dictionary = {
	"burger_stall": {"sign": "burger"},
	"pizza_stall": {"sign": "pizza"},
	"hotdog_stall": {"sign": "hotdog"},
	"fries_stall": {"sign": "fries"},
	"chicken_stall": {"sign": "chicken"},
	"noodle_stall": {"sign": "noodle"},
	"taco_stall": {"sign": "taco"},
	"popcorn_stall": {"sign": "popcorn"},
	"cotton_candy_stall": {"sign": "cotton"},
	"ice_cream_stall": {"sign": "icecream"},
	"donut_stall": {"sign": "donut"},
	"pretzel_stall": {"sign": "pretzel"},
	"candy_apple_stall": {"sign": "apple"},
	"soft_drink_stall": {"sign": "drink"},
	"lemonade_stall": {"sign": "lemon"},
	"coffee_stall": {"sign": "coffee"},
	"hot_chocolate_stall": {"sign": "cocoa"},
	"balloon_shop": {"sign": "balloon"},
	"hat_shop": {"sign": "hat"},
	"tshirt_shop": {"sign": "tshirt"},
	"plush_shop": {"sign": "plush"},
	"sunglasses_shop": {"sign": "sunglasses"},
	"info_kiosk": {"sign": "info"},
	"photo_booth": {"sign": "camera"},
	"cash_machine": {"sign": "cash"},
	"restroom": {"sign": "restroom", "shape": "building"},
	"first_aid": {"sign": "aid", "shape": "building"},
}


## Returns null for an id this folder does not know.
static func build(model_id: String, params: Dictionary, style: ModelStyle) -> ModelResult:
	if not SIGNS.has(model_id):
		return null
	var merged: Dictionary = (SIGNS[model_id] as Dictionary).duplicate()
	merged["id"] = model_id
	merged.merge(params, true)
	var res: ModelResult = STALL.build(merged, style)
	PAINT.apply(model_id, res)
	EXTRAS.apply(model_id, res)
	if res != null and res.has_meta("special_hero"):
		SPECIAL.apply(model_id, res, res.get_meta("special_hero") as MeshKit, str(params["special_board"]))
		res.remove_meta("special_hero")
	return res
