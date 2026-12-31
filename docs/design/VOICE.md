# The voice of the park

Owner: game-designer. Written 2026-12-24. What guests think, what the news says and what things are called, with new wordings for the lines a player reads most. Engineers take the wordings from here. Nothing in this file changes a rule or a number.

## 1. How a wording is picked

A line with several wordings shows one of them. The choice never draws from the simulation's random numbers, so a park plays the same whatever the text says:

- Guest thoughts: wording = (guest id + the tick the thought was had) mod the number of wordings. A thought already in a guest's list keeps its wording when the panel is opened again.
- News: wording = (the tick of the event / 60) mod the number of wordings, so the same news an hour apart reads differently.
- The first wording in each row is today's text. A park with no new wordings loaded reads as before.

Placeholders stay as today: {ride}, {price}, {item}, {object}. Rules for them:

- {item} comes from the stall's item name ("Burger", "Fries", "Sunglasses"). It starts with a capital, so the new wordings put {item} first in the sentence, or the engineer writes it in lower case when it falls mid-sentence. Today T32 reads "That Burger was delicious." and T33 "I love my new Balloon!", with a capital in the middle: that is a small bug to fix with the rest. The new wordings also avoid "was" and "costs" after {item}, because "Fries was" and "Sunglasses costs" read wrong.
- No wording is longer than the longest thought today (T68, 53 characters as written).

## 2. Guest thoughts

The 25 a player reads most, from the thought counts of the bot runs of 2026-12-23 and 24 (litter, enjoyed a ride, ate well, hungry, thirsty, crowds and waiting for the group lead by far), plus the ones every guest says on the way in and out. Code: src/sim/guests/thoughts.gd, TABLE (the text is item 0 of each row). Happiness, mood and repeat times stay as they are.

| id | Today | New wordings (after today's) |
|---|---|---|
| T01 | {ride} was amazing! | Wow. I have to ride {ride} again. / {ride}! My legs are still shaking. / Best ride of the day: {ride}. |
| T02 | I enjoyed {ride}. | {ride} was fun. I'd go again. / That was nice. {ride} gets a thumbs up. / I liked {ride}. Good choice. |
| T03 | {ride} was a bit tame. | {ride} could do with a bit more zip. / Was that it? {ride} was over so soon. / {ride} was nice, but I wanted more. |
| T07 | I'm not paying {price} for {ride}. | {price} for {ride}? No thank you. / {ride} at {price}? I'll keep my money. |
| T08 | {ride} is great value. | {ride} for that price? What a deal. / Worth every penny, that {ride}. |
| T09 | The line for {ride} is too long. | That line for {ride} goes on forever. / I'll come back to {ride} when it's quieter. |
| T17 | I'm hungry. | I'm getting peckish. / My tummy is rumbling. / Is that food I can smell? |
| T19 | I'm thirsty. | I could use a drink. / My mouth is as dry as sand. |
| T21 | I need a restroom. | Where's the restroom? / I should find a restroom soon. |
| T23 | My feet hurt. A bench would be nice. | My feet ache. Is there a bench nearby? / I need to sit down for a minute. |
| T24 | I'm worn out. Time to go home. | I'm tired out. Home time. / What a long day. My bed is calling. |
| T25 | I feel a bit queasy. | My stomach is doing loops of its own. / I need a minute. Everything's spinning. |
| T30 | {item} costs too much here. | {item}? Too dear for me. / {item} at that price? I'll pass. |
| T31 | {item} was a bargain. | {item}, and cheap too. Lovely. / {item} for that little? What a treat. |
| T32 | That {item} was delicious. | {item}: delicious! / Mmm. {item}, just what I needed. / {item} hit the spot. |
| T33 | I love my new {item}! | Look at my new {item}! / Best thing I bought today: my {item}. |
| T34 | This path is covered in litter. Where are the bins? | So much litter here. Someone needs a broom. / I nearly slipped on a wrapper. Bins, please! / Litter everywhere. Does anyone sweep here? |
| T36 | The bins here are overflowing. | This bin is full to the brim. Yuck. / Someone should empty these bins. |
| T37 | Someone has smashed the {object}. | Who broke the {object}? What a shame. / This {object} has been smashed. Sad. |
| T38 | This part of the park is beautiful. | What a pretty spot. I could stay all day. / Look at this. Someone cares about this park. |
| T40 | It's raining and I'm getting soaked. | Rain again! I'm wet through. / I wish I'd brought an umbrella. |
| T42 | It's so hot. I could do with a cold drink. | Phew, it's hot. Something cold, please. / This sun! I'd love an ice cold drink. |
| T47 | It's really crowded in here. | So many people. I can hardly move. / It's elbow to elbow round here. |
| T54 | What a great day. Time to go home. | Best day out in ages. Bye for now! / Happy and tired. Home we go. |
| T61 | I'm waiting for my group. | I'll wait here for the others. / Go on, I'll hold the bags. |

Notes on the rest of the table, read once each:
- T05 "Nobody would ride that" is the one line that judges the player's ride for everyone. It is fair (it marks a ride over every guest's limit) and stays.
- T63 "Very good. That's one thing done right." and T65 "I expected much better." read as if half a sentence is missing. They belong to the VIP's verdict; the VIP panel gives the context, so they stay.
- T44 "I should have bought a map" and T40's new "I wish I'd brought an umbrella" both point at the information kiosk, which sells both. That is on purpose.

## 3. News

Code: src/ui/ui_park_screen.gd, _take_events (and src/ui/ui_cash_watch.gd for cash). Fewer, better lines: the month line is the one read most, then breakdowns, openings and tests.

| Event | Today | New wordings (after today's, or instead where marked) |
|---|---|---|
| finance.month_closed | A month ended. Profit {profit}. | Instead: "{month} closed with a profit of {profit}." and, when the profit is below zero, "{month} closed with a loss of {loss}." Today a loss reads "Profit -$1,234.00". |
| ride.broke | {ride} broke down. | {ride} has stopped with a fault. / {ride} is out of action for now. |
| ride.opened | {ride} is open. | {ride} is open for riders. / The gates of {ride} are open. |
| ride.test_passed | {ride} passed its test. | {ride} came through its test. |
| ride.test_failed | {ride} failed its test. | Instead: "{ride} failed its test. Tap to see why." (the panel names the reason). |
| park.research_done | Research done: {name}. | New to build: {name}. / The research team finished {name}. |
| park.award | Award: {name}. / Warning: {name}. | Instead: "Award: {name}. {rule}." and "Warning: {name}. {rule}." The event already carries the rule as "text", and DESIGN 17 says the notice names the rule that was met; today it is left out. |
| scenario.milestone | Done: {milestone} | Keep. It is short and clear. |
| finance.cash_negative | Cash below zero. 2 more month ends like this and the park closes. | Said at every negative month end. The last one: "Last month: get above zero by the end of {month} or the park closes." In a park that cannot be lost: "Cash below zero. Building and hiring wait until it is above zero." |
| vip.left (all wishes) | The VIP loved your park. More guests will come for a while. | Keep. |

No new news kinds. A muted kind stays muted for all its wordings.

## 4. Names

Guest and staff first names: src/sim/guests/guest_names.gd, FIRST (70 names) and INITIALS (19 letters), so 1,330 name and initial pairs. A park of 2,000 guests repeats each name about 29 times, and players notice when three "Ada K." stand in one queue. Add these 50, short, from many places, none a famous person on its own, no brands, no names from other games:

Abel, Ayla, Basil, Bianca, Cyrus, Dalia, Dario, Edie, Enzo, Farah, Gideon, Greta, Hector, Ida, Ivo, Juno, Kofi, Lila, Linus, Maeve, Marco, Nadia, Nico, Odette, Orla, Pablo, Petra, Ravi, Rhea, Rufus, Saskia, Selim, Taj, Thea, Tobin, Una, Vito, Willa, Xavi, Yuki, Zara, Ansel, Bryn, Dita, Femi, Hattie, Ivan, Lupe, Malik, Suki.

That gives 120 names and 2,280 pairs. Adding a name changes which name a guest gets for the same random draw, so this goes in with a save format note (names are saved, so old parks keep theirs; only new guests differ). It does not change any other random number, because a name still takes the same two draws.

Coaster names. Today every ride is named after its kind and a number ("Wooden Coaster 2"). A suggested name for a new coaster makes the first one feel like the player's own. The suggestion is picked from this list by the ride's id (id mod 40), never by a random draw, skips a name already used in the park, and the player can rename as now. All are made up for this game and checked against nothing but common words:

Thistle Twister, Copper Comet, Hilltop Hurry, Brookside Bolt, Pinecone Plunge, Lantern Loop, Meadowlark, Gristmill Run, Saltmarsh Swoop, Quarry Drop, Windmill Whirl, Redrock Rattler, Frostline Flyer, Marigold Rush, Garden Gallop, Downs Dash, Cinder Streak, Lagoon Leap, Glassridge Glide, Driftwood Dive, Starlight Sprint, Clover Corkscrew, Puffin Express, Sparrow Swing, Bramble Bounce, Kestrel Climb, Juniper Jump, Ember Arrow, Moonbeam Rally, Pebble Rocket, Hazel Hurricane, Otter Slide, Bumblebee Bend, Foxglove Flight, Riverbend Racer, Tumbleweed, Sunflower Spin, Nightjar, Skylark Scramble, Willow Whip.

Ride and stall kinds keep their generic names (ROSTER), as the originality rule asks.
