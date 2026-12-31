# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiConfirm
extends UiModal
## A question with two answers. `accepted` fires on the first button only.

signal accepted

var accept_button: UiButton
var cancel_button: UiButton
## The words of the question, so a card that waits for an answer can change them in place.
var message_label: Label


var _title: String
var _message: String
var _accept_text: String
var _cancel_text: String
var _danger: bool
var _built_k: float = 1.0


func _init(title_text: String = "", message: String = "", accept_text: String = "OK", cancel_text: String = "Cancel", danger: bool = false) -> void:
	super(440.0)
	# Its buttons never sit on the fold's crease (UX 2.6).
	avoid_hinge = true
	_title = title_text
	_message = message
	_accept_text = accept_text
	_cancel_text = cancel_text
	_danger = danger
	_build()


## The window changed shape while the question was up: every length in it is from
## the old scale, so the title, words and row are made again. The two buttons are
## the same objects, only refitted, because other code listens to their presses
## (cancel_button.pressed).
func relayout() -> void:
	if is_equal_approx(_built_k, UiScale.k):
		return
	# The outer panel keeps its padding and corner radius in pixels of the old scale.
	UiRescale.again_one(self, card)
	for child: Node in body.get_children():
		for node: Node in child.get_children():
			if node == cancel_button or node == accept_button:
				child.remove_child(node)
		body.remove_child(child)
		child.queue_free()
	_build()
	if is_inside_tree():
		_fit()
		_settle()


func _build() -> void:
	_built_k = UiScale.k
	var title_text: String = _title
	var message: String = _message
	var accept_text: String = _accept_text
	var cancel_text: String = _cancel_text
	var danger: bool = _danger
	add_title(title_text, false)
	message_label = UiKit.label(message)
	body.add_child(message_label)
	var row: HBoxContainer = UiKit.hbox(8.0)
	var min_size: Vector2 = Vector2(UiScale.dp(120.0), UiScale.dp(56.0))
	if cancel_button == null:
		cancel_button = UiKit.button(cancel_text, UiButton.Look.NORMAL, &"", 120.0, 56.0)
		cancel_button.pressed.connect(close)
		accept_button = UiKit.button(accept_text, UiButton.Look.DANGER if danger else UiButton.Look.PRIMARY, &"", 120.0, 56.0)
		accept_button.font_sp = 16.0
		accept_button.pressed.connect(_accept)
	cancel_button.custom_minimum_size = min_size
	accept_button.custom_minimum_size = min_size
	row.add_child(cancel_button)
	row.add_child(accept_button)
	row.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(row)


## New words for the same card: the question and the two buttons change where they are.
## The buttons stay the same objects (their presses are listened to), and the card
## is fitted again only when the words need another size.
func set_words(message: String, accept_text: String, cancel_text: String) -> void:
	_message = message
	_accept_text = accept_text
	_cancel_text = cancel_text
	message_label.text = message
	accept_button.label = accept_text
	cancel_button.label = cancel_text
	if is_inside_tree():
		_settle()


func _accept() -> void:
	accepted.emit()
	close()
