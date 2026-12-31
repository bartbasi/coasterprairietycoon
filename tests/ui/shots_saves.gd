# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Sets up the sandbox setup page and the save list screens for tests/ui/shots.gd,
## so its audit and screenshots cover them. Saves go in a folder of their own
## (SaveStore.use_dev_folder) and are deleted again by cleanup().

const SCREENS: PackedStringArray = [
	"sandbox_setup", "sandbox_off", "sandbox_saved", "start_saves", "saves_load", "saves_empty", "saves_save", "saves_full",
	"saves_replace", "saves_delete", "saves_delete_park", "saves_open", "saves_name", "saves_name_kb", "saves_failed",
]
const KEYS: PackedStringArray = ["zz_shot_a", "zz_shot_b"]

static var _on: bool = false


## Gives the shots their own save folder and the saves they show.
static func setup(shell: UiAppShell, full: bool = false) -> void:
	cleanup()
	SaveStore.use_dev_folder("shots_saves")
	SaveStore.make_dirs()
	_on = true
	var lake: Park = _park(shell, "lake", "zz_shot_a", 4800)
	var meadow: Park = Park.new(shell._library(), 3)
	meadow.park_name = "Clover Meadow"
	meadow.save_key = "zz_shot_b"
	meadow.scenario.start(meadow, shell._library().scenario("clover_meadow_slice"))
	for i: int in 2900:
		meadow.tick()
	SaveStore.save_park(lake, "zz_shot_a")
	SaveStore.autosave(lake, "zz_shot_a")
	SaveStore.save_park(meadow, "zz_shot_b")
	if full:
		for n: int in range(1, SaveStore.MANUAL_SLOTS + 1):
			SaveStore.save_manual(lake, "sandbox", n, "Lake save %d" % n)
	else:
		SaveStore.save_manual(lake, "sandbox", 1, "Before the flood")
		SaveStore.save_manual(lake, "sandbox", 2, "Big wheel test")
		SaveStore.save_manual(meadow, "campaign", 1, "Ready for May")


static func _park(shell: UiAppShell, terrain: String, key: String, ticks: int) -> Park:
	var park: Park = Park.new(shell._library(), 5)
	park.save_key = key
	var scenario: ScenarioDef = ScenarioDef.make_sandbox({"size": 32, "terrain": terrain, "seed": 9})
	park.scenario.start(park, scenario)
	park.park_name = UiSandboxWords.park_name(scenario.sandbox_options)
	for i: int in ticks:
		park.tick()
	return park


## Closes every card the shots opened over the shell, the nested ones too.
static func close_cards(shell: UiAppShell) -> void:
	for child: Node in shell.get_children():
		if child is UiModal:
			child.free()
	shell.modal = null


## Removes every save the shots made and goes back to no saves.
static func cleanup() -> void:
	if not _on:
		return
	for entry: Dictionary in SaveStore.list_parks():
		SaveStore.delete_park(str(entry.get("slot", "")))
	_on = false
	UiDesignNameSheet.keyboard_override = -1


## Builds one screen. The caller waits and takes the picture.
static func prepare(shell: UiAppShell, which: String, tree: SceneTree) -> void:
	await _clear(shell, tree)
	match which:
		"sandbox_setup", "sandbox_off", "sandbox_saved":
			var choices: Dictionary = {"seed": 424242, "terrain": "lake", "size": 80, "climate": "warm_coast"}
			if which == "sandbox_off":
				choices["money"] = false
			shell._sandbox_choices = choices
			if which == "sandbox_saved":
				setup(shell)
			shell.show_screen(UiAppShell.Screen.SANDBOX)
			await tree.process_frame
			var page: UiSandboxPage = shell.current as UiSandboxPage
			for i: int in 120:
				if page.picture.is_ready():
					break
				await tree.process_frame
			if which == "sandbox_off":
				page.scroller.scroll_vertical = 100000
		"start_saves":
			setup(shell)
			shell.show_screen(UiAppShell.Screen.START)
		"saves_empty":
			setup(shell)
			for entry: Dictionary in SaveStore.list_parks():
				SaveStore.delete_park(str(entry.get("slot", "")))
			shell.open_saves()
		"saves_load":
			setup(shell)
			shell.open_saves()
		"saves_failed":
			setup(shell)
			var broken: UiSaveList = _save_list(shell)
			broken.new_button.pressed.emit()
			DirAccess.make_dir_recursive_absolute(SaveStore.parks_dir().path_join("manual_sandbox_3.json.tmp"))
			(broken._sub as UiSaveNameSheet).accept_button.pressed.emit()
			DirAccess.remove_absolute(SaveStore.parks_dir().path_join("manual_sandbox_3.json.tmp"))
			shell.modal = broken._sub
		"saves_open":
			setup(shell)
			var open_park: Park = _park(shell, "hills", "zz_shot_b", 100)
			open_park.park_name = "Hills sandbox 32"
			var list: UiSaveList = UiSaveList.new(UiSaveList.Kind.LOAD, open_park, shell._library(), true)
			shell._open_modal(list)
			list._on_open(list.rows[list.rows.size() - 1]["entry"])
			shell.modal = list._sub
		"saves_delete", "saves_delete_park":
			setup(shell)
			shell.open_saves()
			var load_list: UiSaveList = shell.modal as UiSaveList
			for row: Dictionary in load_list.rows:
				var is_named: bool = UiSaveWords.is_manual(row["entry"])
				if is_named == (which == "saves_delete") and row["delete"] != null:
					(row["delete"] as UiButton).pressed.emit()
					break
			shell.modal = load_list._sub
		_:
			# Save as, with a few places used or all of them.
			setup(shell, which == "saves_full")
			var save_list: UiSaveList = _save_list(shell)
			match which:
				"saves_replace":
					(save_list.rows[0]["replace"] as UiButton).pressed.emit()
					shell.modal = save_list._sub
				"saves_name", "saves_name_kb":
					UiDesignNameSheet.keyboard_override = int(shell.size.y * 0.5) if which == "saves_name_kb" else -1
					save_list.new_button.pressed.emit()
					shell.modal = save_list._sub
	for i: int in 4:
		await tree.process_frame


## The Save as list over the shell for the lake park.
static func _save_list(shell: UiAppShell) -> UiSaveList:
	var park: Park = _park(shell, "lake", "zz_shot_a", 4800)
	var list: UiSaveList = UiSaveList.new(UiSaveList.Kind.SAVE, park, shell._library(), true)
	shell._open_modal(list)
	return list


static func _clear(shell: UiAppShell, tree: SceneTree) -> void:
	UiDesignNameSheet.keyboard_override = -1
	close_cards(shell)
	shell.show_screen(UiAppShell.Screen.FRONT)
	await tree.process_frame
