# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name Thoughts
extends RefCounted
## The thought table (DESIGN 8.2): text, happiness change, the "bad" marker,
## what the subject id names, and how soon the same thought may repeat.

## Subject kinds.
const NONE: int = 0
const RIDE: int = 1
const STALL: int = 2
## A path item role code: 1 bench, 2 litter bin, 3 lamp, 4 queue screen,
## 5 queue mister, 6 picnic table, 7 drinking fountain.
const ITEM: int = 3
## Names for ITEM subjects, by code.
const ITEM_NAMES: PackedStringArray = ["bench", "bench", "litter bin", "lamp", "queue screen", "queue mister", "picnic table", "drinking fountain"]

## id: [text, happiness in whole points, always bad, subject kind, repeat seconds].
## A happiness of -1000 means "set to 0" (T15).
const TABLE: Dictionary = {
	"T01": ["{ride} was amazing!", 0, false, RIDE, 120],
	"T02": ["I enjoyed {ride}.", 0, false, RIDE, 120],
	"T03": ["{ride} was a bit tame.", 0, false, RIDE, 120],
	"T04": ["{ride} looks too intense for me.", 0, false, RIDE, 120],
	"T05": ["{ride} looks far too wild. Nobody would ride that.", 0, true, RIDE, 120],
	"T06": ["Just looking at {ride} makes me feel queasy.", 0, false, RIDE, 120],
	"T07": ["I'm not paying {price} for {ride}.", -10, true, RIDE, 120],
	"T08": ["{ride} is great value.", 10, false, RIDE, 120],
	"T09": ["The line for {ride} is too long.", -5, true, RIDE, 120],
	"T10": ["I've waited too long for {ride}. I'm giving up.", 0, true, RIDE, 120],
	"T11": ["This line for {ride} is moving so slowly.", -10, true, RIDE, 120],
	"T12": ["{ride} is closed. What a shame.", -10, true, RIDE, 120],
	"T13": ["{ride} has broken down.", -15, true, RIDE, 120],
	"T14": ["I don't trust {ride} after that crash.", 0, true, RIDE, 120],
	"T15": ["I was on {ride} when it crashed. I'm going home.", -1000, true, RIDE, 120],
	"T16": ["Did you see what happened on {ride}?", -20, true, RIDE, 120],
	"T17": ["I'm hungry.", 0, false, NONE, 120],
	"T18": ["I'm starving!", -10, true, NONE, 120],
	"T19": ["I'm thirsty.", 0, false, NONE, 120],
	"T20": ["I'm so thirsty!", -10, true, NONE, 120],
	"T21": ["I need a restroom.", 0, false, NONE, 120],
	"T22": ["I can't find a restroom anywhere!", -20, true, NONE, 120],
	"T23": ["My feet hurt. A bench would be nice.", 0, false, NONE, 120],
	"T24": ["I'm worn out. Time to go home.", 0, true, NONE, 120],
	"T25": ["I feel a bit queasy.", 0, true, NONE, 120],
	"T26": ["Ugh. I shouldn't have gone on {ride}.", 0, true, RIDE, 120],
	"T27": ["I wish there were somewhere to sit down.", -10, true, NONE, 120],
	"T28": ["I can't find anything to eat.", -10, true, NONE, 120],
	"T29": ["I can't find anything to drink.", -10, true, NONE, 120],
	"T30": ["{item} costs too much here.", -10, false, STALL, 120],
	"T31": ["{item} was a bargain.", 10, false, STALL, 120],
	"T32": ["That {item} was delicious.", 5, false, STALL, 120],
	"T33": ["I love my new {item}!", 0, false, STALL, 120],
	"T34": ["This path is covered in litter. Where are the bins?", -5, true, NONE, 120],
	"T35": ["Yuck. Somebody was sick here.", -10, true, NONE, 120],
	"T36": ["The bins here are overflowing.", -5, true, NONE, 120],
	"T37": ["Someone has smashed the {object}.", -5, true, ITEM, 120],
	"T38": ["This part of the park is beautiful.", 10, false, NONE, 300],
	"T39": ["It's too dark around here. Where are the lamps?", -5, true, NONE, 300],
	"T40": ["It's raining and I'm getting soaked.", -5, true, NONE, 300],
	"T41": ["Good thing I brought my umbrella.", 5, false, NONE, 120],
	"T42": ["It's so hot. I could do with a cold drink.", 0, false, NONE, 600],
	"T43": ["Brr, it's chilly. Something hot to drink would help.", 0, false, NONE, 600],
	"T44": ["I'm lost. I should have bought a map.", 0, true, NONE, 120],
	"T45": ["I can't find {ride}.", 0, true, RIDE, 120],
	"T46": ["I got stuck and someone had to show me the way out.", 0, true, NONE, 120],
	"T47": ["It's really crowded in here.", 0, true, NONE, 300],
	"T48": ["That entertainer cheered me up!", 10, false, NONE, 300],
	"T49": ["The screen helps pass the time.", 5, false, RIDE, 120],
	"T50": ["I've run out of money.", 0, true, NONE, 120],
	"T51": ["I need to find a cash machine.", 0, false, NONE, 300],
	"T52": ["I've heard great things about this park!", 20, false, NONE, 120],
	"T53": ["Getting in here was good value.", 10, false, NONE, 120],
	"T54": ["What a great day. Time to go home.", 0, false, NONE, 120],
	"T55": ["I'm not having any fun. I'm going home.", 0, true, NONE, 120],
	"T56": ["The fireworks were wonderful!", 0, false, NONE, 120],
	"T57": ["I really need a restroom. I'm going home.", 0, true, NONE, 120],
	"T58": ["I want something more thrilling than this.", -10, true, NONE, 120],
	"T59": ["There's nothing gentle enough for me here.", -10, true, NONE, 120],
	"T60": ["Great photo from {ride}!", 5, false, RIDE, 120],
	"T61": ["I'm waiting for my group.", 0, false, NONE, 120],
	"T62": ["I hope this park lives up to its name.", 0, false, NONE, 120],
	"T63": ["Very good. That's one thing done right.", 0, false, NONE, 120],
	"T64": ["A splendid visit. I will tell everyone.", 0, false, NONE, 120],
	"T65": ["I expected much better.", 0, false, NONE, 120],
	"T66": ["I feel much better now.", 20, false, NONE, 120],
	"T67": ["Paying that much for a restroom? Really?", -15, true, STALL, 120],
	"T68": ["Finally out of there. I was stuck on {ride} for ages.", -20, true, RIDE, 120],
	"T69": ["That splash on {ride} cooled me down.", 0, false, RIDE, 600],
	"T70": ["A table to eat at. Lovely.", 5, false, NONE, 600],
	"T71": ["Free water! Just what I needed.", 5, false, NONE, 600],
	"T72": ["{item} on special today? Yes please.", 5, false, STALL, 600],
}


## Other ways to say a thought (docs/design/VOICE.md). The row in TABLE is
## wording 0 and stays as it was. A guest's wording is (guest id + the tick of
## the thought) mod the number of wordings, so no random number is drawn and
## the text never reaches the simulation.
const WORDINGS: Dictionary = {
	"T01": ["Wow. I have to ride {ride} again.", "{ride}! My legs are still shaking.", "Best ride of the day: {ride}."],
	"T02": ["{ride} was fun. I'd go again.", "That was nice. {ride} gets a thumbs up.", "I liked {ride}. Good choice."],
	"T03": ["{ride} could do with a bit more zip.", "Was that it? {ride} was over so soon.", "{ride} was nice, but I wanted more."],
	"T07": ["{price} for {ride}? No thank you.", "{ride} at {price}? I'll keep my money."],
	"T08": ["{ride} for that price? What a deal.", "Worth every penny, that {ride}."],
	"T09": ["That line for {ride} goes on forever.", "I'll come back to {ride} when it's quieter."],
	"T17": ["I'm getting peckish.", "My tummy is rumbling.", "Is that food I can smell?"],
	"T19": ["I could use a drink.", "My mouth is as dry as sand."],
	"T21": ["Where's the restroom?", "I should find a restroom soon."],
	"T23": ["My feet ache. Is there a bench nearby?", "I need to sit down for a minute."],
	"T24": ["I'm tired out. Home time.", "What a long day. My bed is calling."],
	"T25": ["My stomach is doing loops of its own.", "I need a minute. Everything's spinning."],
	"T30": ["{item}? Too dear for me.", "{item} at that price? I'll pass."],
	"T31": ["{item}, and cheap too. Lovely.", "{item} for that little? What a treat."],
	"T32": ["{item}: delicious!", "Mmm. {item}, just what I needed.", "{item} hit the spot."],
	"T33": ["Look at my new {item}!", "Best thing I bought today: my {item}."],
	"T34": ["So much litter here. Someone needs a broom.", "I nearly slipped on a wrapper. Bins, please!", "Litter everywhere. Does anyone sweep here?"],
	"T36": ["This bin is full to the brim. Yuck.", "Someone should empty these bins."],
	"T37": ["Who broke the {object}? What a shame.", "This {object} has been smashed. Sad."],
	"T38": ["What a pretty spot. I could stay all day.", "Look at this. Someone cares about this park."],
	"T40": ["Rain again! I'm wet through.", "I wish I'd brought an umbrella."],
	"T42": ["Phew, it's hot. Something cold, please.", "This sun! I'd love an ice cold drink."],
	"T47": ["So many people. I can hardly move.", "It's elbow to elbow round here."],
	"T54": ["Best day out in ages. Bye for now!", "Happy and tired. Home we go."],
	"T61": ["I'll wait here for the others.", "Go on, I'll hold the bags."],
}

## Tests turn the extra wordings off to prove they change nothing in a park.
static var wordings_on: bool = true


static func exists(id: String) -> bool:
	return TABLE.has(id)


static func happiness(id: String) -> int:
	return int(TABLE[id][1])


static func subject_kind(id: String) -> int:
	return int(TABLE[id][3])


static func repeat_s(id: String) -> int:
	return int(TABLE[id][4])


## 1 good, 0 neutral, -1 bad (DESIGN 8.3).
static func mood(id: String) -> int:
	if bool(TABLE[id][2]):
		return -1
	var value: int = happiness(id)
	return 1 if value > 0 else (-1 if value < 0 else 0)


## Cents as the game shows money: $1,234.50.
static func money(cents: int) -> String:
	var sign: String = "-" if cents < 0 else ""
	var whole: int = absi(cents)
	@warning_ignore("integer_division")
	var dollars: String = str(whole / 100)
	var grouped: String = ""
	var count: int = 0
	for i: int in range(dollars.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			grouped = "," + grouped
		grouped = dollars[i] + grouped
		count += 1
	return "%s$%s.%02d" % [sign, grouped, whole % 100]


## How many ways there are to say a thought, today's included.
static func wording_count(id: String) -> int:
	if not wordings_on or not WORDINGS.has(id):
		return 1
	return 1 + (WORDINGS[id] as Array).size()


## The wording a guest uses: today's for 0, then the others. Pure.
static func wording_for(id: String, guest_id: int, tick: int) -> int:
	return (guest_id + tick) % wording_count(id)


## The thought's text with its placeholders filled. wording 0 is today's text,
## which is what the counts on the Guests page use, so one thought is one row
## whatever the guests say. Pure.
static func text(park: Park, id: String, subject: int, wording: int = 0) -> String:
	if not TABLE.has(id):
		return ""
	var out: String = str(TABLE[id][0])
	var at: int = wording % wording_count(id)
	if at > 0:
		out = str((WORDINGS[id] as Array)[at - 1])
	match subject_kind(id):
		RIDE:
			var ride: Ride = park.rides.ride(subject)
			out = out.replace("{ride}", ride.name if ride != null else "a ride")
			out = out.replace("{price}", money(ride.price) if ride != null else "that")
		STALL:
			var stall: Stall = park.stalls.stall(subject)
			var item: String = "That"
			if stall != null and stall.def != null and stall.def.item_name != "":
				item = stall.def.item_name
			# Mid sentence an item is in small letters: "my burger".
			var at_item: int = out.find("{item}")
			if at_item > 0:
				item = item.substr(0, 1).to_lower() + item.substr(1) if item != "That" else "snack"
			out = out.replace("{item}", item)
		ITEM:
			out = out.replace("{object}", ITEM_NAMES[subject] if subject >= 0 and subject < ITEM_NAMES.size() else "bench")
	out = out.replace("{object}", "bench")
	return out
