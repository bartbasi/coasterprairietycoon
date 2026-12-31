# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Place and edit and the message line must never lie over another control. This builds the HUD and
## the tool bar at the size of every device, at three text sizes, with the build
## hand on either side, lets the layout run for real frames and compares the
## rectangles. Headless is enough:
##     bash scripts/cpu.sh 120 --headless --path . --script res://tests/ui/proof_overlap.gd
## Exit code 0 means no overlap anywhere. Also asks for at least 48 dp.

const FORMS: Array[Array] = [
	["phone", Vector2i(2340, 1080), 3.0, 1],
	["fold", Vector2i(2176, 1812), 2.4, 1],
	["cover", Vector2i(2316, 904), 2.6, 1],
	["window", Vector2i(1280, 720), 1.0, 0],
]

var _failed: int = 0
var _checked: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	for text: int in [100, 150, 200]:
		for form_info: Array in FORMS:
			for mirror: bool in [false, true]:
				await _one(form_info, text, mirror)
	print("proof overlap: %d layouts checked, %d failed" % [_checked, _failed])
	quit(1 if _failed > 0 or _checked == 0 else 0)


func _one(form_info: Array, text: int, mirror: bool) -> void:
	var size: Vector2i = form_info[1]
	UiScale.density_override = float(form_info[2])
	UiScale.touch_override = int(form_info[3])
	UiSettings.text_percent = text
	UiSettings.apply_scale()
	var sub: SubViewport = SubViewport.new()
	sub.size = size
	root.add_child(sub)
	var hud: UiHud = UiHud.new()
	var bar: UiToolBar = UiToolBar.new()
	sub.add_child(hud)
	sub.add_child(bar)
	await process_frame
	UiScale.measure(sub)
	var form: int = UiScale.form(sub)
	hud.rebuild(form, mirror)
	hud.set_tools_hidden(true)
	bar.rebuild(form, mirror)
	bar.show_info({"text": "16 by 32 tiles. Drag to move it, or tap Turn.", "can_confirm": true, "label": "Place, $5,124", "extra_label": "Place and edit", "can_rotate": true}, "Place")
	hud.avoid = bar.solid_parts()
	hud.show_toast("Your park is open. Guests are on their way.")
	await process_frame
	await process_frame
	hud.tick_toast(0.016)
	var tag: String = "%s text %d%% mirror %s" % [form_info[0], text, str(mirror)]
	_checked += 1
	var extra: Rect2 = bar.extra_button.get_global_rect()
	if not bar.extra_button.visible or extra.size.x < 1.0:
		print("proof overlap: FAIL %s: the button is not laid out %s" % [tag, str(extra)])
		_failed += 1
	if not Rect2(Vector2.ZERO, Vector2(size)).encloses(extra.grow(-0.5)):
		print("proof overlap: FAIL %s: off the screen %s" % [tag, str(extra)])
		_failed += 1
	var least: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
	if extra.size.y < least or extra.size.x < least:
		print("proof overlap: FAIL %s: too small %s" % [tag, str(extra.size)])
		_failed += 1
	for owner_node: Control in [hud, bar]:
		for other: Node in owner_node.find_children("*", "UiButton", true, false):
			var button: UiButton = other as UiButton
			if button == bar.extra_button or not button.is_visible_in_tree():
				continue
			var cut: Rect2 = extra.intersection(button.get_global_rect())
			if cut.size.x > 1.0 and cut.size.y > 1.0:
				print("proof overlap: FAIL %s: Place and edit %s is over '%s' %s" % [tag, str(extra), button.label, str(button.get_global_rect())])
				_failed += 1
	# The message line is gone from view (waiting) or lies over no part of the bar.
	if hud.toast_panel.modulate.a > 0.0:
		var line: Rect2 = hud.toast_panel.get_global_rect()
		for part: Control in bar.solid_parts():
			if part.is_visible_in_tree() and line.intersection(part.get_global_rect()).get_area() > 1.0:
				print("proof overlap: FAIL %s: the message line %s is over %s" % [tag, str(line), str(part.get_global_rect())])
				_failed += 1
	sub.queue_free()
	await process_frame
