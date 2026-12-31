# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Saved parks open through SaveStore.open_save_background behind a moving
## card when the shell is in the tree. Tests run outside the tree, where the
## shell keeps the straight way: the park is read at once, no card, no job
## left behind. The in-tree cases (card, Back, a fold, a park opened from
## inside another) are run by a scratch script and listed in the report.

const ParkSetup: GDScript = preload("res://tools/bot/park_setup.gd")
const ModelWarm = preload("res://src/render/model_warm.gd")
const SLOT: String = "test_bg_open"

var shell: UiAppShell
var _lib: DefLibrary = null


func before_each() -> void:
	UiParkScreen.saving_enabled = true
	UiSettings.persist = false
	if _lib == null:
		_lib = ParkSetup.library()
	shell = UiAppShell.new()
	shell.make_audio = false
	shell.defs = _lib
	shell._setup(false)


func after_each() -> void:
	if shell.park_screen != null and is_instance_valid(shell.park_screen) and shell.park_screen.park != null:
		var key: String = shell.park_screen.save_key()
		SaveStore.delete_park(key)
		for i: int in SaveStore.AUTOSAVE_SLOTS:
			SaveStore.delete_park("%s_auto%d" % [key, i + 1])
	SaveStore.delete_park(SLOT)
	if is_instance_valid(shell):
		shell.free()
	UiSettings.persist = true
	UiButton.hint_sink = Callable()


func _saved() -> String:
	var p: Park = ParkSetup.new_park(1)
	assert_eq(SaveStore.save_park(p, SLOT), "")
	return SaveStore.state_hash(p)


func test_outside_the_tree_a_park_opens_at_once_with_no_card() -> void:
	_saved()
	# What open_save gives: the park under the key it plays on.
	var want: String = SaveStore.state_hash(SaveStore.open_save(SLOT, _lib))
	assert_true(shell._card_up(), "nothing stops it")
	assert_null(shell._load_card, "no card outside the tree")
	shell.continue_from([{"slot": SLOT}] as Array[Dictionary])
	assert_not_null(shell.park_screen, "open when the call returns")
	if shell.park_screen == null:
		return
	assert_eq(SaveStore.state_hash(shell.park_screen.park), want)
	assert_false(SaveStore.is_opening(SLOT), "no job left reading the slot")
	shell._card_down()
	assert_false(UiOpening.busy)


func test_the_read_gives_what_open_save_gives() -> void:
	_saved()
	# Outside the tree nothing waits, so this await returns at once.
	var a: Park = await shell._read_save(SLOT)
	var b: Park = SaveStore.open_save(SLOT, _lib)
	assert_not_null(a)
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))
	assert_eq(SaveStore.key_of(a), SaveStore.key_of(b))


func test_a_save_that_fails_says_why_as_before() -> void:
	shell.continue_from([{"slot": "zz_not_there"}] as Array[Dictionary])
	assert_null(shell.park_screen)
	assert_eq(shell.screen_id, UiAppShell.Screen.START)
	assert_true(str(shell._toast.label).contains("no saved park"), str(shell._toast.label))


func test_continue_outside_the_tree_opens_at_once_and_builds_nothing_early() -> void:
	_saved()
	var want: String = SaveStore.state_hash(SaveStore.open_save(SLOT, _lib))
	shell.continue_park(SLOT)
	assert_not_null(shell.park_screen, "open when the call returns")
	if shell.park_screen != null:
		assert_eq(SaveStore.state_hash(shell.park_screen.park), want)
	assert_null(shell._load_card)
	assert_false(UiOpening.busy, "the card is down")
	assert_false(ModelWarm.busy(), "the early builds are only for a park read on a worker")
