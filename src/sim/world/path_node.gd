# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name PathNode
extends RefCounted
## One path or queue piece, and a node of the path graph (DESIGN 5.7).

const KIND_PATH: int = 0
const KIND_QUEUE: int = 1
## The public road outside the gate.
const KIND_ROAD: int = 2
## Most litter one piece holds (DESIGN 7.13).
const MAX_LITTER: int = 10
## Far ceiling on vomit per piece. DESIGN sets no limit; this only keeps a
## counter from running away.
const MAX_VOMIT: int = 1000
## Containers one bin holds (DESIGN 7.13, ROSTER 9). Guests and handymen
## both read this one. Was 40 before the tuning of 2026-12-24; a save made
## then loads as it is, its bins simply less full.
const BIN_SIZE: int = 80
## Path clearance above the deck (DESIGN 5.7) and the rise of a slope.
const CLEARANCE: int = 3
const SLOPE_RISE: int = 2

var id: int = 0
var tile: Vector2i = Vector2i.ZERO
## Deck height in meters at the low edge.
var z: int = 0
## -1 flat, else the direction (0 north, 1 east, 2 south, 3 west) it rises toward.
var slope: int = -1
var kind: int = KIND_PATH
var style: String = "paved"
## Neighbor node id per direction, or 0 for none.
var links: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Path item def id per edge direction, "" for none.
var items: PackedStringArray = PackedStringArray(["", "", "", ""])
## Per edge: 1 when a guest broke the item (DESIGN 7.16). A broken item does
## nothing until a handyman repairs it. Saved.
var item_broken: PackedByteArray = PackedByteArray([0, 0, 0, 0])
## Per edge: the item's scenery value (ROSTER 9), counted while it works.
## Not saved: set from the definition when the item is placed or loaded.
var item_value: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## Per edge: cents paid for the item, the game day it was built, and how many
## containers a bin holds (DESIGN 7.13, BIN_SIZE).
var item_paid: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var item_day: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var item_fill: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var litter: int = 0
var vomit: int = 0
## Cents paid for the piece and the game day it was built, for refunds
## (ECONOMY 3) and park value (DESIGN 13.7).
var paid: int = 0
var built_day: int = 0
## Placed by the scenario, not the player (ECONOMY 2.6).
var by_scenario: bool = false


## Deck center in Godot world space (meters, Y up).
func center() -> Vector3:
	return Vector3(tile.x * 4.0 + 2.0, z + (1.0 if slope >= 0 else 0.0), tile.y * 4.0 + 2.0)


## Deck height where this piece meets its edge in a direction, or -1 when the
## edge is a sloped side that cannot connect.
func edge_height(dir: int) -> int:
	if slope < 0:
		return z
	if dir == slope:
		return z + SLOPE_RISE
	if dir == (slope + 2) % 4:
		return z
	return -1


## Top of the deck: z, or z + 2 for a slope.
func top() -> int:
	return z + (SLOPE_RISE if slope >= 0 else 0)


## The clearance box on its tile: from the low deck to 3 m over the high deck.
func box_to() -> int:
	return top() + CLEARANCE


func link_count() -> int:
	var count: int = 0
	for i: int in 4:
		if links[i] != 0:
			count += 1
	return count
