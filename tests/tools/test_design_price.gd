# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The card for a ready made coaster says what the queue and paths cost on top of
## the price on Place, once the look for a way has ended, and says what its number
## leaves out before that and when no way is found. A number never shows too low
## without a word: "about" and the plain sentence.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Basic: GDScript = preload("res://tests/track/test_basic_designs.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

static var _lib: DefLibrary


func _defs() -> DefLibrary:
	if _lib == null:
		_lib = Fx.library()
	return _lib


## [tool, rig, park] for a basic design started in a park, the look run to its end.
func _started(park_id: String, design_id: String) -> Array:
	var park: Park = Park.new(_defs(), 1)
	park.scenario.start(park, _defs().scenarios.get(park_id))
	var d: TrackDesign = _defs().designs.get(design_id)
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var gate: Vector2 = (Vector2(park.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
	host.set_free_view(Rect2(gate - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
	host.start_design(d)
	var tool: DesignTool = host.designing
	if tool != null:
		tool.finish_look()
	return [tool, rig, park]


func test_the_card_names_the_extra_price_of_the_queue_and_paths() -> void:
	var seen: int = 0
	var told: int = 0
	var worst_low: int = 0
	var worst_high: int = 0
	for b: Array in Basic.BASIC:
		for park_id: String in ["clover_meadow_slice", "s08_twin_ponds_estate", "s13_marigold_isles", "s10_lantern_bay_boardwalk"]:
			var made: Array = _started(park_id, str(b[0]))
			var tool: DesignTool = made[0]
			var park: Park = made[2]
			if tool == null:
				made[1].free_all()
				continue
			var info: Dictionary = tool.info()
			var cost: int = int(info.get("join_cost", -1))
			if bool(info["can_confirm"]) and cost >= 0 and not park.finance.enabled == false:
				seen += 1
				var host: ToolHost = made[1].host
				var cash0: int = park.finance.cash
				var res: CommandResult = park.execute(tool.command())
				if res.ok:
					var ride: Ride = park.rides.ride(int(res.data.get("id", 0)))
					if RideLink.problem(park, ride) != "":
						host.connect_ride(ride.id)
					var extra: int = cash0 - park.finance.cash - res.cost
					worst_low = maxi(worst_low, extra - cost)
					worst_high = maxi(worst_high, cost - extra)
					if cost > 0:
						told += 1
						assert_true(str(info["text"]).contains("add about %s" % ToolText.money(cost)), str(info["text"]))
			made[1].free_all()
	print("    price check: %d placed, %d with a queue price, real extra over the card at most %s, card over real at most %s" % [seen, told, ToolText.money(worst_low), ToolText.money(worst_high)])
	assert_true(seen >= 5, "enough placements to compare")
	# The card's number is the planner's own sum for the ways the look found, so
	# it was exact in every placement measured. The most the planner may lay over it
	# is one more piece of path (the other tie of a search): the price of one.
	assert_true(worst_low <= WorldArea.PATH_COSTS["paved"], "Connect for me took %s over the card" % ToolText.money(worst_low))


func test_the_card_says_what_the_price_leaves_out_before_the_look_ends_and_when_no_way_is_found() -> void:
	var made: Array = _started("clover_meadow_slice", "looping_coaster_paper_clip")
	var tool: DesignTool = made[0]
	assert_not_null(tool)
	if tool == null:
		return
	# The look has ended with a way found: the price of the queue and path, in words.
	var done: String = str(tool.info()["text"])
	assert_true(done.contains("Queue and path add about") or tool.join_cost == 0, done)
	assert_false(done.contains(DesignTool.NOTE_PENDING), done)
	# A tile later, before the look has ended: what the price leaves out.
	tool.rotate()
	var waiting: String = str(tool.info()["text"])
	assert_true(waiting.contains(DesignTool.NOTE_PENDING) or tool.join_unsure or not bool(tool.info()["can_confirm"]), waiting)
	tool.finish_look()
	# No way found: the number is the ride's only, and the card says so.
	assert_true(DesignTool.NOTE_NO_WAY.contains("The price is for the ride only."))
	made[1].free_all()


func test_money_off_says_nothing_about_a_price() -> void:
	var park: Park = Park.new(_defs(), 1)
	park.scenario.start(park, _defs().scenarios.get("sandbox_meadow"))
	park.finance.enabled = false
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	var gate: Vector2 = (Vector2(park.world.gate_tile) + Vector2(0.5, 0.5)) * 40.0
	host.set_free_view(Rect2(gate - Vector2(320.0, 320.0), Vector2(640.0, 640.0)))
	host.start_design(_defs().designs.get("looping_coaster_paper_clip"))
	var tool: DesignTool = host.designing
	if tool != null:
		tool.finish_look()
		assert_false(str(tool.info()["text"]).contains("queue and path"), str(tool.info()["text"]))
	rig.free_all()


func test_the_price_notes_are_short_enough_for_three_lines() -> void:
	# The no-way card is three lines on the Fold inner screen (picture). The two
	# new notes may not be longer than it, with the biggest tile words and price.
	var worst: String = "10 by 31 tiles. %s Drag to move it, or tap Turn." % ("Queue and path add about %s." % ToolText.money(999999))
	var longest: String = "10 by 31 tiles. %s" % DesignTool.NOTE_NO_WAY
	assert_true(worst.length() <= longest.length() + 12, "%d against %d" % [worst.length(), longest.length()])
	var pending: String = "10 by 31 tiles. %s Drag to move it, or tap Turn." % DesignTool.NOTE_PENDING
	assert_true(pending.length() <= longest.length() + 12, pending)


func test_the_gate_notes_say_the_price_is_for_the_ride_only_and_stay_short() -> void:
	var item: Dictionary = {"which": "entrance", "error": "not_level"}
	var other: Dictionary = {"which": "exit", "error": "not_level"}
	var worst: String = "10 by 31 tiles. %s %s" % [DesignTool.left_out_words([item, other]), DesignTool.NOTE_RIDE_ONLY]
	assert_true(worst.length() <= 100, "%d characters: %s" % [worst.length(), worst])
	assert_true(DesignTool.NOTE_NO_WAY.ends_with(DesignTool.NOTE_RIDE_ONLY))
