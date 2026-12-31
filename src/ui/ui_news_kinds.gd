# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiNewsKinds
extends RefCounted
## The kinds of news a player can mute in Settings (DESIGN 21.3). Objective
## and crash news are not here: they are never muted. Each kind lists the
## simulation events it covers.

const KINDS: Array[Dictionary] = [
	{"id": "breakdowns", "label": "Breakdowns", "events": ["ride.broke"]},
	{"id": "tests", "label": "Test results", "events": ["ride.test_passed", "ride.test_failed"]},
	{"id": "cut_off", "label": "Rides cut off", "events": ["ride.cut_off"]},
	{"id": "fireworks", "label": "Fireworks", "events": ["fireworks.started", "fireworks.cancelled"]},
	{"id": "vip", "label": "VIP visits", "events": ["vip.announced", "vip.arrived", "vip.cancelled", "vip.left"]},
	{"id": "research", "label": "Research", "events": ["park.research_done"]},
	{"id": "awards", "label": "Awards and warnings", "events": ["park.award"]},
	{"id": "milestones", "label": "Milestones", "events": ["scenario.milestone"]},
	{"id": "cash", "label": "Cash below zero", "events": ["finance.cash_negative"]},
	{"id": "months", "label": "Month ends", "events": ["finance.month_closed"]},
]


## The ids of every kind that can be muted.
static func ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for kind: Dictionary in KINDS:
		out.append(str(kind["id"]))
	return out


## The kind id an event belongs to, or "" for an event that is never muted.
static func kind_of(event_kind: String) -> String:
	for kind: Dictionary in KINDS:
		if (kind["events"] as Array).has(event_kind):
			return str(kind["id"])
	return ""


## True when the player muted the kind this event belongs to.
static func is_muted(event_kind: String, muted: PackedStringArray = UiSettings.muted_news) -> bool:
	var id: String = kind_of(event_kind)
	return not id.is_empty() and muted.has(id)
