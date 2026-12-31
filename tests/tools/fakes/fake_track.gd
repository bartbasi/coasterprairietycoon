# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends TrackRide
## A track whose circuit is closed when a test says so.

var closed: bool = false


func is_circuit_complete() -> bool:
	return closed
