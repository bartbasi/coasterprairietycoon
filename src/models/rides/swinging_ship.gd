# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Swinging ship (7 by 3 tiles): a carved galleon with 32 seats in two rows of
## 16. The shape lives in thrill_ship.gd, which also builds the looping ship.

const SHIPS: GDScript = preload("res://src/models/rides/thrill_ship.gd")


static func build(_params: Dictionary, _style: ModelStyle) -> ModelResult:
	return SHIPS.galleon()
