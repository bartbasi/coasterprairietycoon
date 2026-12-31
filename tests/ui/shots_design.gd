# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Sets up the track designer and saved design screens for tests/ui/shots.gd,
## so its audit and screenshots cover them. They are not in the default list:
## use --screens=design_page,design_field,...

const PAGES: PackedStringArray = ["design_page", "design_page_work", "design_copy", "design_delete", "design_rename"]
const PARKS: PackedStringArray = ["design_field", "design_edit", "design_save", "design_save_kb", "design_list", "design_list_off", "design_ghost", "design_ghost_bad", "join_s08", "join_s10", "join_held", "ride_cable", "views_popover", "views_legend", "views_legend_land"]
const HOPPER: String = "junior_coaster_meadow_hopper"


## The designer page, alone or with a sheet over it. A saved design is added
## to the store for the shot and deleted again.
static func page(shell: UiAppShell, which: String, tree: SceneTree) -> void:
	var work: Dictionary = {}
	if which == "design_page_work":
		work = {"slot": ScenarioDef.DESIGNER_ID, "scenario": ScenarioDef.DESIGNER_ID, "date_text": "Day 3 of May, Year 1"}
	var page_now: UiDesignerPage = UiDesignerPage.new(shell._library(), work)
	page_now.sheet_requested.connect(shell._open_modal)
	UiKit.clear(shell._stage)
	shell.current = page_now
	shell._stage.add_child(page_now)
	await tree.process_frame
	await tree.process_frame
	match which:
		"design_copy":
			page_now.ask_copy("builtin:" + HOPPER, "Meadow Hopper")
		"design_rename":
			page_now.ask_rename("builtin:" + HOPPER, "Meadow Hopper")
		"design_delete":
			page_now.ask_delete("builtin:" + HOPPER, "Meadow Hopper")


## A park screen set up for the shot. Returns it.
static func park(shell: UiAppShell, which: String, tree: SceneTree) -> UiParkScreen:
	if shell.park_screen != null and is_instance_valid(shell.park_screen):
		shell._free_park()
		await tree.process_frame
		await tree.process_frame
	match which:
		"design_field":
			shell._begin_designer("")
		"design_edit":
			shell._begin_designer("builtin:" + HOPPER)
		"design_list_off":
			shell._begin_new("clover_meadow_slice")
		"join_s08", "join_held":
			shell._begin_new("s08_twin_ponds_estate")
		"join_s10":
			shell._begin_new("s10_lantern_bay_boardwalk")
		_:
			shell._begin_new("sandbox_meadow")
	for i: int in 4:
		await tree.process_frame
	var screen: UiParkScreen = shell.park_screen
	screen.set_speed(0)
	match which:
		"design_save", "design_save_kb":
			UiDesignNameSheet.keyboard_override = int(screen.size.y * 0.5) if which == "design_save_kb" else -1
			var sheet: UiDesignNameSheet = UiDesignNameSheet.new("Save design", "Meadow Hopper", "Save", "It keeps the track, the trains and the ratings of the last test. Scenery is not kept.")
			screen.add_layer(sheet)
		"design_list", "design_list_off":
			screen._open_build()
			await tree.process_frame
			var build: UiBuildSheet = screen.layers.back() as UiBuildSheet
			build._pick_group(UiBuildSheet.DESIGNS)
		"ride_cable":
			# A line of track given a chairlift's def: its Operation page has no waiting.
			var made: CommandResult = screen.park.execute(TrackArea.track_start("go_karts", 30, 40, screen.park.world.tile_low(Vector2i(30, 40)), 1, 6))
			var cable_ride: Ride = screen.park.rides.ride(int(made.data.get("id", 0)))
			cable_ride.def = screen.park.defs.ride("chairlift")
			screen.open_panel("ride", cable_ride.id)
			await tree.process_frame
			(screen.panels[0] as UiInfoPanel).select_tab(2)
		"views_popover":
			screen._open_views()
		"views_legend":
			screen.extras.set_overlay(&"happiness")
		"views_legend_land":
			screen.extras.set_overlay(&"land")
		"join_s08", "join_s10":
			# The ready made card's two taps: the first one shows the ghost where the
			# search puts it, with the words under it (UX 5.10).
			var wanted: String = "Old Oak Rumbler" if which == "join_s08" else "Penny Hill"
			for row: Dictionary in UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, shell._library()))):
				if (row["design"] as TrackDesign).name == wanted:
					screen.tools.start_design(row["design"], true)
			screen.tools.designing.auto = true
			var builds_before: int = int(screen.view.ghosts.get("track_builds"))
			var started_at: int = Time.get_ticks_msec()
			for i: int in 120:
				await tree.process_frame
				if not screen.tools.designing.searching:
					break
			screen.tools.designing.changed.emit()
			var found_at: int = Time.get_ticks_msec()
			# The track ghost is built on a worker: wait until it is on the screen,
			# and say how long the player looks at the bare tiles meanwhile.
			var frames: int = 0
			while frames < 900 and (int(screen.view.ghosts.get("track_builds")) == builds_before or screen.view.ghosts.get("_track_job") != null):
				await tree.process_frame
				frames += 1
			print("%s: search %d ms, then bare tiles for %d frames, %d ms" % [which, found_at - started_at, frames, Time.get_ticks_msec() - found_at])
			print("%s: ghost at %s turn %d, %s" % [which, str(screen.tools.designing.station_tile()), screen.tools.designing.rot, str(screen.tools.info()["text"])])
		"join_held":
			# Turn asked while the search still runs: the card says it waits.
			for row: Dictionary in UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(screen.park, shell._library()))):
				if (row["design"] as TrackDesign).name == "Old Oak Rumbler":
					screen.tools.start_design(row["design"], true)
			screen.tools.designing.auto = true
			await tree.process_frame
			screen.tools.designing.rotate()
			screen.tools.designing.move_height(1)
			print("join_held: searching %s, %s" % [str(screen.tools.designing.searching), str(screen.tools.info()["text"])])
		"design_ghost", "design_ghost_bad":
			screen.tools.start_design(shell._library().designs[HOPPER])
			for i: int in 3:
				await tree.process_frame
			if which == "design_ghost_bad":
				screen.tools.designing._tile = Vector2i(0, 0)
				screen.tools.designing._recheck()
	for i: int in 4:
		await tree.process_frame
	return screen
