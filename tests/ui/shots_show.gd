# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Sets up the fireworks editor and VIP screens for tests/ui/shots.gd, so its
## audit and screenshots cover them. prepare() changes a sandbox park and opens
## the screen; the caller takes the picture. These screens run in a sandbox
## park, so they are not in the default list: use --screens=show_editor,...

const SCREENS: PackedStringArray = [
	"show_page", "show_page_nopad", "show_new_card", "show_editor", "show_editor_empty", "show_card",
	"show_nopad", "show_preview", "show_fill_ask", "vip_coming", "vip_visiting", "vip_result", "vip_news",
]


static func prepare(screen: UiParkScreen, which: String, tree: SceneTree) -> void:
	var park: Park = screen.park
	if which != "show_nopad" and which != "show_page_nopad" and not which.begins_with("vip"):
		_pads(park, 3)
	match which:
		"show_page":
			_show(park, true)
			screen.open_manage("fireworks")
		"show_page_nopad":
			screen.open_manage("fireworks")
		"show_new_card":
			screen.open_fireworks(0)
		"show_editor":
			_show(park, true)
			screen.open_fireworks(1)
		"show_editor_empty":
			_show(park, false)
			screen.open_fireworks(1)
		"show_card":
			_show(park, true)
			screen.open_fireworks(1)
			await tree.process_frame
			await tree.process_frame
			_editor(screen)._open_settings("edit")
		"show_nopad":
			screen.open_fireworks(0)
		"show_preview":
			_show(park, true)
			screen.open_fireworks(1)
			await tree.process_frame
			var editor: UiShowEditor = _editor(screen)
			editor.set_playhead(int(float(editor.length_ms()) * 0.62))
			editor.play()
			for i: int in 70:
				await tree.process_frame
		"show_fill_ask":
			_show(park, true)
			screen.open_fireworks(1)
			await tree.process_frame
			_editor(screen).fill_for_me()
		"vip_coming":
			_vip(park, "coming", false)
			screen.open_manage("vip")
		"vip_visiting":
			await _guests(park, tree)
			_vip(park, "visiting", true)
			screen.open_manage("vip")
		"vip_result":
			park.vip.last_result = "nothing"
			park.vip.praised = 2
			park.vip.demands = [{"kind": "ride", "category": "thrill", "excitement": 500, "item": "", "state": "met"}, {"kind": "eat", "category": "", "excitement": 0, "item": "", "state": "failed"}, {"kind": "clean", "category": "", "excitement": 0, "item": "", "state": "met"}]
			screen.open_manage("vip")
		"vip_news":
			_vip(park, "coming", false)
			screen.add_news("A VIP is coming to your park soon. Tap to see the wishes.", false, screen.open_manage.bind("vip"))
			screen._open_news()
	for i: int in 6:
		await tree.process_frame


static func _editor(screen: UiParkScreen) -> UiShowEditor:
	for layer: Control in screen.layers:
		if is_instance_valid(layer) and layer is UiShowEditor:
			return layer
	return null


static func _pads(park: Park, count: int) -> void:
	var placed: int = 0
	var mid: Vector2i = Vector2i(park.world.width / 2, park.world.height / 2)
	for i: int in 40:
		if placed >= count:
			return
		if park.execute(WorldArea.scenery_place(Fireworks.LAUNCH_PAD, mid.x - 6 + placed * 5 + (i % 2), mid.y + 4 + (i % 3), 0)).ok:
			placed += 1


## One show in slot 1, filled for it when asked.
static func _show(park: Park, filled: bool) -> void:
	var track: ShowTrackDef = park.defs.show_track(park.defs.show_track_ids()[0])
	var added: CommandResult = park.execute(FireworksArea.show_add("Show 1", track.id))
	if not added.ok or not filled:
		return
	var slot: int = int(added.data["slot"])
	var cues: Array[Dictionary] = UiShowFill.make(park, track, Fireworks.pad_ids(park), UiShowFill.budget_for(park))
	park.execute(FireworksArea.cue_add(slot, cues))
	park.execute(FireworksArea.show_set(slot, {"schedule": "every"}))


## Runs the park until a guest is inside, so a VIP can be a real one.
static func _guests(park: Park, tree: SceneTree) -> void:
	for chunk: int in 12:
		for i: int in 700:
			park.tick()
		for id: int in park.guests.ids:
			if park.guests.guest(id).inside:
				await tree.process_frame
				return
	await tree.process_frame


static func _vip(park: Park, phase: String, with_guest: bool) -> void:
	park.vip.phase = VipVisit.Phase.VISITING if phase == "visiting" else VipVisit.Phase.COMING
	park.vip.arrive_tick = park.clock.tick + (0 if phase == "visiting" else 2 * SimClock.TICKS_PER_DAY)
	park.vip.guest_id = 0
	if with_guest:
		for id: int in park.guests.ids:
			if park.guests.guest(id).inside:
				park.vip.guest_id = id
				break
	var states: Array[String] = ["open", "open", "open"]
	if phase == "visiting":
		states = ["met", "open", "failed"]
	park.vip.demands = [
		{"kind": "ride", "category": "thrill", "excitement": 450, "item": "", "state": states[0]},
		{"kind": "eat", "category": "", "excitement": 0, "item": "", "state": states[1]},
		{"kind": "queue", "category": "", "excitement": 0, "item": "", "state": states[2]},
	]
