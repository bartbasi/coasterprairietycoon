# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Stall
extends RefCounted
## A food or drink stall, shop or facility on one tile (DESIGN 11).

var id: int = 0
var def: StallDef
var name: String = ""
var tile: Vector2i = Vector2i.ZERO
var base_z: int = 0
## The side the counter faces.
var rot: int = 0
var open: bool = true
var price: int = 0
## The path node in front of the counter, 0 while not connected.
var node: int = 0
## Guests being served (restroom: inside), and those waiting, front first.
var serving: PackedInt32Array = PackedInt32Array()
var queue: PackedInt32Array = PackedInt32Array()
var sold_total: int = 0
var sold_this_month: int = 0
var sold_last_month: int = 0

## Added by the stall store.
## The tick each guest in serving is done, same order as serving.
var serve_end: PackedInt32Array = PackedInt32Array()
## Cents paid to build it. Refunds read this.
var paid: int = 0
## Placed by the scenario: refunds 25% of list cost (ECONOMY 2.6).
var scenario_placed: bool = false
var price_set_by_player: bool = false
## The tick it was built, for its age in park value (DESIGN 13.7). Saves
## older than format 4 load with 0, the start of the park.
var built_tick: int = 0
## The player's colors, one PaintPalette index per slot, NONE (-1) for the
## model's own color. Only looks. Saved only when not all NONE.
var paint: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## Goes up by one each time paint changes, for the view. Not saved.
var paint_version: int = 0
## The tune it plays (FEATURES F3), -1 for none. Looks and sound only: free
## and no effect on guests. Saved only when not -1.
var music: int = -1
## Serving counters (FEATURES F8): 1, or 2 once the second is bought. Two
## serve twice the places, hold a longer line and cost half again to run.
## Saved only when 2.
var counters: int = 1
## The recipe (FEATURES F9), one of StallRecipes.IDS that its definition
## offers. Saved only when not "standard".
var recipe: String = "standard"
