# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiOpening
extends RefCounted
## "Opening..." for work that takes a moment, such as opening a big scenario
## or starting a test play. The words are drawn for at least two frames before
## the work runs, so a slow phone shows something instead of freezing.

const FRAMES: int = 2

## True while a veil is up. The shell ignores Back and Esc then, so a screen
## cannot be left in the two frames before the work runs.
static var busy: bool = false


## Shows the veil on host, waits FRAMES frames, runs work, removes the veil.
## Outside the scene tree there is nothing to draw, so work just runs.
static func run(host: Node, work: Callable) -> void:
	if host == null or not host.is_inside_tree():
		work.call()
		return
	var veil: Control = make()
	host.add_child(veil)
	busy = true
	for i: int in FRAMES:
		await host.get_tree().process_frame
	busy = false
	if is_instance_valid(host):
		work.call()
	if is_instance_valid(veil):
		veil.queue_free()


static func make() -> Control:
	var veil: Control = Control.new()
	veil.name = "Opening"
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(UiPal.PAPER_DIM.r, UiPal.PAPER_DIM.g, UiPal.PAPER_DIM.b, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(dim)
	var words: Label = UiKit.title("Opening...")
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(words)
	return veil
