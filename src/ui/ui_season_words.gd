# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiSeasonWords
extends RefCounted
## Why fewer guests come in a quiet month, in plain words, from the factors the
## simulation itself multiplies the arrival rate by: the season (f_season), the
## weather (f_weather) and the awards (f_awards). Nothing here is a fixed text
## about guest numbers. The season factor of any month is Weather.season_factor.

const SEASON_NAMES: PackedStringArray = ["Winter", "Spring", "Summer", "Autumn"]
## Under this share of a usual month the season is "quiet", over the other it is "busy".
const QUIET_BELOW: int = 850
const BUSY_ABOVE: int = 1150
## A month this close to a usual one counts as back to usual.
const BACK_FROM: int = 950
## Cleanliness points lost before the rating page names the dirt.
const DIRT_LOST_MIN: int = 20


## The mean of the twelve months: a usual month, in thousandths.
static func usual(climate: String) -> int:
	var sum: int = 0
	for month: int in 12:
		sum += Weather.season_factor(climate, month)
	return sum / 12


## "about 35% fewer" or "about 20% more", from a share of usual in thousandths.
## Percent in steps of 5, so the words do not pretend to a precision of the day.
static func about(share: int) -> String:
	var diff: int = absi(1000 - share)
	var pct: int = int(round(float(diff) / 50.0)) * 5
	return "about %d%% %s" % [pct, "fewer" if share < 1000 else "more"]


## The one line for the date popover and the Graphs page: how this month's season
## moves the guests who come, or "" when it is about usual (or there is no weather).
static func season_line(park: Park) -> String:
	if park == null:
		return ""
	return season_line_of(park, park.clock.month())


## The same for a month 0 to 11 (a point of the Graphs page).
static func season_line_of(park: Park, month: int) -> String:
	if park == null or not park.weather.is_on():
		return ""
	var climate: String = park.weather.climate
	var avg: int = usual(climate)
	var share: int = Weather.season_factor(climate, month) * 1000 / maxi(1, avg)
	var season: String = SEASON_NAMES[Weather.season_of(month)]
	if share <= QUIET_BELOW:
		var text: String = quiet_line(park, month)
		for step: int in range(1, 12):
			var later: int = (month + step) % 12
			if Weather.season_factor(climate, later) * 1000 / maxi(1, avg) >= BACK_FROM:
				text += " They are back by %s." % UiKit.MONTHS_LONG[later]
				break
		return text
	if share >= BUSY_ABOVE:
		return "%s: %s guests come than in a usual month." % [season, about(share)]
	return ""


## The short sentence for a month that is quiet by its season ("Winter: about 45% fewer
## guests come than in a usual month."), or "" when the month is not quiet.
static func quiet_line(park: Park, month: int) -> String:
	if park == null or not park.weather.is_on():
		return ""
	var climate: String = park.weather.climate
	var share: int = Weather.season_factor(climate, month) * 1000 / maxi(1, usual(climate))
	if share > QUIET_BELOW:
		return ""
	return "%s: %s guests come than in a usual month." % [SEASON_NAMES[Weather.season_of(month)], about(share)]


## Today's weather as a cause: "Heavy rain: about 65% fewer guests come today."
## "" when the weather takes nothing off.
static func weather_line(park: Park) -> String:
	if park == null or not park.weather.is_on():
		return ""
	var f: int = park.weather.f_weather()
	if f >= 1000:
		return ""
	var causes: PackedStringArray = PackedStringArray()
	if Weather.F_WEATHER[park.weather.kind] < 1000:
		causes.append(park.weather.kind_name())
	if park.weather.temperature <= 5:
		causes.append("cold")
	elif park.weather.temperature >= 35:
		causes.append("heat")
	var named: String = " and ".join(causes)
	return "%s%s: %s guests come today." % [named.substr(0, 1).to_upper(), named.substr(1), about(f)]


## The cost or the gain of one award or warning held, from the sim's own f_awards: each
## one moves the guests who come by a tenth until the next judging at the end of the year.
static func award_effect(park: Park, award_id: String) -> String:
	var step: int = 100 if not ParkRating.is_warning(award_id) else -100
	var words: String = about(1000 + step)
	var text: String = "While you hold it, %s guests arrive. It is judged again at the end of the year." % words
	if award_id == "litter_warning":
		text += " " + litter_end(park)
	return text


## How the Litter Warning ends: the year's average dirt per path piece must be 0.10 or
## less (ParkRating.judge: year_dirt / year_days, in thousandths, over 100 earns it).
static func litter_end(park: Park) -> String:
	var r: ParkRating = park.rating
	var text: String = "To end it, keep the year's average dirt at 0.10 or less for each path piece."
	if r.year_days > 0:
		text += " So far this year: %.2f." % (float(r.year_dirt / r.year_days) / 1000.0)
	return text + " Handymen and bins keep paths clean."


## The Cleanliness line of the rating page when dirt really costs points (20 or more of
## 150), from the part the sim scored: 150 on clean paths, 150 points per dirt per piece.
static func dirt_line(park: Park) -> String:
	var index: int = ParkRating.PARTS.find("cleanliness")
	var lost: int = ParkRating.PART_MAX[index] - park.rating.parts[index]
	if lost < DIRT_LOST_MIN:
		return ""
	return "Dirt on the paths takes %d points off: about %.2f dirt for each path piece. Handymen and bins clear it." % [lost, float(lost) / float(ParkRating.DIRT_COST)]
