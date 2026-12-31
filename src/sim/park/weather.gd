# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Weather
extends RefCounted
## Daily weather and temperature by climate and season (DESIGN 16.1 to 16.5).
##
## A park with no climate keeps the Phase 2 rule: every day is partly cloudy
## at 20 C and the season factor is 1.0. Such a park draws no random number
## here, so parks made before weather play on exactly as they did.
##
## The next day's weather is drawn one day ahead, so the forecast can show it
## in the last 300 ticks of a day. At each end of day "next" becomes today and
## a new "next" is drawn. Draws use the WEATHER stream only.
##
## Factors are ints in thousandths (DESIGN 7.4).

@warning_ignore_start("integer_division")

enum Kind { SUNNY, PARTLY_CLOUDY, OVERCAST, LIGHT_RAIN, HEAVY_RAIN, STORM }

const KIND_IDS: PackedStringArray = ["sunny", "partly_cloudy", "overcast", "light_rain", "heavy_rain", "storm"]
const KIND_NAMES: PackedStringArray = ["Sunny", "Partly cloudy", "Overcast", "Light rain", "Heavy rain", "Storm"]
## Rain or storm at 0 C or less shows as snow and acts like rain (16.3).
const SNOW_NAMES: PackedStringArray = ["", "", "", "Light snow", "Heavy snow", "Snowstorm"]
const CLIMATES: PackedStringArray = ["temperate", "warm_coast", "highland", "dry_heat"]
const CLIMATE_NAMES: PackedStringArray = ["Temperate", "Warm coast", "Highland", "Dry heat"]
## Monthly mean temperature in C, January first, 12 per climate (16.1).
## Flat packed arrays: in 4.7.2 a const Array of packed arrays reads back
## wrong values, so tables here are never nested.
const MEANS: PackedInt32Array = [
	2, 4, 8, 12, 16, 20, 23, 23, 18, 13, 7, 3,
	12, 13, 15, 17, 20, 23, 26, 27, 25, 21, 16, 13,
	-4, -2, 2, 6, 10, 14, 17, 16, 12, 7, 1, -3,
	14, 17, 21, 25, 30, 35, 38, 37, 33, 27, 20, 15,
]
## Percent chance of each kind, 6 per row in Kind order, row climate * 4 +
## season (winter, spring, summer, autumn) (16.3).
const CHANCES: PackedInt32Array = [
	15, 25, 30, 18, 9, 3, 30, 30, 18, 14, 6, 2, 45, 28, 10, 9, 4, 4, 25, 28, 22, 15, 8, 2,
	35, 30, 15, 12, 6, 2, 50, 28, 10, 8, 3, 1, 60, 25, 6, 4, 2, 3, 45, 28, 12, 9, 4, 2,
	10, 20, 35, 20, 12, 3, 22, 28, 22, 16, 9, 3, 35, 30, 14, 12, 5, 4, 18, 25, 27, 18, 10, 2,
	55, 25, 10, 7, 2, 1, 65, 22, 7, 4, 1, 1, 75, 18, 4, 1, 0, 2, 65, 22, 7, 4, 1, 1,
]
## Temperature change by kind (16.3).
const ADJUST: PackedInt32Array = [2, 0, -1, -2, -3, -3]
## f_weather by kind, thousandths (16.4).
const F_WEATHER: PackedInt32Array = [1000, 1000, 900, 600, 350, 200]
## The forecast shows in the last 300 ticks of a day (16.3).
const FORECAST_TICKS: int = 300
## The Phase 2 day.
const PLAIN_TEMPERATURE: int = 20
## Far ceiling on a saved temperature.
const TEMP_LIMIT: int = 80

## "" for no weather (Phase 2), else one of CLIMATES.
var climate: String = ""
var kind: int = Kind.PARTLY_CLOUDY
var temperature: int = PLAIN_TEMPERATURE
var next_kind: int = Kind.PARTLY_CLOUDY
var next_temperature: int = PLAIN_TEMPERATURE


## Sets the climate for a new park and draws today and tomorrow. An unknown
## or empty climate turns weather off.
func start(park: Park, climate_id: String) -> void:
	climate = climate_id if CLIMATES.has(climate_id) else ""
	kind = Kind.PARTLY_CLOUDY
	temperature = PLAIN_TEMPERATURE
	next_kind = Kind.PARTLY_CLOUDY
	next_temperature = PLAIN_TEMPERATURE
	if climate == "":
		return
	var rng: RandomNumberGenerator = park.rng.stream(RngStreams.WEATHER)
	var today: int = park.clock.day_count()
	kind = _draw_kind(rng, _month_of_day(park, today))
	temperature = _draw_temperature(rng, kind, _month_of_day(park, today))
	_draw_next(park, rng, today + 1)


func is_on() -> bool:
	return climate != ""


## End of day, first step (DESIGN 6.4): tomorrow becomes today and the day
## after is drawn.
func end_day(park: Park) -> void:
	if climate == "":
		return
	var was: int = kind
	kind = next_kind
	temperature = next_temperature
	_draw_next(park, park.rng.stream(RngStreams.WEATHER), park.clock.day_count() + 2)
	park.events.push("park.weather_changed", {"kind": KIND_IDS[kind], "name": kind_name(), "temperature": temperature,
		"raining": raining(), "snow": snow(), "changed": was != kind})


func _draw_next(park: Park, rng: RandomNumberGenerator, day_index: int) -> void:
	var month: int = _month_of_day(park, day_index)
	if rng.randi_range(0, 99) < 50:
		next_kind = kind
	else:
		next_kind = _draw_kind(rng, month)
	next_temperature = _draw_temperature(rng, next_kind, month)


func _draw_kind(rng: RandomNumberGenerator, month: int) -> int:
	var row: int = (CLIMATES.find(climate) * 4 + season_of(month)) * 6
	var roll: int = rng.randi_range(0, 99)
	for i: int in 6:
		if roll < CHANCES[row + i]:
			return i
		roll -= CHANCES[row + i]
	return Kind.SUNNY


func _draw_temperature(rng: RandomNumberGenerator, of_kind: int, month: int) -> int:
	return mean_of(climate, month) + rng.randi_range(-4, 4) + ADJUST[of_kind]


## 0 to 11 for a day counted from the park's start.
static func _month_of_day(park: Park, day_index: int) -> int:
	return (park.clock.start_month + day_index / SimClock.DAYS_PER_MONTH) % SimClock.MONTHS_PER_YEAR


## 0 winter, 1 spring, 2 summer, 3 autumn (16.1).
static func season_of(month: int) -> int:
	if month == 11 or month <= 1:
		return 0
	if month <= 4:
		return 1
	if month <= 7:
		return 2
	return 3


## The month's mean temperature, or 20 with no climate.
static func mean_of(climate_id: String, month: int) -> int:
	var index: int = CLIMATES.find(climate_id)
	if index < 0:
		return PLAIN_TEMPERATURE
	return MEANS[index * 12 + clampi(month, 0, 11)]


# Reads, all pure ----------------------------------------------------------------

## Light rain, heavy rain or storm (snow too).
func raining() -> bool:
	return kind >= Kind.LIGHT_RAIN


## Heavy rain or storm: open-air rides are always skipped and guests may leave.
func heavy() -> bool:
	return kind >= Kind.HEAVY_RAIN


func snow() -> bool:
	return raining() and temperature <= 0


func kind_name() -> String:
	return name_of(kind, temperature)


static func name_of(of_kind: int, temp: int) -> String:
	var k: int = clampi(of_kind, 0, KIND_NAMES.size() - 1)
	if k >= Kind.LIGHT_RAIN and temp <= 0:
		return SNOW_NAMES[k]
	return KIND_NAMES[k]


func climate_name() -> String:
	var index: int = CLIMATES.find(climate)
	return CLIMATE_NAMES[index] if index >= 0 else ""


## True in the last 300 ticks of a day, when the forecast shows.
func forecast_shown(park: Park) -> bool:
	return climate != "" and SimClock.TICKS_PER_DAY - park.clock.tick % SimClock.TICKS_PER_DAY <= FORECAST_TICKS


## Tomorrow's weather: {"kind", "name", "temperature", "shown"}. "shown" is
## true only in the last 300 ticks of the day; a view hides it otherwise.
func forecast(park: Park) -> Dictionary:
	return {"kind": KIND_IDS[next_kind], "name": name_of(next_kind, next_temperature), "temperature": next_temperature,
		"shown": forecast_shown(park)}


## f_weather in thousandths (16.4), 1000 with no climate.
func f_weather() -> int:
	if climate == "":
		return 1000
	var f: int = F_WEATHER[kind]
	if temperature <= 5:
		f = f * 800 / 1000
	elif temperature >= 35:
		f = f * 850 / 1000
	return f


## f_season in thousandths from the month's mean (16.2), 1000 with no climate.
func f_season(park: Park) -> int:
	return season_factor(climate, park.clock.month())


## f_season in thousandths for a climate and a month 0 to 11 (16.2), 1000
## for an unknown or empty climate. Pure; for screens that look ahead.
static func season_factor(climate_id: String, month: int) -> int:
	if not CLIMATES.has(climate_id):
		return 1000
	var t: int = mean_of(climate_id, month)
	var f: int
	if t <= 28:
		f = clampi(350 + 30 * t, 300, 1100)
	else:
		f = maxi(600, 1100 - 40 * (t - 28))
	if month == 6 or month == 7:
		f = f * 1100 / 1000
	return f


## Item weather weight in thousandths (16.5). group is "cold", "hot" or
## anything else for neutral.
func item_weight(group: String) -> int:
	match group:
		"cold":
			if temperature <= 10:
				return 400
			if temperature >= 26:
				return 2000
			return 1000
		"hot":
			if temperature <= 10:
				return 2000
			if temperature >= 22:
				return 300
			return 1000
	return 1000


## Ride appeal weather multiplier in thousandths (RATINGS 13).
func appeal_factor(covered: bool, water: bool) -> int:
	var f: int = 1000
	if raining():
		if covered:
			f = 1100
		elif heavy():
			f = 600
		else:
			f = 800
	if water:
		if temperature >= 26:
			f = f * 1200 / 1000
		elif temperature <= 12:
			f = f * 700 / 1000
	return f


## Thirst rate multiplier in thousandths (DESIGN 7.5).
func thirst_factor() -> int:
	if temperature >= 32:
		return 1700
	if temperature >= 26:
		return 1400
	return 1000


## A state for views: {"climate", "kind", "name", "temperature", "raining",
## "snow"}.
func state() -> Dictionary:
	return {"climate": climate, "kind": KIND_IDS[kind], "name": kind_name(), "temperature": temperature,
		"raining": raining(), "snow": snow()}


# Saving -------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"climate": climate, "kind": kind, "temperature": temperature, "next_kind": next_kind,
		"next_temperature": next_temperature}


## Bad fields fall back to the Phase 2 day. Never refuses the load.
func from_dict(_park: Park, data: Dictionary) -> bool:
	var c: String = SimRead.text_at(data, "climate", "")
	climate = c if CLIMATES.has(c) else ""
	kind = SimRead.int_at(data, "kind", 0, Kind.STORM, Kind.PARTLY_CLOUDY)
	temperature = SimRead.int_at(data, "temperature", -TEMP_LIMIT, TEMP_LIMIT, PLAIN_TEMPERATURE)
	next_kind = SimRead.int_at(data, "next_kind", 0, Kind.STORM, kind)
	next_temperature = SimRead.int_at(data, "next_temperature", -TEMP_LIMIT, TEMP_LIMIT, temperature)
	if climate == "":
		kind = Kind.PARTLY_CLOUDY
		temperature = PLAIN_TEMPERATURE
		next_kind = Kind.PARTLY_CLOUDY
		next_temperature = PLAIN_TEMPERATURE
	return true
