# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Prints what the staff, litter, breakdowns and queues look like after N months of bot play.
##   timeout 600 godot --headless --path . --script res://tools/bot/diag.gd -- --months=4

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")


func _init() -> void:
	var months: int = 4
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--months="):
			months = int(arg.get_slice("=", 1))
	var park: Park = ParkSetup.new_park(1)
	var bot: RefCounted = Autopilot.new()
	bot.run(park, months * SimClock.TICKS_PER_MONTH)
	print(ParkSetup.line(park))
	var litter: int = 0
	var vomit: int = 0
	for id: int in park.world.paths.ids:
		var n: PathNode = park.world.paths.node(id)
		litter += n.litter
		vomit += n.vomit
	print("litter total %d, vomit total %d, path nodes %d" % [litter, vomit, park.world.paths.ids.size()])
	for id: int in park.staff.ids:
		var m: StaffMember = park.staff.member(id)
		print("staff %d %s state %d job '%s' jobs_done %d wage %d" % [id, m.kind, m.state, m.job, m.jobs_done, park.staff.wage(m.kind, m.level)])
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		print("ride %d %s state %d queue %d price %d riders_total %d condition %d breakdowns %d E%d I%d N%d" % [id, r.name, r.state, r.queue.size(), r.price, r.riders_total, r.condition, r.breakdowns_this_year, r.excitement, r.intensity, r.nausea])
	for id: int in park.stalls.ids:
		var s: Stall = park.stalls.stall(id)
		print("stall %d %s price %d sold %d queue %d" % [id, s.name, s.price, s.sold_total, s.queue.size()])
	print("stats: %s" % str(park.guests.stats(park)))
	var counts: Dictionary = {}
	for id: int in park.guests.ids:
		var g: Guest = park.guests.guest(id)
		counts[g.state] = int(counts.get(g.state, 0)) + 1
	print("guest states: %s" % str(counts))
	print("events: %s" % str(bot.event_counts))
	quit(0)
