# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiNewsWords
extends RefCounted
## The words of the news lines (docs/design/VOICE.md, section 3). A line with
## several wordings shows one of them, chosen by the tick of the event divided
## by 60, so the same news an hour apart reads differently. No random number is
## drawn and nothing here touches the simulation.

const BROKE: PackedStringArray = ["{ride} broke down.", "{ride} has stopped with a fault.", "{ride} is out of action for now."]
const OPENED: PackedStringArray = ["{ride} is open.", "{ride} is open for riders.", "The gates of {ride} are open."]
const TEST_PASSED: PackedStringArray = ["{ride} passed its test.", "{ride} came through its test."]
const RESEARCH: PackedStringArray = ["Research done: {name}.", "New to build: {name}.", "The research team finished {name}."]


## Which wording the tick picks, 0 for the first.
static func pick(count: int, tick: int) -> int:
	return (tick / 60) % maxi(1, count)


static func _fill(table: PackedStringArray, tick: int, key: String, value: String) -> String:
	return table[pick(table.size(), tick)].replace(key, value)


static func broke(ride_name: String, tick: int) -> String:
	return _fill(BROKE, tick, "{ride}", ride_name)


static func opened(ride_name: String, tick: int) -> String:
	return _fill(OPENED, tick, "{ride}", ride_name)


static func test_passed(ride_name: String, tick: int) -> String:
	return _fill(TEST_PASSED, tick, "{ride}", ride_name)


## The tap on this line opens the ride panel, which names the reason.
static func test_failed(ride_name: String) -> String:
	return "%s failed its test. Tap to see why." % ride_name


static func research_done(item_name: String, tick: int) -> String:
	return _fill(RESEARCH, tick, "{name}", item_name)


## "Award: Tidy Paths. The paths stayed very clean all year." The rule is the
## one the simulation sent, and is left out when it sent none.
static func award(kind: String, award_name: String, rule: String) -> String:
	var prefix: String = "Warning" if kind == "warning" else "Award"
	var line: String = "%s: %s." % [prefix, award_name]
	if rule != "":
		line += " " + rule
	return line


## month: 0 to 11, the month that just closed. profit is in cents.
static func month_closed(month: int, profit: int) -> String:
	var name: String = UiKit.MONTHS_LONG[clampi(month, 0, 11)]
	if profit < 0:
		return "%s closed with a loss of %s." % [name, UiKit.money(-profit)]
	return "%s closed with a profit of %s." % [name, UiKit.money(profit)]
