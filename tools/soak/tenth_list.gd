# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Lists the rides of a park saved as JSON (tools/soak/tenth_park.gd): name, state, pieces and
## entrance. Lines start with "TL|".
##
##   BATCH_OFF=1 bash scripts/cpu.sh 120 --headless --path . --script res://tools/soak/tenth_list.gd -- --file=<park.json>

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")


func _init() -> void:
	var path: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--file="):
			path = arg.get_slice("=", 1)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var park: Park = SaveStore.park_from_dict(data as Dictionary, ParkSetup.library()) if data is Dictionary else null
	if park == null:
		print("TL| could not load %s" % path)
		quit(2)
		return
	print("TL| tick %d, month %d, rides %d, stalls %d, guests %d, mode night phase %s" % [park.clock.tick, park.clock.month_count(), park.rides.ids.size(), park.stalls.ids.size(), park.guests.in_park, DayNight.phase_name(DayNight.phase_at(park.clock.tick))])
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		print("TL| %d %s state %d pieces %d riders %d entrance %s station %s" % [id, r.name, r.state, r.track.segments.size() if r.track != null else -1, r.riders_total, str(r.entrance), str(r.track.station_tile) if r.track != null else "-"])
	quit(0)
