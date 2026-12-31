# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSettingsPanel
extends UiModal
## Settings (UX 10.5): sound, text size, reduce motion and the controls side.
## Changes apply at once and are saved. `changed` tells the shell to relayout.

signal changed

var audio: AudioDirector = null


func _init(audio_director: AudioDirector = null) -> void:
	super(560.0)
	audio = audio_director
	add_title("Settings")
	var scroll: ScrollContainer = UiKit.scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = UiScale.dp(96.0)
	fill_height_dp = 520.0
	body.add_child(scroll)
	var rows: VBoxContainer = UiKit.vbox(10.0)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	rows.add_child(UiKit.heading("Sound"))
	rows.add_child(_slider_row("Music", UiSettings.music, func(v: float) -> void: UiSettings.music = v))
	rows.add_child(_slider_row("Effects", UiSettings.effects, func(v: float) -> void: UiSettings.effects = v))
	rows.add_child(_slider_row("Crowd", UiSettings.crowd, func(v: float) -> void: UiSettings.crowd = v))
	rows.add_child(UiKit.heading("Display"))
	rows.add_child(UiKit.label("Text size", 14.0, UiPal.SOFT))
	var sizes: HBoxContainer = UiKit.hbox(4.0)
	for percent: int in UiSettings.TEXT_SIZES:
		var chip: UiButton = UiKit.button("%d%%" % percent, UiButton.Look.CHIP, &"", 56.0, 48.0)
		chip.active = percent == UiSettings.text_percent
		chip.pressed.connect(_set_text_size.bind(percent))
		sizes.add_child(chip)
	rows.add_child(sizes)
	rows.add_child(UiKit.label("Graphics", 14.0, UiPal.SOFT))
	var levels: HBoxContainer = UiKit.hbox(4.0)
	for level: int in UiSettings.GRAPHICS_NAMES.size():
		var chip3: UiButton = UiKit.button(UiSettings.GRAPHICS_NAMES[level], UiButton.Look.CHIP, &"", 88.0, 48.0)
		chip3.active = level == UiSettings.graphics
		chip3.pressed.connect(_set_graphics.bind(level))
		levels.add_child(chip3)
	rows.add_child(levels)
	var graphics_words: Label = UiKit.label(UiSettings.GRAPHICS_WORDS[UiSettings.graphics], 13.0, UiPal.SOFT)
	graphics_words.name = &"graphics_words"
	rows.add_child(graphics_words)
	rows.add_child(_toggle_row("Reduce motion", UiSettings.reduce_motion, func(on: bool) -> void: UiSettings.reduce_motion = on))
	rows.add_child(UiKit.label("Overlay colors", 14.0, UiPal.SOFT))
	var palettes: HBoxContainer = UiKit.hbox(4.0)
	var palette_chips: Array[UiButton] = []
	for high: bool in [false, true]:
		var chip4: UiButton = UiKit.button("High contrast" if high else "Default", UiButton.Look.CHIP, &"", 144.0, 48.0)
		chip4.name = &"palette_high" if high else &"palette_default"
		chip4.active = high == UiSettings.high_contrast
		palette_chips.append(chip4)
		chip4.pressed.connect(func() -> void:
			UiSettings.high_contrast = high
			UiSettings.save_all()
			for other: UiButton in palette_chips:
				other.active = (other == chip4))
		palettes.add_child(chip4)
	rows.add_child(palettes)
	rows.add_child(UiKit.heading("Game"))
	rows.add_child(_quiet_toggle("Pause on breakdown", UiSettings.pause_on_breakdown, func(on: bool) -> void: UiSettings.pause_on_breakdown = on))
	rows.add_child(_quiet_toggle("Show next steps", UiSettings.show_next_steps, func(on: bool) -> void: UiSettings.show_next_steps = on))
	if OS.get_name() == "Windows":
		rows.add_child(_quiet_toggle("Edge scrolling", UiSettings.edge_scroll, func(on: bool) -> void: UiSettings.edge_scroll = on))
	rows.add_child(UiKit.heading("News to show"))
	rows.add_child(UiKit.label("Objective and crash news always show.", 13.0, UiPal.SOFT))
	for kind: Dictionary in UiNewsKinds.KINDS:
		var id: String = str(kind["id"])
		rows.add_child(_quiet_toggle(str(kind["label"]), not UiSettings.muted_news.has(id), func(on: bool) -> void:
			var at: int = UiSettings.muted_news.find(id)
			if on and at >= 0:
				UiSettings.muted_news.remove_at(at)
			elif not on and at < 0:
				UiSettings.muted_news.append(id)))
	rows.add_child(UiKit.heading("Controls"))
	rows.add_child(UiKit.label("Build and tools on the", 14.0, UiPal.SOFT))
	var sides: HBoxContainer = UiKit.hbox(4.0)
	for side: String in ["Right", "Left"]:
		var chip2: UiButton = UiKit.button(side, UiButton.Look.CHIP, &"", 88.0, 48.0)
		chip2.active = (side == "Left") == UiSettings.mirror
		chip2.pressed.connect(_set_side.bind(side == "Left"))
		sides.add_child(chip2)
	rows.add_child(sides)
	if OS.is_debug_build():
		rows.add_child(UiKit.heading("Test build"))
		rows.add_child(_toggle_row("Open all parks", UiSettings.open_all_parks, func(on: bool) -> void:
			UiSettings.open_all_parks = on
			UiSettings.apply_test_build()))
	var done: UiButton = UiKit.primary("Done")
	done.pressed.connect(close)
	body.add_child(done)


func _slider_row(name_text: String, start: float, setter: Callable) -> HBoxContainer:
	var row: HBoxContainer = UiKit.hbox(8.0)
	var name_label: Label = UiKit.label(name_text, 14.0)
	name_label.custom_minimum_size.x = UiScale.dp(72.0)
	name_label.size_flags_horizontal = Control.SIZE_FILL
	row.add_child(name_label)
	var slider: UiSlider = UiSlider.new(start)
	row.add_child(slider)
	var percent: Label = UiKit.label("%d%%" % roundi(start * 100.0), 14.0, UiPal.INK, true, false)
	percent.custom_minimum_size.x = UiScale.dp(48.0)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(percent)
	slider.changed.connect(func(v: float) -> void:
		setter.call(v)
		percent.text = "%d%%" % roundi(v * 100.0)
		UiSettings.apply_audio(audio)
		UiSettings.save_all())
	return row


func _toggle_row(name_text: String, start: bool, setter: Callable) -> UiButton:
	var row: UiButton = UiKit.button("%s: %s" % [name_text, "On" if start else "Off"], UiButton.Look.CHIP, &"", 200.0, 48.0)
	row.active = start
	row.align_left = true
	row.pressed.connect(func() -> void:
		var now: bool = not row.active
		row.active = now
		row.label = "%s: %s" % [name_text, "On" if now else "Off"]
		setter.call(now)
		UiSettings.apply_scale()
		UiSettings.save_all()
		changed.emit())
	return row


## An On or Off row that is saved at once and leaves the panel as it is, so a
## long list keeps its place. The park picks the change up when the panel closes.
func _quiet_toggle(name_text: String, start: bool, setter: Callable) -> UiButton:
	var row: UiButton = UiKit.button("%s: %s" % [name_text, "On" if start else "Off"], UiButton.Look.CHIP, &"", 200.0, 48.0)
	row.active = start
	row.align_left = true
	row.pressed.connect(func() -> void:
		var now: bool = not row.active
		row.active = now
		row.label = "%s: %s" % [name_text, "On" if now else "Off"]
		setter.call(now)
		UiSettings.save_all())
	return row


func _set_text_size(percent: int) -> void:
	UiSettings.text_percent = percent
	UiSettings.apply_scale()
	UiSettings.save_all()
	changed.emit()


func _set_graphics(level: int) -> void:
	UiSettings.graphics = level
	UiSettings.save_all()
	changed.emit()


func _set_side(left: bool) -> void:
	UiSettings.mirror = left
	UiSettings.save_all()
	changed.emit()
