# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the builder with riders aboard (the strip says it waits, the
## buttons that would be refused are off), the Demolish card and the Leave this
## park card on the inner screen of the fold, and the price line. Needs a window:
##     bash scripts/gpu.sh 200 --path . --script res://tests/ui/shots_riders_wait.gd -- --out="<dir>"

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
}

var _out: String = "user://shots_riders/"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in DEVICES:
		var spec: Dictionary = DEVICES[device]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = 100
		UiSettings.apply_scale()
		await _builder(device, spec["size"])
		await _cards(device, spec["size"])
	quit(0)


func _sub(size: Vector2i) -> SubViewport:
	var sub: SubViewport = SubViewport.new()
	sub.size = size
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sub)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.35, 0.55, 0.35)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub.add_child(backdrop)
	return sub


func _builder(device: String, size: Vector2i) -> void:
	var sub: SubViewport = _sub(size)
	await process_frame
	UiScale.measure(sub)
	var park: Park = Fx.park(96)
	var ids: Array = ["straight"] + Fx.hill(3, true) + ["straight"]
	var ride: Ride = Fx.layout(park, 20, 40, 0, ids, false)
	ride.opened_tick = 5
	ride.riders = PackedInt32Array([7, 0, 0, 0])
	var rig: Variant = Rig.new(park)
	var host: ToolHost = rig.host
	host.edit_track(ride.id)
	var panel: UiTrackPanel = UiTrackPanel.new()
	panel.tools = host
	panel.park = park
	panel.track = host.track
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub.add_child(panel)
	await process_frame
	var safe: Rect2 = UiScale.safe_rect(sub)
	panel.rebuild(UiScale.form_of(Vector2(size) / float(DEVICES[device]["density"])), false, safe)
	host.track.changed.connect(panel.refresh)
	panel.refresh()
	for i: int in 6:
		await process_frame
	sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_builder_waiting.png" % [_out, device]))
	print("shots riders: %s strip '%s' build disabled %s reason '%s' demolish disabled %s" % [device, panel.strip.label, str((panel.controls[&"build"] as UiButton).disabled), (panel.controls[&"build"] as UiButton).reason, str((panel.controls[&"demolish_last"] as UiButton).disabled)])
	# The game is paused: the strip says to press Play, and Play is orange.
	host.is_paused = true
	panel.refresh()
	for i: int in 6:
		await process_frame
	sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_builder_paused.png" % [_out, device]))
	print("shots riders: %s paused strip '%s'" % [device, panel.strip.label])
	host.is_paused = false
	panel._process(0.0)
	# The riders get off: ready by itself.
	ride.riders = PackedInt32Array([0, 0, 0, 0])
	for i: int in 6:
		await process_frame
	sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_builder_ready.png" % [_out, device]))
	print("shots riders: %s after the riders left: strip '%s' build disabled %s" % [device, panel.strip.label, str((panel.controls[&"build"] as UiButton).disabled)])
	rig.free_all()
	sub.queue_free()
	await process_frame


func _cards(device: String, size: Vector2i) -> void:
	for which: String in ["demolish", "leave"]:
		var sub: SubViewport = _sub(size)
		await process_frame
		UiScale.measure(sub)
		var card: UiModal
		if which == "demolish":
			card = UiConfirm.new("Demolish the last piece?", "Demolishing refunds 50%. Continue?", "Demolish", "Cancel", true)
		else:
			card = UiSaveOpenCard.new("The park you have open has changes since its last save.", true)
		sub.add_child(card)
		for i: int in 8:
			await process_frame
		sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_card_%s.png" % [_out, device, which]))
		var dp: Vector2 = UiScale.size_dp(sub)
		var band: Vector2 = UiScale.hinge_band(dp.y) if UiScale.has_hinge_band(dp) else Vector2.ZERO
		var worst: String = ""
		for button: UiButton in _buttons(card):
			worst += " [%s %.0f to %.0f dp]" % [button.label, button.global_position.y / UiScale.k, (button.global_position.y + button.size.y) / UiScale.k]
		print("shots riders: %s %s card: band %.0f to %.0f dp, buttons%s" % [device, which, band.x, band.y, worst])
		card.queue_free()
		sub.queue_free()
		await process_frame


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	if node is UiButton and (node as UiButton).is_visible_in_tree():
		out.append(node as UiButton)
	for child: Node in node.get_children():
		out.append_array(_buttons(child))
	return out
