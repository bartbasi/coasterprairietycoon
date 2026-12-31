# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRecordsPage
extends UiLiveBox
## The park's records (FEATURES F7), a card for each kind in the order of
## ParkRecords.KINDS: the value in words, the ride that holds it, and the month
## it was set. A ride that has been demolished says "(gone)". A kind with no
## record says "No record yet." Read only.


func signature() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for e: Dictionary in park.records.entries:
		parts.append("%s:%d:%d:%s" % [str(e["kind"]), int(e["value"]), int(e["ride"]), "gone" if ParkRecords.is_gone(park, e) else "here"])
	return "|".join(parts)


func build() -> void:
	add_child(UiKit.label("Records of this park. A record stays when its ride goes.", 13.0, UiPal.SOFT))
	for i: int in ParkRecords.KINDS.size():
		var kind: String = ParkRecords.KINDS[i]
		var e: Dictionary = park.records.entry(kind)
		var card: PanelContainer = UiKit.card(UiPal.PAPER, 10.0, UiPal.EDGE, 14.0, false)
		var column: VBoxContainer = UiKit.vbox(2.0)
		card.add_child(column)
		column.add_child(UiKit.label(ParkRecords.NAMES[i], 15.0, UiPal.INK, true))
		if e.is_empty():
			column.add_child(UiKit.label("No record yet.", 14.0, UiPal.SOFT))
		else:
			column.add_child(UiKit.label(ParkRecords.value_text(kind, int(e["value"])), 16.0, UiPal.INK, true))
			column.add_child(UiKit.label(holder_line(e, ParkRecords.is_gone(park, e)), 13.0, UiPal.SOFT))
		add_child(card)


## "Held by Comet Run. Set in month 3." or "Held by Comet Run (gone)."
static func holder_line(e: Dictionary, gone: bool) -> String:
	var line: String = "Held by %s" % str(e.get("name", ""))
	line += " (gone)." if gone else "."
	return "%s Set in month %d." % [line, int(e.get("month", 0)) + 1]
