# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SimClock
extends RefCounted
## Counts ticks and derives the calendar (DESIGN 6.2).

const TICKS_PER_SECOND: int = 20
const TICKS_PER_DAY: int = 1200
const DAYS_PER_MONTH: int = 8
const MONTHS_PER_YEAR: int = 12
const TICKS_PER_MONTH: int = TICKS_PER_DAY * DAYS_PER_MONTH

var tick: int = 0
## 0 is January. Year 1 starts in this month.
var start_month: int = 2


func is_second() -> bool:
	return tick % TICKS_PER_SECOND == 0


## True on the last tick of a day, month or year.
func ends_day() -> bool:
	return (tick + 1) % TICKS_PER_DAY == 0


func ends_month() -> bool:
	return (tick + 1) % TICKS_PER_MONTH == 0


func ends_year() -> bool:
	return ends_month() and month() == MONTHS_PER_YEAR - 1


## Whole months since the park began.
func month_count() -> int:
	@warning_ignore("integer_division")
	return tick / TICKS_PER_MONTH


## 1 to 8.
func day() -> int:
	@warning_ignore("integer_division")
	return (tick / TICKS_PER_DAY) % DAYS_PER_MONTH + 1


## 0 to 11.
func month() -> int:
	return (start_month + month_count()) % MONTHS_PER_YEAR


## 1 and up.
func year() -> int:
	@warning_ignore("integer_division")
	return (start_month + month_count()) / MONTHS_PER_YEAR + 1


## Whole days since the park began.
func day_count() -> int:
	@warning_ignore("integer_division")
	return tick / TICKS_PER_DAY


func to_dict() -> Dictionary:
	return {"tick": tick, "start_month": start_month}


## Far ceiling: about 3,000 game years of ticks.
func from_dict(data: Dictionary) -> bool:
	if not (CommandInput.has_int(data, "tick", 0, 1 << 40) and CommandInput.has_int(data, "start_month", 0, MONTHS_PER_YEAR - 1)):
		return false
	tick = int(data["tick"])
	start_month = int(data["start_month"])
	return true
