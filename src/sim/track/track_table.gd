# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name TrackTable
extends RefCounted
## One whole piece table. TrackCatalog.make_table makes it, on any thread,
## and TrackCatalog.use_table puts it in use, on the main thread. Nothing
## changes it after it is made.

## Piece id to TrackPiece.
var pieces: Dictionary = {}
## Every piece id, in the catalog's fixed order.
var ids: PackedStringArray = PackedStringArray()
## The pieces trains can enter at a slope and bank, under "slope,bank", in
## the same order.
var by_entry: Dictionary = {}
## Station length in tiles to its TrackPiece, for every length allowed.
var stations: Dictionary = {}
## The speed over the top the overbanked turn is shaped for, in m/s.
var overbank_speed: float = 0.0
