# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The finger of the first hour run (tools/bot/first_hour.gd). It touches the
## real game in a real window the way a phone does: InputEventScreenTouch and
## InputEventScreenDrag go through Input.parse_input_event, so Godot makes the
## emulated mouse events for the buttons itself. It never calls a game command.
## It also finds buttons by what they say, takes pictures, keeps a list of
## findings and counts taps.
##
## Everything that waits is a coroutine: call it with await.

const POINTER: int = 0
## Frames a finger stays down for a tap. A phone tap is about 80 ms.
const TAP_FRAMES: int = 4

var tree: SceneTree
## Where the game lives. In a window it is the root. For a run without a window
## (headless, no pictures) the game is inside a SubViewport of the real size and
## touches are pushed into it, with the mouse twins Godot would make.
var wrap: SubViewport = null
var game_root: Node = null
var shot_dir: String = ""
var shot_count: int = 0
var taps: int = 0
var drags: int = 0
## Taps since the last reset_count(), for "how many taps did this take".
var counted: int = 0
var findings: Array[Dictionary] = []
## Buttons a tap could not reach because another control sat on them: key is
## the button's words, value is a line about the coverer. Filled by tap_button.
var covered_log: Dictionary = {}
## Where the pictures go, in the report: name of a finding's picture file.
var last_shot: String = ""
var _frame_log: bool = false


func _init(tree_in: SceneTree, shot_dir_in: String, wrap_in: SubViewport = null) -> void:
	tree = tree_in
	shot_dir = shot_dir_in
	wrap = wrap_in
	game_root = wrap_in if wrap_in != null else tree_in.root
	DirAccess.make_dir_recursive_absolute(shot_dir)


# Frames and time ---------------------------------------------------------------

func frames(count: int) -> void:
	for i: int in count:
		await tree.process_frame


func seconds(value: float) -> void:
	var until: int = Time.get_ticks_msec() + int(value * 1000.0)
	while Time.get_ticks_msec() < until:
		await tree.process_frame


## Waits until the callable gives true, or the time runs out. Returns the result.
func until(check: Callable, limit_s: float) -> bool:
	var stop: int = Time.get_ticks_msec() + int(limit_s * 1000.0)
	while Time.get_ticks_msec() < stop:
		if check.call():
			return true
		await tree.process_frame
	return bool(check.call())


# Touch --------------------------------------------------------------------------

## Logical screen position (what controls report) to window pixels.
func px(logical: Vector2) -> Vector2:
	if wrap != null:
		return logical
	return tree.root.get_final_transform() * logical


func visible_size() -> Vector2:
	if wrap != null:
		return Vector2(wrap.size)
	return tree.root.get_visible_rect().size


func _deliver(e: InputEvent) -> void:
	if wrap == null:
		Input.parse_input_event(e)
		return
	wrap.push_input(e, true)
	var touch: InputEventScreenTouch = e as InputEventScreenTouch
	if touch != null and touch.index == 0:
		var m: InputEventMouseButton = InputEventMouseButton.new()
		m.device = InputEvent.DEVICE_ID_EMULATION
		m.button_index = MOUSE_BUTTON_LEFT
		m.pressed = touch.pressed
		m.position = touch.position
		m.global_position = touch.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if touch.pressed else 0
		wrap.push_input(m, true)
	var drag: InputEventScreenDrag = e as InputEventScreenDrag
	if drag != null and drag.index == 0:
		var mm: InputEventMouseMotion = InputEventMouseMotion.new()
		mm.device = InputEvent.DEVICE_ID_EMULATION
		mm.position = drag.position
		mm.global_position = drag.position
		mm.relative = drag.relative
		mm.velocity = drag.velocity
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		wrap.push_input(mm, true)


func _touch(at_px: Vector2, pressed: bool, index: int = POINTER) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = index
	e.pressed = pressed
	e.position = at_px
	_deliver(e)


func _move(from_px: Vector2, to_px: Vector2, index: int = POINTER) -> void:
	var e: InputEventScreenDrag = InputEventScreenDrag.new()
	e.index = index
	e.position = to_px
	e.relative = to_px - from_px
	e.velocity = (to_px - from_px) * 60.0
	_deliver(e)


## One finger tap at a logical position.
func tap(at: Vector2) -> void:
	taps += 1
	counted += 1
	var p: Vector2 = px(at)
	_touch(p, true)
	await frames(TAP_FRAMES)
	_touch(p, false)
	await frames(3)


## A finger down for a time (the long press, hold to build).
func hold(at: Vector2, hold_s: float) -> void:
	taps += 1
	counted += 1
	var p: Vector2 = px(at)
	_touch(p, true)
	await seconds(hold_s)
	_touch(p, false)
	await frames(3)


## One finger down, then moves along the points, one step per frame, then up.
## A real finger gives about 60 moves a second, so a long drag gets many steps.
func drag(points: Array, steps_per_leg: int = 12, end_hold_frames: int = 3) -> void:
	drags += 1
	counted += 1
	if points.size() < 2:
		return
	var last: Vector2 = px(points[0])
	_touch(last, true)
	await frames(2)
	for i: int in range(1, points.size()):
		var target: Vector2 = px(points[i])
		var origin: Vector2 = last
		for s: int in range(1, steps_per_leg + 1):
			var here: Vector2 = origin.lerp(target, float(s) / float(steps_per_leg))
			_move(last, here)
			last = here
			await frames(1)
	await frames(end_hold_frames)
	_touch(last, false)
	await frames(3)


## Press and hold on a point, drag along the points, and lift. The first point is
## held still for hold_s before the finger moves (a long press that drags).
func drag_after_hold(points: Array, hold_s: float, steps_per_leg: int = 12) -> void:
	drags += 1
	counted += 1
	var last: Vector2 = px(points[0])
	_touch(last, true)
	await seconds(hold_s)
	for i: int in range(1, points.size()):
		var target: Vector2 = px(points[i])
		var origin: Vector2 = last
		for s: int in range(1, steps_per_leg + 1):
			var here: Vector2 = origin.lerp(target, float(s) / float(steps_per_leg))
			_move(last, here)
			last = here
			await frames(1)
	await frames(3)
	_touch(last, false)
	await frames(3)


## Two fingers: both start at the centre, one each side, and move apart or
## together along the line at the given angle. from_gap and to_gap are the
## distances between them in logical pixels.
func pinch(center: Vector2, from_gap: float, to_gap: float, angle_rad: float = 0.0, steps: int = 14) -> void:
	drags += 1
	counted += 1
	var dir: Vector2 = Vector2.RIGHT.rotated(angle_rad)
	var a: Vector2 = px(center - dir * from_gap * 0.5)
	var b: Vector2 = px(center + dir * from_gap * 0.5)
	_touch(a, true, 0)
	_touch(b, true, 1)
	await frames(3)
	for s: int in range(1, steps + 1):
		var gap: float = lerpf(from_gap, to_gap, float(s) / float(steps))
		var na: Vector2 = px(center - dir * gap * 0.5)
		var nb: Vector2 = px(center + dir * gap * 0.5)
		_move(a, na, 0)
		_move(b, nb, 1)
		a = na
		b = nb
		await frames(1)
	await frames(3)
	_touch(a, false, 0)
	_touch(b, false, 1)
	await frames(3)


## Two fingers that turn about the centre by this many degrees.
func twist(center: Vector2, gap: float, degrees: float, steps: int = 16) -> void:
	drags += 1
	counted += 1
	var a: Vector2 = px(center + Vector2(-gap * 0.5, 0.0))
	var b: Vector2 = px(center + Vector2(gap * 0.5, 0.0))
	_touch(a, true, 0)
	_touch(b, true, 1)
	await frames(3)
	for s: int in range(1, steps + 1):
		var ang: float = deg_to_rad(degrees) * float(s) / float(steps)
		var dir: Vector2 = Vector2.RIGHT.rotated(ang)
		var na: Vector2 = px(center - dir * gap * 0.5)
		var nb: Vector2 = px(center + dir * gap * 0.5)
		_move(a, na, 0)
		_move(b, nb, 1)
		a = na
		b = nb
		await frames(1)
	await frames(3)
	_touch(a, false, 0)
	_touch(b, false, 1)
	await frames(3)


func reset_count() -> void:
	counted = 0


# Finding controls ---------------------------------------------------------------

## Every node under the root, depth first.
func all_nodes(from: Node = null) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [from if from != null else game_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		var kids: Array[Node] = n.get_children()
		for i: int in range(kids.size() - 1, -1, -1):
			stack.append(kids[i])
	return out


func _on_screen(c: Control) -> bool:
	var rect: Rect2 = c.get_global_rect()
	var view: Rect2 = Rect2(Vector2.ZERO, visible_size())
	return rect.size.x > 1.0 and rect.size.y > 1.0 and view.encloses(rect.grow(-1.0))


## The visible UiButtons whose words, hint or icon match. Words match exactly
## (ignoring case) unless contains is true.
func buttons_like(text: String, contains: bool = false, from: Node = null) -> Array[UiButton]:
	var out: Array[UiButton] = []
	var want: String = text.to_lower()
	for n: Node in all_nodes(from):
		var b: UiButton = n as UiButton
		if b == null or not b.is_visible_in_tree():
			continue
		var names: PackedStringArray = PackedStringArray([b.label.to_lower(), b.tooltip_text.to_lower(), String(b.icon).to_lower()])
		for name_text: String in names:
			if name_text == "":
				continue
			if name_text == want or (contains and name_text.contains(want)):
				out.append(b)
				break
	return out


## The one button to press for these words: the visible ones that are inside the
## screen, the one drawn last (on top) if several.
func button(text: String, contains: bool = false, from: Node = null) -> UiButton:
	var found: Array[UiButton] = buttons_like(text, contains, from)
	var best: UiButton = null
	for b: UiButton in found:
		if _on_screen(b):
			best = b
	if best == null and not found.is_empty():
		best = found[found.size() - 1]
	return best


## Every visible control's words, for the log of "what is on the screen".
func words_on_screen() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for n: Node in all_nodes():
		var b: UiButton = n as UiButton
		if b != null and b.is_visible_in_tree() and _on_screen(b):
			var t: String = b.label if b.label != "" else ("[" + b.tooltip_text + "]" if b.tooltip_text != "" else "<" + String(b.icon) + ">")
			out.append(t)
	return out


## What gets a touch at this logical point: the top most visible control that
## stops the mouse, or null. CanvasLayers are drawn in order of their layer.
func control_at(point: Vector2) -> Control:
	var best: Control = null
	var best_key: int = -1
	var order: int = 0
	for n: Node in all_nodes():
		order += 1
		var c: Control = n as Control
		if c == null or not c.is_visible_in_tree() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		if not c.get_global_rect().has_point(point):
			continue
		if _clipped_at(c, point):
			continue
		var layer: int = 0
		var up: Node = c.get_parent()
		while up != null:
			var cl: CanvasLayer = up as CanvasLayer
			if cl != null:
				layer = cl.layer
				break
			up = up.get_parent()
		var key: int = (layer + 100) * 1000000 + order
		if key >= best_key:
			best_key = key
			best = c
	return best


## True when a scroll box or a clipping container above the control hides the
## point (a card scrolled under the chips draws and takes touches nowhere there).
func _clipped_at(c: Control, point: Vector2) -> bool:
	var up: Node = c.get_parent()
	while up != null:
		var box: Control = up as Control
		if box != null and (box is ScrollContainer or box.clip_contents):
			if not box.get_global_rect().has_point(point):
				return true
		up = up.get_parent()
	return false


## True when a tap in the middle of the button would reach it. Else the control
## that would get the tap.
func covered_by(b: Control) -> Control:
	var at: Vector2 = b.get_global_rect().get_center()
	var top: Control = control_at(at)
	if top == null or top == b or b.is_ancestor_of(top):
		return null
	return top


## A turn of the mouse wheel over a point. This PC has no touch screen, and
## Godot's scroll boxes only follow a dragging finger when one is present, so
## the wheel is the way a Windows player scrolls a list here. A finger drag that
## starts on a UiButton still scrolls (UiButton does it itself).
func wheel(at: Vector2, down: bool) -> void:
	var p: Vector2 = px(at)
	for pressed: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		e.pressed = pressed
		e.position = p
		e.global_position = p
		e.factor = 1.0
		_deliver(e)
	await frames(2)


## Scrolls the scroll box the control sits in with the wheel until the control's
## middle shows. Returns true when it shows (or there is no scroll box).
func scroll_into_view(c: Control) -> bool:
	var up: Node = c.get_parent()
	while up != null and not (up is ScrollContainer):
		up = up.get_parent()
	if up == null:
		return true
	var box: ScrollContainer = up as ScrollContainer
	for i: int in 260:
		var vis: Rect2 = box.get_global_rect().grow(-6.0)
		var mid: Vector2 = c.get_global_rect().get_center()
		if vis.has_point(mid):
			return true
		var down: bool = mid.y > vis.get_center().y
		if box.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
			down = mid.x > vis.get_center().x
		await wheel(vis.get_center(), down)
	return vis_has(box, c)


func vis_has(box: ScrollContainer, c: Control) -> bool:
	return box.get_global_rect().grow(-6.0).has_point(c.get_global_rect().get_center())


## Taps a button. Returns "" on success or why it did not tap.
func tap_button(b: UiButton) -> String:
	if b == null or not is_instance_valid(b):
		return "no such button"
	if not b.is_visible_in_tree():
		return "button is hidden"
	if not await scroll_into_view(b):
		return "could not scroll the button into view"
	var cover: Control = covered_by(b)
	var why: String = ""
	if cover != null:
		var who: String = _describe(cover)
		var up: Node = cover
		while up != null:
			if up is CanvasLayer and up.get_script() != null and String((up.get_script() as Script).get_global_name()) == "UiTutorial":
				who = "the tutorial card"
				break
			up = up.get_parent()
		var key: String = b.label if b.label != "" else (b.tooltip_text if b.tooltip_text != "" else String(b.icon))
		var words: PackedStringArray = PackedStringArray()
		var holder: Node = cover
		for i: int in 6:
			if holder.get_parent() == null or holder.get_parent() is Viewport:
				break
			holder = holder.get_parent()
		for n: Node in all_nodes(holder):
			var l: Label = n as Label
			if l != null and l.is_visible_in_tree() and cover.get_global_rect().intersects(l.get_global_rect()) and words.size() < 5:
				words.append(l.text)
		covered_log[key] = "%s covers it at %s, the button is at %s. Words there: %s. Script: %s" % [who, cover.get_global_rect(), b.get_global_rect(), " | ".join(words), String((holder.get_script() as Script).get_global_name()) if holder.get_script() != null else holder.get_class()]
		why = "covered by %s at %s, the button is at %s" % [_describe(cover), cover.get_global_rect(), b.get_global_rect()]
	await tap(b.get_global_rect().get_center())
	return why


func _describe(c: Control) -> String:
	var kind: String = c.get_class()
	var script: Script = c.get_script() as Script
	if script != null and script.get_global_name() != &"":
		kind = String(script.get_global_name())
	var extra: String = ""
	var b: UiButton = c as UiButton
	if b != null:
		extra = " '%s'" % b.label
	return "%s%s (%s)" % [kind, extra, c.name]


## Taps the button with these words. Returns "" or the reason it could not.
func tap_text(text: String, contains: bool = false, from: Node = null) -> String:
	var b: UiButton = button(text, contains, from)
	if b == null:
		return "no button says '%s'" % text
	return await tap_button(b)


# Pictures and findings ------------------------------------------------------------

## Saves what the window shows. Returns the file name (without folder).
func shot(name_text: String) -> String:
	shot_count += 1
	await frames(2)
	if DisplayServer.get_name() == "headless":
		return ""
	var image: Image = tree.root.get_texture().get_image()
	var file: String = "%02d_%s.jpg" % [shot_count, name_text.to_lower().replace(" ", "_").replace("/", "_")]
	image.save_jpg(shot_dir.path_join(file), 0.82)
	last_shot = file
	return file


## Records a finding and prints it. severity is Critical, High, Medium or Low.
func finding(severity: String, owner: String, title: String, detail: String, shot_file: String = "") -> void:
	var item: Dictionary = {"severity": severity, "owner": owner, "title": title, "detail": detail, "shot": shot_file}
	findings.append(item)
	print("FINDING|%s|%s|%s|%s|%s" % [severity, owner, title, detail.replace("\n", " "), shot_file])


func note(text: String) -> void:
	print("FH| " + text)


## The visible Label (or RichTextLabel) with these words, on the screen. Cards
## and rows have their words in labels and take the tap through them.
func label_like(text: String, contains: bool = false, from: Node = null) -> Control:
	var want: String = text.to_lower()
	var best: Control = null
	for n: Node in all_nodes(from):
		var c: Control = n as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var words: String = ""
		if c is Label:
			words = (c as Label).text
		elif c is RichTextLabel:
			words = (c as RichTextLabel).get_parsed_text()
		if words == "":
			continue
		var low: String = words.to_lower()
		if low == want or (contains and low.contains(want)):
			if _on_screen(c):
				best = c
	return best


## Taps the words of a label. Returns "" or why not.
func tap_words(text: String, contains: bool = false, from: Node = null) -> String:
	var l: Control = label_like(text, contains, from)
	if l == null:
		return "no words '%s' on the screen" % text
	await tap(l.get_global_rect().get_center())
	return ""


## The main button on the card that carries this name: climbs from the name's
## label until a parent holds a button, then takes the first button whose words
## start with one of the given words (any button if the list is empty).
func card_button(title: String, starts: PackedStringArray = PackedStringArray()) -> UiButton:
	var l: Control = label_like(title)
	if l == null:
		l = label_like(title, true)
	if l == null:
		return null
	var up: Node = l.get_parent()
	for i: int in 8:
		if up == null:
			break
		for n: Node in all_nodes(up):
			var b: UiButton = n as UiButton
			if b == null or not b.is_visible_in_tree():
				continue
			if starts.is_empty():
				return b
			for word: String in starts:
				if b.label.begins_with(word):
					return b
		up = up.get_parent()
	return null


## Every visible label's words on the screen, top to bottom.
func all_label_texts() -> PackedStringArray:
	var items: Array[Dictionary] = []
	for n: Node in all_nodes():
		var l: Label = n as Label
		if l == null or not l.is_visible_in_tree() or l.text == "" or not _on_screen(l):
			continue
		var r: Rect2 = l.get_global_rect()
		items.append({"y": r.position.y, "x": r.position.x, "t": l.text})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if absf(float(a["y"]) - float(b["y"])) > 8.0:
			return float(a["y"]) < float(b["y"])
		return float(a["x"]) < float(b["x"]))
	var out: PackedStringArray = PackedStringArray()
	for it: Dictionary in items:
		out.append(str(it["t"]))
	return out


## The visible button that has only this icon and no words (like the X that
## closes a panel). The one drawn last wins.
func icon_button(icon_name: String) -> UiButton:
	var best: UiButton = null
	for n: Node in all_nodes():
		var b: UiButton = n as UiButton
		if b != null and b.is_visible_in_tree() and b.label == "" and String(b.icon) == icon_name and _on_screen(b):
			best = b
	return best


## Two fingers side by side moving together by delta (a camera pan, the way the
## game asks for it while a tool is in hand). gap is the space between them.
func pan2(center: Vector2, delta: Vector2, gap: float = 140.0, steps: int = 14) -> void:
	drags += 1
	counted += 1
	var side: Vector2 = Vector2(0.0, gap * 0.5)
	var a: Vector2 = px(center - side)
	var b: Vector2 = px(center + side)
	_touch(a, true, 0)
	_touch(b, true, 1)
	await frames(3)
	for s: int in range(1, steps + 1):
		var shift: Vector2 = delta * float(s) / float(steps)
		var na: Vector2 = px(center - side + shift)
		var nb: Vector2 = px(center + side + shift)
		_move(a, na, 0)
		_move(b, nb, 1)
		a = na
		b = nb
		await frames(1)
	await frames(3)
	_touch(a, false, 0)
	_touch(b, false, 1)
	await frames(4)


## Types text into the control that has the focus, one key at a time (the sheet
## fills in and selects the old name, so typing replaces it).
func type_text(words: String) -> void:
	for i: int in words.length():
		var code: int = words.unicode_at(i)
		for pressed: bool in [true, false]:
			var e: InputEventKey = InputEventKey.new()
			e.pressed = pressed
			e.unicode = code if pressed else 0
			e.keycode = (code - 32) as Key if code >= 97 and code <= 122 else code as Key
			e.physical_keycode = e.keycode
			_deliver(e)
		await frames(1)
	await frames(2)
