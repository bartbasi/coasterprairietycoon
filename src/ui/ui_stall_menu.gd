# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiStallMenu
extends VBoxContainer
## The "Extras" tab of a stall panel: the recipe (FEATURES F9), the second
## counter (F8), the stall's tune (F3) and today's special (F22). Each part shows by its own month
## (UiFeatureGate). A stall with nothing to show yet gets no tab. The cards
## reuse the look of the ride's Program and Music cards (UiRideStyle).

const SPECIAL_WORDS: String = "Sells at 80 percent of the fair price, and guests come further for it. Only one stall in the park can be the special, and it can change once a day. The game sets the price while it lasts. A price you set meanwhile comes back afterwards."
const COUNTER_WORDS: String = "Serves two guests at once. The line may hold 10 guests instead of 6. The stall costs half as much again to run, and the second counter is bought once."

var style: UiRideStyle
var counter_button: UiButton
var counter_note: Label
var special_button: UiButton
var special_note: Label
## Under the special button: why it is grey, when it is.
var special_why: Label
var _panel: UiInfoPanel
var _stall: Stall
var _wait: float = 0.0


## Adds the tab and returns it, or returns null when nothing shows yet.
static func attach(panel: UiInfoPanel) -> UiStallMenu:
	if panel == null or panel.park == null:
		return null
	var stall: Stall = panel.park.stalls.stall(panel.object_id)
	if stall == null:
		return null
	var menu: UiStallMenu = UiStallMenu.new(panel, stall)
	if menu.style == null and menu.counter_button == null and menu.special_button == null:
		menu.free()
		return null
	var page: VBoxContainer = panel.add_tab("Extras")
	page.add_child(menu)
	return menu


func _init(panel: UiInfoPanel = null, stall: Stall = null) -> void:
	_panel = panel
	_stall = stall
	add_theme_constant_override(&"separation", roundi(UiScale.dp(8.0)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if panel == null or stall == null or panel.park == null or stall.def == null:
		return
	var sender: Callable = func(key: String, value: Variant) -> bool:
		if key == "recipe":
			return panel.run(RideArea.stall_recipe(panel.object_id, str(value)))
		return panel.run(RideArea.stall_music(panel.object_id, int(value)))
	var made: UiRideStyle = UiRideStyle.new(stall, null, sender, panel.park)
	if made.sections.is_empty():
		made.free()
	else:
		style = made
		add_child(style)
	if StallStore.takes_second_counter(stall.def) and UiFeatureGate.shows(panel.park, "second_counter"):
		add_child(UiKit.label("Second counter", 14.0, UiPal.SOFT))
		add_child(UiKit.label(COUNTER_WORDS, 13.0, UiPal.SOFT))
		counter_note = UiKit.label("", 13.0, UiPal.INK, true)
		add_child(counter_note)
		counter_button = UiKit.button("", UiButton.Look.PRIMARY, &"", 160.0, 48.0)
		counter_button.fit_text = false
		counter_button.pressed.connect(open_counter)
		UiRideExtras.set_wrapped(counter_button, "Open a second counter for %s" % UiKit.money_whole(StallStore.counter_price(stall.def)))
		add_child(counter_button)
	if StallStore.can_be_special(stall) and UiFeatureGate.shows(panel.park, "special"):
		add_child(UiKit.label("Today's special", 14.0, UiPal.SOFT))
		add_child(UiKit.label(SPECIAL_WORDS, 13.0, UiPal.SOFT))
		special_note = UiKit.label("", 13.0, UiPal.INK, true)
		special_note.visible = false
		add_child(special_note)
		special_button = UiKit.button("", UiButton.Look.PRIMARY, &"", 160.0, 48.0)
		UiRideExtras.set_wrapped(special_button, "Make it today's special")
		special_button.fit_text = false
		special_button.pressed.connect(toggle_special)
		add_child(special_button)
		special_why = UiKit.label("", 13.0, UiPal.INK, true)
		special_why.name = &"SpecialWhy"
		special_why.visible = false
		add_child(special_why)
	set_process(true)
	refresh()


## Makes this stall today's special, or ends the special when it is one. The
## panel says in words when the park refuses.
func toggle_special() -> void:
	if _panel == null or _stall == null or _panel.park == null:
		return
	var special: bool = _panel.park.stalls.is_special(_stall)
	_panel.run(ParkArea.stall_special(0 if special else _stall.id))
	refresh()


## Buys the second counter. The panel says in words when the park refuses.
func open_counter() -> void:
	if _panel == null or _stall == null:
		return
	_panel.run(RideArea.stall_counter(_stall.id))
	refresh()


func refresh() -> void:
	if _panel == null or _stall == null or _panel.park == null:
		return
	_refresh_special()
	if counter_button == null:
		return
	var park: Park = _panel.park
	if _stall.counters >= 2:
		counter_note.text = "This stall has two counters."
		counter_note.visible = true
		UiRideExtras.set_wrapped(counter_button, "Two counters")
		counter_button.look = UiButton.Look.NORMAL
		counter_button.tick = true
		counter_button.active = true
		counter_button.disabled = false
		counter_button.reason = ""
		return
	counter_note.text = ""
	counter_note.visible = false
	counter_button.active = false
	counter_button.look = UiButton.Look.PRIMARY
	UiRideExtras.set_wrapped(counter_button, "Open a second counter for %s" % UiKit.money_whole(StallStore.counter_price(_stall.def)))
	var check: CommandResult = park.check(RideArea.stall_counter(_stall.id))
	counter_button.disabled = not check.ok
	counter_button.reason = UiText.result(park, check) if not check.ok else ""


func _refresh_special() -> void:
	if special_button == null:
		return
	var park: Park = _panel.park
	var special: bool = park.stalls.is_special(_stall)
	special_note.visible = special
	if special:
		special_note.text = "Today's special. It sells at %s now." % UiKit.price(_stall.price)
		UiRideExtras.set_wrapped(special_button, "End the special")
		special_button.look = UiButton.Look.NORMAL
	else:
		UiRideExtras.set_wrapped(special_button, "Make it today's special")
		special_button.look = UiButton.Look.PRIMARY
	var check: CommandResult = park.check(ParkArea.stall_special(0 if special else _stall.id))
	special_button.disabled = not check.ok
	special_button.reason = UiText.result(park, check) if not check.ok else ""
	# A grey button says why on its own line, not only in a tap hint.
	special_why.text = special_button.reason
	special_why.visible = not special_button.reason.is_empty()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_wait += delta
	if _wait >= 0.5:
		_wait = 0.0
		refresh()
