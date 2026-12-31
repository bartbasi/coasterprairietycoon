# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name RideDef
extends RefCounted
## One ride type, flat or tracked. Fields are the ROSTER columns. JSON keys in
## data/rides/ and data/coasters/ have the same names as these fields.

var id: String = ""
var name: String = ""
var blurb: String = ""
## "coaster", "thrill", "gentle", "water" or "transport".
var category: String = "gentle"
## "flat" or "tracked".
var kind: String = "flat"
var phase: int = 2
## Flat rides: tiles before rotation, and clearance in meters.
var footprint: Vector2i = Vector2i(3, 3)
var clearance: int = 8
## Cents.
var build_cost: int = 0
var run_cost: int = 0
## Base ratings in hundredths (flat rides).
var excitement: int = 0
var intensity: int = 0
var nausea: int = 0
var seats: int = 0
var cycle_s: int = 100
## "timed", "power", "circuit", "walkthrough", "show" or "boat_hire".
var mode: String = "timed"
var duration_min: int = 40
var duration_max: int = 120
var duration_default: int = 60
var reliability: int = 95
var wear: int = 2
var covered: bool = false
## Small riders (children, DESIGN 7.18) may ride (ROSTER "Small" column).
var small_riders: bool = true
var breakdowns: PackedStringArray = PackedStringArray()
var model: String = ""
var model_params: Dictionary = {}
## Tracked rides only: the ROSTER 2.1 to 2.4 columns under their own keys
## (track_price, support_price, max_height, max_speed, lift_min, lift_max,
## families, banks, curve_sizes, cars_min, cars_max, cars_default, car_price,
## seats_per_car, trains_max, rating constants a_e to b_n, clearances).
var track: Dictionary = {}
## Boat hire rides only (ROSTER 6): how many boats, what each costs to buy
## and to run each month, in cents. seats is the seats in one boat.
var boats_min: int = 0
var boats_max: int = 0
var boats_default: int = 0
var boat_price: int = 0
var boat_run_cost: int = 0
## Research tier 1 to 4 when a scenario lists this ride as research
## (DESIGN 15.3, the ROSTER Res column).
var research_tier: int = 1
## What each paint slot colors, 1 to 4 short words ("Roof", "Horses").
## Empty: it cannot be painted. A tracked ride without the key gets
## PaintPalette.TRACK_SLOTS from the loader.
var paint_slots: PackedStringArray = PackedStringArray()
## Extras a flat ride may be fitted with (FEATURES F4): "lights",
## "effects", "seats", "splash". Empty: none.
var extras: PackedStringArray = PackedStringArray()
## Train style ids for the view (FEATURES F21), short lower case ids.
## Empty: the one look it has.
var train_styles: PackedStringArray = PackedStringArray()


## A dock on a lake with boats that guests take out (ROSTER 6).
func is_boat_hire() -> bool:
	return kind == "flat" and mode == "boat_hire"
