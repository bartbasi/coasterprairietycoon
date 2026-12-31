# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name DefLibrary
extends RefCounted
## Every definition by id. src/defs/loaders/ fills it from data/.

var rides: Dictionary[String, RideDef] = {}
var stalls: Dictionary[String, StallDef] = {}
var scenery: Dictionary[String, SceneryDef] = {}
var scenarios: Dictionary[String, ScenarioDef] = {}
## Music tracks for fireworks shows, from data/shows/.
var show_tracks: Dictionary[String, ShowTrackDef] = {}
## Economy constants from data/balance/, by key.
var balance: Dictionary = {}
## Built-in track designs from data/designs/, by id (DESIGN 4.4).
var designs: Dictionary[String, TrackDesign] = {}

## The track designer's field (DESIGN 4.4) has no file in data/scenarios/:
## it is made here, the same every time, and never listed with the parks.
var _designer: ScenarioDef
## The designer's field for longer tracks (designer_for).
const DESIGNER_LARGE: Vector2i = Vector2i(96, 96)
const DESIGNER_LARGEST: Vector2i = Vector2i(128, 128)
const DESIGNER_EDGE: int = 4
var _editor: ScenarioDef


func ride(id: String) -> RideDef:
	return rides.get(id)


func stall(id: String) -> StallDef:
	return stalls.get(id)


func scenery_item(id: String) -> SceneryDef:
	return scenery.get(id)


## A scenario by id. The track designer's field comes from designer().
func scenario(id: String) -> ScenarioDef:
	if id == ScenarioDef.DESIGNER_ID:
		return designer()
	if id == ScenarioDef.EDITOR_ID:
		if _editor == null:
			_editor = ScenarioDef.make_editor()
		return _editor
	return scenarios.get(id)


## The track designer's field: a flat 64 by 64 map, all owned, no money, no
## guests, no gate, every ride and piece available, no goal.
func designer() -> ScenarioDef:
	if _designer == null:
		_designer = ScenarioDef.make_designer()
	return _designer


## The designer's field for a track this many tiles long: the usual one, or a
## copy of it with the first size that leaves DESIGNER_EDGE tiles on every
## side. The largest size is what the map allows; a longer track is refused
## when it is placed.
func designer_for(tiles: int) -> ScenarioDef:
	var field: ScenarioDef = designer()
	var need: int = tiles + 2 * DESIGNER_EDGE
	if need <= field.map_size.x:
		return field
	field = field.copy()
	field.map_size = DESIGNER_LARGE if need <= DESIGNER_LARGE.x else DESIGNER_LARGEST
	return field


## Built-in design ids in sorted order, for lists.
func design_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(designs.keys())
	out.sort()
	return out


func show_track(id: String) -> ShowTrackDef:
	return show_tracks.get(id)


## Show track ids in sorted order, for lists.
func show_track_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(show_tracks.keys())
	out.sort()
	return out


## An economy constant as a whole number, or fallback when it is missing or
## not a whole number from 0 to 1,000,000,000.
func balance_int(key: String, fallback: int) -> int:
	var v: Variant = balance.get(key)
	if v is int or (v is float and is_finite(v) and v == floorf(v)):
		if v >= 0 and v <= 1000000000:
			return int(v)
	return fallback
