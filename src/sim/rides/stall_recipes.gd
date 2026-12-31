# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name StallRecipes
extends RefCounted
## Recipes of food and drink stalls (FEATURES F9). Each recipe changes the
## item's numbers of ROSTER 7. All pure. "" counts as the house recipe, so a
## guest who bought nothing special carries no text.

const STANDARD: String = "standard"
const IDS: PackedStringArray = ["standard", "salty", "big", "iced", "sweet"]

## Percent of the item's number, per recipe, in the order of IDS.
const HUNGER_PCT: PackedInt32Array = [100, 100, 140, 100, 80]
const THIRST_PCT: PackedInt32Array = [100, 150, 100, 125, 100]
const STOCK_PCT: PackedInt32Array = [100, 100, 135, 110, 100]
const PRICE_PCT: PackedInt32Array = [100, 100, 125, 100, 100]
## Happiness on finishing, whole points (the +15 of DESIGN 7.6 for the house).
const FINISH_JOY: PackedInt32Array = [15, 10, 15, 15, 25]
## Nausea on finishing, whole points.
const FINISH_NAUSEA: PackedInt32Array = [0, 0, 0, 0, 20]
## Litter pieces a dropped container makes.
const LITTER: PackedInt32Array = [1, 1, 2, 1, 1]


## Index into IDS, 0 for "" or an unknown id. Pure.
static func index_of(recipe: String) -> int:
	var i: int = IDS.find(recipe)
	return i if i >= 0 else 0


## True when this stall definition offers the recipe. The house recipe is
## always offered. Pure.
static func offers(def: StallDef, recipe: String) -> bool:
	if recipe == STANDARD:
		return true
	return def != null and IDS.has(recipe) and def.recipes.has(recipe)


## value × percent / 100, rounded half away from zero. Pure.
static func scaled(value: int, percent: int) -> int:
	if percent == 100:
		return value
	var a: int = absi(value) * percent
	var r: int = (a + 50) / 100
	return r if value >= 0 else -r


static func hunger(def: StallDef, recipe: String) -> int:
	return scaled(def.hunger, HUNGER_PCT[index_of(recipe)])


static func thirst(def: StallDef, recipe: String) -> int:
	return scaled(def.thirst, THIRST_PCT[index_of(recipe)])


static func stock_cost(def: StallDef, recipe: String) -> int:
	return scaled(def.stock_cost, STOCK_PCT[index_of(recipe)])


## The base price the fair price model starts from (ECONOMY 4.4).
static func base_price(def: StallDef, recipe: String) -> int:
	return scaled(def.base_price, PRICE_PCT[index_of(recipe)])


static func finish_joy(recipe: String) -> int:
	return FINISH_JOY[index_of(recipe)]


static func finish_nausea(recipe: String) -> int:
	return FINISH_NAUSEA[index_of(recipe)]


static func litter(recipe: String) -> int:
	return LITTER[index_of(recipe)]


## The weather weight (DESIGN 16.5, in thousandths) changed by the recipe:
## Over ice adds 0.3 at 24 °C or more and takes it times 0.7 at 12 °C or less.
static func weather_weight(weight: int, recipe: String, temperature: int) -> int:
	if recipe != "iced":
		return weight
	if temperature >= 24:
		return weight + 300
	if temperature <= 12:
		return weight * 700 / 1000
	return weight
