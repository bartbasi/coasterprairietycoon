# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSandboxWords
extends RefCounted
## The words and the steps of the sandbox setup page (UX 10.2a, DESIGN 4.2).
## Every list follows the choices ScenarioDef checks (SANDBOX_*), so a choice the
## page offers is always one the simulation accepts. Pure: no nodes.

## Size choices: the number is the side in tiles. One tile is 4 m.
const SIZE_WORDS: Dictionary[int, String] = {
	32: "Tiny", 48: "Small", 64: "Medium", 80: "Large", 96: "Big", 128: "Huge",
}
## Land, by the preset name ScenarioDef uses: [chip word, one line].
const LAND_WORDS: Dictionary[String, Array] = {
	"flat": ["Flat", "Level ground. Easy to build on."],
	"hills": ["Hills", "Gentle rises and dips."],
	"lake": ["Lake", "A lake with a few hills round it."],
	"valley": ["River valley", "A river runs across the map."],
	"island": ["Island", "Land in the middle, water round the edges."],
	"mountain": ["Mountain", "One big mountain. Steep to build on."],
}
## Weather: [chip word, one line]. The numbers are the monthly mean (DESIGN 16.1).
const CLIMATE_WORDS: Dictionary[String, Array] = {
	"temperate": ["Mild", "2 to 23 degrees over the year. Quiet in winter."],
	"warm_coast": ["Warm coast", "12 to 27 degrees. Busy nearly all year."],
	"highland": ["Highland", "Minus 4 to 17 degrees. Short summers."],
	"dry_heat": ["Dry heat", "14 to 38 degrees. Hot summers."],
}
const ADMISSION_WORDS: Dictionary[String, Array] = {
	"rides": ["Ride prices", "The gate is free. Guests pay for each ride."],
	"entrance": ["Entrance fee", "Guests pay once at the gate. Rides are free."],
	"both": ["Both", "Guests pay at the gate and for each ride."],
}
const RESEARCH_WORDS: Dictionary[String, Array] = {
	"open": ["Everything open", "Every ride, stall and scenery item is ready to build."],
	"scratch": ["Research", "Start with a few things. Research the rest."],
}
## Starting cash and the most the bank lends, in cents. The defaults of
## ScenarioDef.SANDBOX_DEFAULTS are on both lists.
const CASH_STEPS: PackedInt32Array = [2000000, 5000000, 10000000, 20000000, 50000000, 100000000, 500000000, 1000000000]
const LOAN_STEPS: PackedInt32Array = [0, 1000000, 2500000, 5000000, 10000000, 25000000, 50000000, 100000000]


## The size chips, in order: {"id": 64, "name": "Medium 64"}.
static func size_options() -> Array:
	var out: Array = []
	for n: int in ScenarioDef.SANDBOX_SIZES:
		out.append({"id": n, "name": "%s %d" % [SIZE_WORDS.get(n, ""), n]})
	return out


static func size_line(n: int) -> String:
	var metres: int = n * 4
	return "%d by %d tiles, about %d m across." % [n, n, metres]


## The chips of one word table, in the order ScenarioDef lists the ids.
static func options_of(ids: PackedStringArray, words: Dictionary) -> Array:
	var out: Array = []
	for id: String in ids:
		var pair: Array = words.get(id, [id.capitalize(), ""])
		out.append({"id": id, "name": str(pair[0])})
	return out


## The one line under the chips for the chosen id.
static func line_of(words: Dictionary, id: String) -> String:
	var pair: Array = words.get(id, [])
	return str(pair[1]) if pair.size() > 1 else ""


## The word of a choice, for a caption.
static func word_of(words: Dictionary, id: String) -> String:
	var pair: Array = words.get(id, [])
	return str(pair[0]) if not pair.is_empty() else id


static func money_line(on: bool) -> String:
	if on:
		return "Cash is spent on building and running the park."
	return "Building and running cost nothing, and guests pay nothing. There is no finance screen."


static func loan_words(cents: int) -> String:
	return "No loans" if cents <= 0 else UiKit.money_whole(cents)


## What the picture says under itself: the land, the size and the seed.
static func caption(choices: Dictionary) -> String:
	return "%s, %d by %d. Map number %d." % [
		word_of(LAND_WORDS, str(choices.get("terrain", "hills"))), int(choices.get("size", 64)), int(choices.get("size", 64)), int(choices.get("seed", 1))]


## The name a new sandbox park gets, so two of them differ in the lists.
static func park_name(choices: Dictionary) -> String:
	return "%s sandbox %d" % [word_of(LAND_WORDS, str(choices.get("terrain", "hills"))), int(choices.get("size", 64))]
