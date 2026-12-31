# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEditorWords
extends RefCounted
## The scenario editor's plain words: the five steps, what the rules mean,
## and the goal kinds. Kept in one place so the screens stay short.

const STEPS: PackedStringArray = ["Map", "Park", "Content", "Rules", "Name"]
## What each step is about, one line.
const STEP_HELP: PackedStringArray = [
	"Shape the land, mark who owns it, and lay the road to the entrance.",
	"Build rides, stalls, paths and scenery the park starts with. It is free.",
	"Choose what the player can build: now, by research, or not at all.",
	"Money, guests and the goal.",
	"Name it, test it, save it.",
]

const ADMISSION_NAMES: Dictionary[String, String] = {"rides": "Pay per ride", "entrance": "Pay at the gate", "both": "Both"}
const CLIMATE_NAMES: Dictionary[String, String] = {"": "No weather", "temperate": "Temperate", "warm_coast": "Warm coast", "highland": "Highland", "dry_heat": "Dry heat"}
## The yes or no rules: key, name, what it does.
const TOGGLES: Array[Array] = [
	["live_rating", "Park rating follows the park", "The rating changes as the park does, and yearly awards are given."],
	["night", "Night rules", "Fewer guests arrive at night, and unlit paths upset them."],
	["gardens", "Gardens need care", "Flower beds dry out and grass grows unless handymen tend them."],
	["vandalism", "Unhappy guests break things", "Security guards can be hired."],
	["groups", "Guests come in groups", "Families, couples and friends stay together."],
	["underground", "Underground building", "Paths and track can go into the ground."],
	["no_loss", "The park can't be lost", "Only winning ends it."],
]
## Goal kinds: id, name, one line.
const GOALS: Array[Array] = [
	["", "No goal", "A free park. It never ends."],
	["guests", "Guests", "Have this many guests in the park."],
	["park_value", "Park value", "Reach this park value."],
	["ride_income", "Ride income", "Earn this much from rides in a month."],
	["coasters", "Coasters", "Own this many coasters."],
	["repay_loan", "Repay the loan", "Pay the whole loan back."],
	["rescue", "Rescue", "Turn a failing park around."],
]
## Deadlines in months, 0 for none.
const DEADLINES: PackedInt32Array = [0, 6, 12, 18, 24, 36, 48, 60]


static func step_name(step: int) -> String:
	return STEPS[clampi(step - 1, 0, STEPS.size() - 1)]


## The goal in one plain sentence, for the Rules page.
static func goal_sentence(o: Dictionary) -> String:
	if o.is_empty():
		return "No goal. The park never ends."
	var kind: String = str(o.get("kind", ""))
	var text: String = ""
	match kind:
		"guests":
			text = "Have %s guests in the park" % UiKit.number(int(o.get("target", 0)))
			if int(o.get("rating", 0)) > 0:
				text += " with a rating of %s" % UiKit.rating(int(o.get("rating", 0)))
		"park_value":
			text = "Reach a park value of %s" % UiKit.money_whole(int(o.get("target", 0)))
		"ride_income":
			text = "Earn %s a month from rides for %d months" % [UiKit.money_whole(int(o.get("target", 0))), int(o.get("months", 1))]
		"coasters":
			text = "Own %d coasters" % int(o.get("target", 0))
		"repay_loan":
			text = "Repay the whole loan"
		"rescue":
			text = "Get the rating to %s with %s guests and keep it for %d months" % [UiKit.rating(int(o.get("rating", 0))), UiKit.number(int(o.get("guests", 0))), int(o.get("months", 1))]
	var deadline: int = int(o.get("deadline_months", 0))
	if deadline > 0:
		text += ", within %d months" % deadline
	return text + "."


## A goal of this kind with sensible numbers, for the kind chip.
static func starter_goal(kind: String) -> Dictionary:
	match kind:
		"guests":
			return {"kind": "guests", "target": 300}
		"park_value":
			return {"kind": "park_value", "target": 5000000}
		"ride_income":
			return {"kind": "ride_income", "target": 200000, "months": 2}
		"coasters":
			return {"kind": "coasters", "target": 2}
		"repay_loan":
			return {"kind": "repay_loan"}
		"rescue":
			return {"kind": "rescue", "rating": 500, "guests": 300, "months": 3}
	return {}


## A milestone kind the editor offers: id, name, the target's name and range.
const MILESTONES: Array[Array] = [
	["guests", "Guests", 50, 2000, 50],
	["park_value", "Park value", 100000, 100000000, 100000],
	["open_rides", "Rides open", 1, 100, 1],
	["rating", "Park rating", 100, 1000, 50],
]


static func milestone_sentence(m: Dictionary) -> String:
	var kind: String = str(m.get("kind", ""))
	var target: int = int(m.get("target", 0))
	match kind:
		"guests":
			return "%s guests in the park" % UiKit.number(target)
		"park_value":
			return "A park value of %s" % UiKit.money_whole(target)
		"open_rides":
			return "%d rides open" % target
		"rating":
			return "A park rating of %s" % UiKit.rating(target)
	return kind.capitalize().replace("_", " ")
