# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name PaintPalette
extends RefCounted
## The colors a player may paint a ride, stall, scenery item or coaster with.
## A painted thing keeps four ints, one per slot: an index into COLORS, or
## NONE for the model's own color. What each slot paints comes from the
## definition's "paint_slots" (RideDef, StallDef, SceneryDef). Colors are only
## looks: they never change a number or a random draw in the simulation, but
## they are saved with the park and with track designs.
##
## Pure: no state, no file access.

## Slots on every painted thing, and the value that keeps the model's color.
const SLOTS: int = 4
const NONE: int = -1
## The slot names of every tracked ride whose definition names none.
const TRACK_SLOTS: PackedStringArray = ["Rails", "Spine", "Supports", "Train"]
## Most characters in one slot name.
const SLOT_NAME_MAX: int = 24

## [id, name, hex, brightness] (FEATURES F1). Brightness is a mark from 1
## (darkest) to 5 (lightest), shown with the name so a color never relies on
## its hue alone. The order is the save format: an index never changes
## meaning. Add new colors at the end only.
const COLORS: Array[Array] = [
	["cherry", "Cherry", "#F0353F", 2],
	["coral", "Coral", "#FF6B57", 3],
	["orange", "Orange", "#FF9326", 3],
	["sunshine", "Sunshine", "#FFD02E", 5],
	["gold", "Gold", "#F2B134", 4],
	["lime", "Lime", "#A8E03C", 5],
	["mint", "Mint", "#4EDBA6", 4],
	["forest", "Forest", "#2E8B57", 2],
	["teal", "Teal", "#12B5B0", 3],
	["sky", "Sky", "#38B6FF", 3],
	["royal", "Royal", "#2B5BE3", 1],
	["navy", "Navy", "#22305C", 1],
	["violet", "Violet", "#8450E6", 1],
	["lavender", "Lavender", "#C3A6F2", 4],
	["magenta", "Magenta", "#E83E9C", 2],
	["pink", "Pink", "#FF8FC4", 4],
	["white", "White", "#FFFFFF", 5],
	["cream", "Cream", "#FFF6E5", 5],
	["silver", "Silver", "#B8C0CC", 4],
	["slate", "Slate", "#5A6894", 1],
	["charcoal", "Charcoal", "#2B2B33", 1],
	["timber", "Timber", "#A0613B", 1],
	["tan", "Tan", "#D9A066", 3],
	["stone", "Stone", "#E9DCCB", 5],
]


static func count() -> int:
	return COLORS.size()


## True for a color index or NONE.
static func valid(i: int) -> bool:
	return i == NONE or (i >= 0 and i < COLORS.size())


## The color's display name, "" for NONE or a bad index.
static func name_of(i: int) -> String:
	if i < 0 or i >= COLORS.size():
		return ""
	return str(COLORS[i][1])


## The color's stable id, "" for NONE or a bad index.
static func id_of(i: int) -> String:
	if i < 0 or i >= COLORS.size():
		return ""
	return str(COLORS[i][0])


## The brightness mark, 1 (darkest) to 5 (lightest), 0 for NONE or a bad
## index.
static func brightness_of(i: int) -> int:
	if i < 0 or i >= COLORS.size():
		return 0
	return int(COLORS[i][3])


## The color, or transparent black for NONE or a bad index (the caller then
## keeps the model's own color).
static func color_of(i: int) -> Color:
	if i < 0 or i >= COLORS.size():
		return Color(0, 0, 0, 0)
	return Color.html(str(COLORS[i][2]))


## Four NONE values: the model's own colors.
static func default_paint() -> PackedInt32Array:
	return PackedInt32Array([NONE, NONE, NONE, NONE])


static func is_default(paint: PackedInt32Array) -> bool:
	for v: int in paint:
		if v != NONE:
			return false
	return true


## Why a command's paint value is refused, or "". It must be a list of
## exactly SLOTS whole numbers, each a color index or NONE, and slots past
## slot_count must be NONE. Pure.
static func problem(value: Variant, slot_count: int) -> String:
	if not (value is Array) or (value as Array).size() != SLOTS:
		return "bad_value"
	var list: Array = value
	for i: int in SLOTS:
		if not CommandInput.is_int(list[i], NONE, COLORS.size() - 1):
			return "bad_value"
		if int(list[i]) != NONE and i >= slot_count:
			return "not_paintable"
	return ""


## A paint value from a command that passed problem(), as ints.
static func from_command(value: Variant) -> PackedInt32Array:
	var out: PackedInt32Array = default_paint()
	if value is Array and (value as Array).size() == SLOTS:
		for i: int in SLOTS:
			if CommandInput.is_int(value[i], NONE, COLORS.size() - 1):
				out[i] = int(value[i])
	return out


## A paint value from a save or a design file: never refused. A missing or
## damaged list gives the default, and any slot that is not a color index,
## or lies past slot_count, falls back to NONE. Pure.
static func from_save(value: Variant, slot_count: int) -> PackedInt32Array:
	var out: PackedInt32Array = default_paint()
	if not (value is Array) or (value as Array).size() > 64:
		return out
	var list: Array = value
	for i: int in mini(SLOTS, list.size()):
		if i < slot_count and CommandInput.is_int(list[i], 0, COLORS.size() - 1):
			out[i] = int(list[i])
	return out


## The save form: a plain list of four ints.
static func to_save(paint: PackedInt32Array) -> Array:
	var out: Array = []
	for i: int in SLOTS:
		out.append(paint[i] if i < paint.size() else NONE)
	return out
