# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Reproduces the fold bug: a ride panel opened on the inner
## screen, the window changed to the cover shape and back. Prints where the
## panel lies after each change and which of its parts are wider than it.
##   bash scripts/gpu.sh 300 --path . --script res://tests/ui/proof_fold.gd -- --kind=ride

const SHAPES: Dictionary = {
	"inner": {"size": Vector2i(1920, 1598), "density": 2.316},
	"cover": {"size": Vector2i(2765, 1080), "density": 3.136},
}

var _sub: SubViewport
var _shell: UiAppShell
var _kind: String = "ride"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--kind="):
			_kind = arg.trim_prefix("--kind=")
	_run.call_deferred()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _shape(name_text: String) -> void:
	UiScale.density_override = float(SHAPES[name_text]["density"])
	_sub.size = SHAPES[name_text]["size"]
	await create_timer(0.6).timeout
	await _frames(4)


func _report(label: String) -> void:
	var screen: UiParkScreen = _shell.park_screen
	print("== ", label, " k=", UiScale.k, " safe=", screen._safe, " form=", screen.form, " dock=", screen.dock.get_class(), " pos ", screen.dock.position, " size ", screen.dock.size)
	for panel: UiInfoPanel in screen.panels:
		print("  panel ", panel.kind, " pos ", panel.position, " size ", panel.size, " (", panel.size.x / UiScale.k, " dp) custom_min ", panel.custom_minimum_size, " combined_min ", panel.get_combined_minimum_size())
		_wide(panel, panel, 0)
		_small(panel)


func _small(node: Node) -> void:
	for child: Node in node.get_children():
		var c: CanvasItem = child as CanvasItem
		if c != null and not c.visible:
			continue
		var b: UiButton = child as UiButton
		if b != null and (b.size.x < UiScale.dp(47.5) or b.size.y < UiScale.dp(47.5)):
			print("    SMALL ", b.label, " ", b.size / UiScale.k, " dp, min ", b.custom_minimum_size / UiScale.k, " ", b.get_path())
		_small(child)


func _wide(root: Control, node: Node, depth: int) -> void:
	for child: Node in node.get_children():
		var c: Control = child as Control
		if c == null:
			continue
		var m: Vector2 = c.get_combined_minimum_size()
		if m.x > root.size.x * 0.9 and depth < 8:
			print("    ".repeat(depth + 1), c.get_class(), " ", c.name, " min.x=", m.x, " (", m.x / UiScale.k, " dp) size.x=", c.size.x, " custom_min.x=", c.custom_minimum_size.x)
		_wide(root, c, depth + 1)


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	UiScale.touch_override = 1
	UiSettings.text_percent = 100
	UiSettings.apply_scale()
	_sub = SubViewport.new()
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	UiScale.density_override = 2.316
	_sub.size = SHAPES["inner"]["size"]
	root.add_child(_sub)
	await _frames(1)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(6)
	var screen: UiParkScreen = _shell.park_screen
	var park: Park = screen.park
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 30, 30, 0))
	var id: int = int(made.data.get("id", 0))
	screen.open_panel(_kind, id)
	await _frames(6)
	await _report("inner, first")
	await _shape("cover")
	await _report("cover")
	await _shape("inner")
	await _report("inner again")
	var image: Image = _sub.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("user://proof_fold_%s.png" % _kind))
	quit(0)
