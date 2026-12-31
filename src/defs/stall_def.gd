# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StallDef
extends RefCounted
## A stall, shop or facility (ROSTER 7 to 9). JSON in data/stalls/.

var id: String = ""
var name: String = ""
var blurb: String = ""
## "food", "drink", "shop" or "restroom".
var kind: String = "food"
var phase: int = 2
var build_cost: int = 0
var run_cost: int = 0
## What it sells. Effects in whole need points, signed.
var item_name: String = ""
var stock_cost: int = 0
var base_price: int = 0
var hunger: int = 0
var thirst: int = 0
var restroom: int = 0
var energy: int = 0
var happiness: int = 0
var salty: bool = false
## Litter it leaves: "wrapper", "box", "cup" or "".
var container: String = ""
var serve_s: int = 4
var places: int = 1
var clearance: int = 4
var model: String = ""
var model_params: Dictionary = {}
## Weather group of the item: "cold", "hot" or "neutral" (DESIGN 16.5).
var weather: String = "neutral"
## Umbrellas, sold beside the main item while it rains (ROSTER 8, the
## information kiosk). Price in cents; 0 means this stall sells none.
var umbrella_price: int = 0
var umbrella_stock_cost: int = 0
## Research tier 1 to 4 when a scenario lists this stall as research.
var research_tier: int = 1
## What a facility does beyond selling (DESIGN 11.5, 11.6): "first_aid",
## "cash" (a cash machine) or "photo" (an on-ride photo booth). "" for a plain
## stall or shop. Read it through service_kind().
var service: String = ""
## What each paint slot colors, 1 to 4 short words. Empty: it cannot be
## painted (PaintPalette).
var paint_slots: PackedStringArray = PackedStringArray()
## Recipes it offers (FEATURES F9): "standard", "salty", "big", "iced",
## "sweet". Empty: the house recipe only.
var recipes: PackedStringArray = PackedStringArray()

## The facility files written before the "service" key, known by their ids.
const KNOWN_SERVICES: Dictionary = {"first_aid": "first_aid", "cash_machine": "cash", "photo_booth": "photo"}


## The service this stall gives, "" for none. Pure.
func service_kind() -> String:
	if service != "":
		return service
	return str(KNOWN_SERVICES.get(id, ""))
