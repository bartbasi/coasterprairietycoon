# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Only design cards on screen ask for their 3D picture: twenty cards in a
## scrolling list, the first few on screen. After a scroll to the end, the
## last ones ask and the first ones stop asking. Runs headless (the asks are
## counted before the drawing, which a headless run skips); exit code 0 when
## it holds:
##     bash scripts/cpu.sh 120 --path . -s res://tests/render/design_pictures_view.gd

var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var ids: Array = lib.designs.keys()
	ids.sort()
	root.size = Vector2i(800, 600)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size = Vector2(800, 600)
	root.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	scroll.add_child(list)
	var cards: Array[UiDesignPicture] = []
	for i: int in 20:
		var card: UiDesignPicture = UiDesignPicture.new(lib.designs[ids[i]], 160.0, 110.0)
		list.add_child(card)
		cards.append(card)
	await _frames(5)
	var first: Array[int] = _asking(cards)
	_check(not first.is_empty() and first.size() < cards.size(), "some cards ask, not all: %s" % [first])
	_check(first.has(0) and not first.has(19), "the first card asks, the last does not: %s" % [first])
	# Scrolled to the end: the last cards ask, the first ones no longer do.
	scroll.scroll_vertical = 100000
	await _frames(3)
	var mark: int = Engine.get_process_frames()
	await _frames(3)
	var now: Array[int] = []
	for i: int in cards.size():
		if int(UiThumbs.last_asked.get(UiThumbs.design_key(cards[i].design), -1)) > mark:
			now.append(i)
	_check(now.has(19) and not now.has(0), "after the scroll the last card asks and the first does not: %s" % [now])
	print("VIEW %s: %d failures" % ["passed" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)


## Cards that asked so far.
func _asking(cards: Array[UiDesignPicture]) -> Array[int]:
	var out: Array[int] = []
	for i: int in cards.size():
		if UiThumbs.last_asked.has(UiThumbs.design_key(cards[i].design)):
			out.append(i)
	return out


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("VIEW FAIL ", what)


func _frames(n: int) -> void:
	for f: int in n:
		await process_frame
