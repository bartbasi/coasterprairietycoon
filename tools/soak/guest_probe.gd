# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Loads a park a soak run saved, plays it on without the bot, and prints what
## one guest does and what the path graph says about its way, every few
## seconds. For finding why a guest does not leave.
##
##   bash scripts/cpu.sh 120 --path . --script res://tools/soak/guest_probe.gd -- --folder=qa_soak_sandbox_meadow_1i --slot=g1 --guest=882 --ticks=1600 --every=80
##
## --folder is the dev save folder name, --slot the save in it. The soak run
## that made the save used --save=SLOT and, to keep its folder apart, --tag=.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")


func _init() -> void:
	var folder: String = ""
	var slot: String = ""
	var guest_id: int = 0
	var ticks: int = 1200
	var every: int = 80
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):
			folder = arg.get_slice("=", 1)
		elif arg.begins_with("--slot="):
			slot = arg.get_slice("=", 1)
		elif arg.begins_with("--guest="):
			guest_id = int(arg.get_slice("=", 1))
		elif arg.begins_with("--ticks="):
			ticks = int(arg.get_slice("=", 1))
		elif arg.begins_with("--every="):
			every = maxi(1, int(arg.get_slice("=", 1)))
	SaveStore.use_dev_folder(folder)
	var park: Park = SaveStore.load_park(slot, ParkSetup.library())
	if park == null:
		print("could not load: ", SaveStore.last_error)
		quit(2)
		return
	var gate: int = park.world.gate_node
	print("tick %d, gate node %d, arrival node %d, path version %d, nodes %d" % [park.clock.tick, gate, park.world.arrival_node, park.world.paths.version, park.world.paths.ids.size()])
	for i: int in ticks:
		if i % every == 0:
			_say(park, guest_id, gate)
		park.tick()
		park.events.drain()
	_say(park, guest_id, gate)
	quit(0)


func _say(park: Park, guest_id: int, gate: int) -> void:
	var g: Guest = park.guests.guest(guest_id)
	if g == null:
		print("tick %d: no guest %d" % [park.clock.tick, guest_id])
		return
	var paths: PathGraph = park.world.paths
	var n: PathNode = paths.node(g.node)
	var line: String = "tick %d: state %s node %d (from %d) goal_node %d route %s, wake %d" % [park.clock.tick, Guest.State.keys()[g.state], g.node, g.from_node, g.goal_node, str(g.route), g.wake_tick]
	if n != null:
		line += ", kind %d tile %s z %d, links %s" % [n.kind, str(n.tile), n.z, str(n.links)]
	line += ", distance to gate %d, next step %d, same area as gate %s, field %s" % [paths.distance(g.node, gate), paths.next_step(g.node, gate), str(paths.same_area(g.node, gate)), "built" if paths.has_field(gate) else "none"]
	print(line)
	if n != null:
		for d: int in 4:
			var other: int = n.links[d]
			if other != 0:
				var o: PathNode = paths.node(other)
				print("    link %d -> node %d, kind %s, distance %d, next %d" % [d, other, str(o.kind) if o != null else "gone", paths.distance(other, gate), paths.next_step(other, gate)])
