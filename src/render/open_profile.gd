# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Times the steps of opening a park, for tests/render/open_bench.gd. Off
## unless a bench turns it on; then each step adds its milliseconds under its
## name. The views call lap() round their costly first time work.

static var on: bool = false
static var ms: Dictionary[String, float] = {}


## Adds the time since `since` (Time.get_ticks_usec()) to `step` and returns
## the time now, so laps chain.
static func lap(step: String, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	# Only the main thread writes the table: path pieces are made on workers
	# with the same code (PathView._make_pieces()).
	if on and OS.get_thread_caller_id() == OS.get_main_thread_id():
		ms[step] = ms.get(step, 0.0) + float(now - since) / 1000.0
	return now


static func clear() -> void:
	ms.clear()
