# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Shows two findings about a ride whose exit path is cut after the ride is open
## (docs/reviews/qa-2026-12-23.md, findings 1 and 2). It plays the all-parks bot
## on a park for a few days, then, as a player with the path tool would:
##   mode "remove": removes the exit path piece itself (the ride keeps running
##                  with no exit node, and a breakdown is never repaired)
##   mode "island": removes the piece that joins the exit stub to the park (the
##                  exit stays a path piece, but an island: guests who ride get
##                  shut in on it)
##
##   godot --headless --path . --script res://tools/soak/repro_cut_exit.gd -- --mode=island [--scenario=s05_old_gristmill_fair] [--seed=2]

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const PlayBot: GDScript = preload("res://tools/bot/play_bot.gd")
const ParkWatch: GDScript = preload("res://tools/bot/park_watch.gd")


func _init() -> void:
	var mode: String = "island"
	var scenario: String = "s05_old_gristmill_fair"
	var seed_value: int = 2
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			mode = arg.get_slice("=", 1)
		elif arg.begins_with("--scenario="):
			scenario = arg.get_slice("=", 1)
		elif arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=", 1))
	var park: Park = ParkSetup.new_park(seed_value, scenario)
	var bot: RefCounted = PlayBot.new()
	bot.park_seed = seed_value
	bot.run(park, 5 * SimClock.TICKS_PER_DAY)
	var graph: PathGraph = park.world.paths
	var victim: int = 0
	var cut_node: int = 0
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r.state != Ride.State.OPEN or r.is_tracked() or r.exit_node == 0:
			continue
		var n: PathNode = graph.node(r.exit_node)
		if n == null or n.kind != PathNode.KIND_PATH or n.link_count() != 1:
			continue
		if mode == "remove":
			cut_node = n.id
		else:
			for dir: int in 4:
				if n.links[dir] != 0 and graph.node(n.links[dir]).kind == PathNode.KIND_PATH:
					cut_node = n.links[dir]
		if cut_node != 0:
			victim = id
			break
	if victim == 0:
		print("no ride with a stub exit in this park at day 5, try another seed")
		quit(1)
		return
	var ride: Ride = park.rides.ride(victim)
	print("%s seed %d: ride %d (%s), exit node %d. Removing path node %d." % [scenario, seed_value, victim, ride.name, ride.exit_node, cut_node])
	var res: CommandResult = park.execute(WorldArea.path_remove([cut_node]))
	print("path_remove ok: %s %s" % [res.ok, res.error])
	for day: int in 10:
		for t: int in SimClock.TICKS_PER_DAY:
			park.tick()
		var q: Ride = park.rides.ride(victim)
		var shut_in: int = 0
		for gid: int in park.guests.ids:
			var g: Guest = park.guests.guest(gid)
			if g.inside and q.exit_node != 0 and g.node == q.exit_node:
				shut_in += 1
		print("day %d: ride state %d, exit_node %d, joined to gate %s, riders so far %d, breakdown '%s', guests standing on the exit piece %d" % [
			day + 1, q.state, q.exit_node, ParkWatch.joined(graph, q.exit_node, park.world.gate_node), q.riders_total, q.breakdown, shut_in])
	quit(0)
