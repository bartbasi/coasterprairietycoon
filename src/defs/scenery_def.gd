# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SceneryDef
extends RefCounted
## A scenery item or a path item (ROSTER 9 to 11). JSON in data/scenery/.

var id: String = ""
var name: String = ""
## "scenery" stands on a tile. "path_item" sits on a path edge.
var kind: String = "scenery"
## Path items: "bench", "bin", "lamp", "screen", "mister", "table" (a
## picnic table, FEATURES F23), "fountain" (a drinking fountain, F25),
## "signpost" (guests near it see further, F24).
## Scenery: "launch_pad"; "gate", an edge piece (DESIGN 18.1) that may
## stand where a path crosses the edge; "neon", a face piece that lights
## the paths near it at night (F26).
var role: String = ""
## A table whose seats are covered for rain and shade (FEATURES F23).
var parasol: bool = false
## A face piece (FEATURES F26): a poster, awning or neon sign that hangs on
## one face of a wall at one level. Its model_params size is "E", as for a
## wall. It needs a wall there and goes with it. It never blocks anything.
var face: bool = false
var theme: String = ""
var phase: int = 2
var build_cost: int = 0
## Running cost a month in cents for a path item, charged a share each day
## on the stalls and facilities line while it stands (FEATURES F25).
var run_cost: int = 0
var value: int = 0
var clearance: int = 4
var model: String = ""
var model_params: Dictionary = {}
## Research tier 1 to 4 when a scenario lists this item as research
## (DESIGN 15.3). Points needed: 200, 320, 480, 720.
var research_tier: int = 1
## True for a roof on posts over a path or queue (DESIGN 18.2): it claims
## only the space from PathNode.CLEARANCE (3 m) above the ground up to its
## clearance, so it may stand over a path or queue tile, path may be laid
## under it later, and scenery that fits below shares its tile. The posts
## stand on the ground at the corners, so the ground under it stays put.
var over_path: bool = false
## True for an edge piece that closes the top of a wall, such as a low trim
## (DESIGN 18.1a): it takes a level like a wall, and nothing stands on it
## (refused with "on_cap").
var cap: bool = false
## What each paint slot colors, 1 to 4 short words. Empty: it cannot be
## painted (PaintPalette).
var paint_slots: PackedStringArray = PackedStringArray()
