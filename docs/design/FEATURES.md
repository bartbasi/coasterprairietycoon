# New features for everything that can be built

Owner: game-designer. Written 2026-12-24 for Bart's request: new features for everything that can be built. Cited as FEATURES n.

Every feature here is optional: a park plays as it does today if the player never touches it. Each one is something to enjoy, not a chore. Everything is deterministic: no feature reads the clock, the frame time or a random source, and every choice among looks uses ids and ticks, never the simulation's random numbers. Every new saved field has a default that gives today's park, so every older save loads unchanged. No feature adds work per guest per tick; the guest side reads stored numbers, as queue screens do today.

Areas: sim (src/sim, src/defs, src/save), render (src/render, src/models), ui (src/ui, src/tools), audio (src/audio), data (data/, ROSTER).

## 0. What exists already

Checked in the code on 2026-12-24:

- Flat rides in Power mode have a strength from 1 to 5 (DESIGN 9.5, RATINGS 8: m_pow and i_pow). Timed rides have a duration. Nothing else changes how a flat ride runs.
- Coaster types have default colors by name in their data ("colors": rail, support, train) and the model kit reads them (src/models/trains/registry.gd). Nothing lets the player change them yet. The base colors live in src/models/kit/model_style.gd (BASE).
- Stalls have "places" in their data (1 today): how many guests they serve at once.
- Queue screens raise patience × 1.4, entertainers × 1.3, together at most × 1.8 (DESIGN 7.9).
- Roofs over paths, lamps, benches, bins, bunting and the on-ride photo exist. Rides are named "{kind} {n}" and can be renamed (ride_rename).
- Colors are being built now (the lead said so on 2026-12-24); F1 gives their palette, slots and sets. Ride music, ride extras, overhauls, records, recipes, misters, signs with the player's own words, and scenery that reacts do not exist.

## 1. Wave 1 and wave 2

Wave 1 is the most joy for the least risk, and five engineers can build it in a day at once: one each on sim, render, ui, audio, and data with content. Wave 2 needs new guest behavior or new models in numbers, so it comes after.

| Id | Feature | Wave | Areas |
|---|---|---|---|
| F1 | Colors: palette, slots, ready sets | 1 | data, render, ui, sim (saved choice) |
| F2 | Flat ride programs: Mild, Normal, Wild | 1 | sim, ui |
| F3 | Ride music | 1 | sim, audio, ui |
| F4 | Ride extras: up to three, bought once | 1 | sim, render, ui, data |
| F5 | Overhaul an old ride | 1 | sim, ui |
| F6 | Name sign at a coaster's entrance | 1 | render |
| F7 | Park records | 1 | sim, ui |
| F8 | Second counter for a stall | 1 | sim, ui, render |
| F9 | Recipes | 1 | sim, ui, data |
| F10 | Misters for hot queues | 1 | sim, render, data |
| F11 | Scenery that comes alive | 1 | render, audio, ui |
| F12 | A sign with your own words | 1 | sim, render, ui |
| F20 | Track effects set off by the train | 2 | sim, render, audio |
| F21 | Train styles | 2 | render, data |
| F22 | Special of the day | 2 | sim, ui |
| F23 | Tables and parasols by stalls | 2 | sim, render, data |
| F24 | Signposts | 2 | sim, render |
| F25 | Drinking fountains | 2 | sim, render |
| F26 | Posters, awnings and neon for walls | 2 | data, render |
| F27 | Extras for coasters | 2 | sim, render |

## 2. Wave 1

### F1. Colors

What it does. The player picks colors for a ride, a coaster, a stall, and walls, roofs and trims. Looks only: no number in the game changes.

Palette. 24 named colors. The swatch always shows the name, and a brightness mark from 1 (darkest) to 5 (lightest), so a player who does not see a hue tells colors apart by name and brightness. The hex values reuse the art direction's palette where it has the color (src/models/kit/model_style.gd).

| # | Name | Hex | Brightness |
|---|---|---|---|
| 0 | Cherry | #F0353F | 2 |
| 1 | Coral | #FF6B57 | 3 |
| 2 | Orange | #FF9326 | 3 |
| 3 | Sunshine | #FFD02E | 5 |
| 4 | Gold | #F2B134 | 4 |
| 5 | Lime | #A8E03C | 5 |
| 6 | Mint | #4EDBA6 | 4 |
| 7 | Forest | #2E8B57 | 2 |
| 8 | Teal | #12B5B0 | 3 |
| 9 | Sky | #38B6FF | 3 |
| 10 | Royal | #2B5BE3 | 1 |
| 11 | Navy | #22305C | 1 |
| 12 | Violet | #8450E6 | 1 |
| 13 | Lavender | #C3A6F2 | 4 |
| 14 | Magenta | #E83E9C | 2 |
| 15 | Pink | #FF8FC4 | 4 |
| 16 | White | #FFFFFF | 5 |
| 17 | Cream | #FFF6E5 | 5 |
| 18 | Silver | #B8C0CC | 4 |
| 19 | Slate | #5A6894 | 1 |
| 20 | Charcoal | #2B2B33 | 1 |
| 21 | Timber | #A0613B | 1 |
| 22 | Tan | #D9A066 | 3 |
| 23 | Stone | #E9DCCB | 5 |

Brightness is the band of the color's relative luminance: 1 under 0.17, 2 from 0.17 to 0.25, 3 from 0.25 to 0.43, 4 from 0.43 to 0.6, 5 from 0.6. Cherry and Forest share a band and can look alike to a red-green color blind player, so no ready set puts them in neighboring slots.

Slots. Up to four per thing. Each definition names its slots in its JSON with "paint_slots" (src/defs/paint_palette.gd, checked by the loader: 1 to 4 names of up to 24 characters). This table is the rule for the order; a kind uses better words of its own where it has them ("Horses" on the carousel, "Sleds" on the bobsled). A thing without "paint_slots" cannot be painted, except a tracked ride, which gets the standard four. The keys are written in data/rides, data/coasters, data/stalls and data/scenery (2026-12-24).

| Thing | Slot 1 | Slot 2 | Slot 3 | Slot 4 |
|---|---|---|---|---|
| Coaster and tracked ride (PaintPalette.TRACK_SLOTS) | Track (spine and ties) | Rails | Supports | Train |
| Flat ride | Main (body, canopy or tower) | Second (seats or cars) | Trim | Base |
| Stall, shop | Body | Awning | Roof | Sign |
| Restroom, first aid | Walls | Door | Roof | Sign |
| Cash machine | Body | Screen | Top | Sign |
| Wall, roof, trim (scenery with piece "wall" or "roof") | Wall, Roof or Trim | (none) | (none) | (none) |

A model that has fewer parts uses the first slots and ignores the rest. Each model builder maps its parts to slots (render); the default for each slot is today's color, so an unchanged thing looks as it does now.

Ready sets. Four per theme, plus the Classic set that is today's look. A set fills slots 1 to 4 in order; for one-slot scenery only slot 1 counts.

| Theme | Set 1 | Set 2 | Set 3 | Set 4 |
|---|---|---|---|---|
| Classic fairground | Big Top: Cherry, White, Sunshine, Royal | Carnival: Royal, Sunshine, Cherry, White | Candy Stripe: Magenta, White, Sky, Navy | Brass Band: Gold, Navy, Cream, Cherry |
| Western mining town | Dust Trail: Tan, Timber, Cream, Cherry | Ore Cart: Charcoal, Timber, Tan, Gold | Sunset Mesa: Orange, Timber, Cream, Navy | Saloon: Cherry, Cream, Timber, Gold |
| Pirate cove | Jolly Crew: Charcoal, White, Timber, Cherry | Lagoon: Teal, Cream, Timber, Gold | Treasure: Gold, Navy, Timber, Cherry | Sea Spray: Sky, White, Navy, Coral |
| Space port | Launch Pad: White, Silver, Slate, Orange | Deep Space: Navy, Violet, Silver, Lime | Moon Base: Silver, Charcoal, White, Sky | Comet: Violet, Mint, Navy, White |
| Jungle ruins | Temple: Stone, Forest, Tan, Gold | Canopy: Forest, Lime, Timber, Orange | Lost City: Tan, Teal, Stone, Cherry | Parrot: Lime, Coral, Forest, Sky |
| Medieval castle | Royal Court: Royal, Gold, Stone, Cherry | Knight: Silver, Cherry, Stone, Navy | Dragon: Forest, Gold, Charcoal, Orange | Banner Day: Cherry, Cream, Stone, Royal |
| Spooky hollow | Moonlit: Violet, Lime, Charcoal, Orange | Pumpkin Patch: Orange, Charcoal, Timber, Lime | Old Manor: Slate, Lavender, Charcoal, Cream | Glow: Charcoal, Mint, Violet, Sunshine |
| Candy land | Bubble Gum: Pink, White, Sky, Lavender | Lollipop: Cherry, White, Sunshine, Mint | Sherbet: Orange, Pink, Lime, Cream | Marshmallow: Cream, Lavender, Pink, Sky |

Saved. Ride, stall and scenery item: "paint", four whole numbers, each 0 to 23 or −1 (PaintPalette.NONE) for the model's own color; missing means all −1. The loader drops a bad entry to −1. Track designs save their paint too.

Commands. ride_paint (ride id, four numbers), stall_paint (stall id, four numbers), scenery_paint (item id, four numbers). Free, no ledger entry, refused only for an unknown id or a bad number. Undo works like a rename.

Buttons. In the ride, stall and scenery panels: "Look". The Look page shows the slots, each with its name from "paint_slots"; tap a slot, then a swatch. Below: the ready sets of the park's themes first, then the rest, then "Back to the usual colors" and "Use for all {kind}", which paints every thing of that kind in the park the same (one command per thing, so undo takes them back). New things always start in their usual colors. There is no setting for it.

Limits. None needed: looks only.

Tests. Setting paint and loading the save gives the same four numbers; an old save without "paint" loads with defaults; a bad number loads as −1; the palette has 24 names, all different, and every hex parses; no ready set puts Cherry next to Forest; two parks with the same seed and inputs but different colors stay equal tick for tick.

### F2. Flat ride programs (timed rides included, confirmed 2026-12-24)

What it does. Every flat ride in Timed or Power mode gets three program buttons: Mild, Normal and Wild. A wilder program thrills more, scares more people off, makes more guests queasy and wears the ride faster.

Rule. The program is the existing power value p (DESIGN 9.5, RATINGS 8): Mild sets p = 2, Normal p = 3, Wild p = 4. Power mode rides keep their slider from 1 to 5 as today, and the buttons are shortcuts on it. Timed rides now also take p, but only 2, 3 or 4, so the ratings formula of RATINGS 8 now applies to Timed mode too:

- Excitement × (1 + 0.08 × (p − 3)): Mild 0.92, Wild 1.08.
- Intensity and nausea × (1 + 0.12 × (p − 3)): Mild 0.88, Wild 1.12.
- Wear per cycle × (1 + 0.15 × (p − 3)), rounded down to a whole number but never below 1: Mild 0.85, Wild 1.15, power 5 1.30. This applies to Power mode too; at the default p = 3 nothing changes.

Saved. None new: p is the ride's "power", saved today with default 3.

Effect example. A carousel (E 1.80, I 0.80, N 0.60) on Wild is E 1.94, I 0.90, N 0.67: still gentle, a little more fun. Spinning cups on Wild may pass a timid guest's nausea limit, which the ride panel's "who rides it" line already shows.

Buttons. In the ride panel under Operation: "Mild", "Normal", "Wild", one marked as chosen with a frame and a tick. Power mode rides show "Strength 1 to 5" below them as today.

Limits. The multipliers are the ones the game already uses for power; the bonus cap of RATINGS 9.6 is untouched.

Tests. A timed ride on Wild has E × 1.08 and I, N × 1.12 to the hundredth; Normal leaves every rating as before; wear on Wild is 15% higher, never below 1; "power" 5 on a timed ride is refused; an old save keeps p = 3.

### F3. Ride music

What it does. Every flat ride, coaster station and stall row can play a tune. Guests queuing to the music wait a little longer before they give up, and the park sounds alive when the player zooms in.

Tunes. Six loops made by code in src/audio (30 to 60 s each), and None:

| # | Name | Mood |
|---|---|---|
| 0 | None | |
| 1 | Carnival March | brass, bright |
| 2 | Sunny Waltz | gentle, for carousels and wheels |
| 3 | Mystery Shuffle | spooky but friendly |
| 4 | Star Drift | space, humming synths |
| 5 | Sea Shanty Jig | pirate, fiddles |
| 6 | Sugar Polka | candy, bouncy |

Rule. A guest in the queue of a ride with music has patience × 1.1. It goes inside the existing cap of × 1.8 with queue screens and entertainers (DESIGN 7.9), so it never stacks past it. Running cost of the ride + $5 a month while a tune is chosen (ledger: ride running costs). Stalls: looks and sound only, no effect.

Saved. Ride: "music", 0 to 6, default 0 (none). Stall: "music", 0 to 6, default 0.

Sound (audio). A tune plays at the ride when the camera is zoomed in to the middle zoom or closer and the ride is on screen. At most two ride tunes play at once (the two nearest the screen center); others are silent. The volume follows the distance to the screen center and the music volume setting. Muted at 2x and 4x speed, like fireworks music.

Buttons. In the ride panel: "Music", with the seven names; a play button beside each to hear it. Default None.

Limits. × 1.1 inside the × 1.8 cap; it costs money every month.

Tests. Patience with music is × 1.1, with screen and music × 1.54, with screen, entertainer and music capped at × 1.8; the running cost rises by $5 only while a tune is set; the choice survives a save; the simulation is the same at every speed and with the sound off.

### F4. Ride extras

What it does. A flat ride can be fitted with up to three extras, each bought once. They make the ride better in a way the player can see.

| Id | Button | Cost | Effect | Looks |
|---|---|---|---|---|
| lights | Light show | 15% of the ride's build price | B + 0.10; during the night phase the ride's appeal E_app × 1.10 | rows of bulbs that chase at night |
| effects | Show effects | 20% | B + 0.15 | by kind: steam puffs, bells, sparkle bursts, bubbles; a short burst each cycle |
| seats | Padded seats | 10% | nausea × 0.90, intensity × 0.95 | thicker seats in the trim color |
| splash | Splash jets | 15% | water rides and boats only: B + 0.10, and the water ride bonus at 26 °C or more applies at 22 °C or more | jets of water along the ride |

Each flat ride definition lists which extras it can take, in its data: "extras": ["lights", "effects", "seats"] (data). Gentle and thrill rides in Timed or Power mode take lights, effects and seats. Water rides (bumper boats, rowing boats, swan boats) take lights, seats and splash. Walk-throughs and shows take lights and effects. Tracked rides take none in wave 1 (F27).

Rule. B is the ride bonus of RATINGS 9. The extras add to it before the cap: B = min(B_cap, B_scenery + B_tunnel + B_water + B_theme + B_extras). The cap for flat rides stays 0.8, so extras and scenery together can lift a flat ride by 0.8 at most. Costs round to whole dollars. The price paid joins the ride's build price for refunds (ECONOMY 3). Each extra adds $5 to the running cost a month.

Saved. Ride: "extras", a whole number with one bit per extra (lights 1, effects 2, seats 4, splash 8), default 0.

Commands. ride_extra (ride id, extra id). Refused when the ride cannot take it, already has it, has three, or the park cannot pay. No removal in wave 1.

Buttons. In the ride panel: "Extras", a card per extra with its picture, its cost and one line on what it does, and "Fit it for $1,200". A fitted extra shows "Fitted".

Limits. Three per ride, one of each kind, the bonus cap, and a cost that grows with the ride.

Tests. Lights add 0.10 to B and the night appeal is × 1.10 only in the night phase; four extras are refused; a ride at the cap gains nothing more from extras; the refund on demolish counts the extras; an old save has none.

### F5. Overhaul

What it does. An old ride can be sent away for an overhaul and comes back nearly as good as new: full condition, base reliability, and the appeal of a ride three months old.

Rule. The button shows once the ride's age (DESIGN 9.8) is 24 months or more; after an overhaul, its age as counted below. Cost: 35% of the ride's build price (for a tracked ride, its track, supports and trains as built), ledger: ride construction. The ride closes at once, guests in the queue leave with T12, and it is under overhaul for 3 game days (3,600 ticks). Then condition is 100, and from then on the ride counts as 3 months old plus the whole months since the overhaul ended, for its age multiplier (RATINGS 13) and its reliability (DESIGN 9.9). So just after an overhaul the age multiplier is 1.00, not the 1.10 of a new ride, and R = R0 − min(8, 0.3 × 3) rounded down, which is R0 − 1. Twelve months later it counts as 15 months old: age multiplier 0.95 and R = R0 − 4.5 rounded down, which is R0 − 5. The new ride draw for the park (DESIGN 7.4) does not come back. The ride stays closed until the player opens it; a tracked ride needs no new test.

Saved. Ride: "overhaul_month", the month count when its last overhaul finished, default −1 (never), and "overhaul_until", the tick the overhaul ends, default 0.

News. When it ends: "{ride} is back from its overhaul, good as new."

Buttons. In the ride panel's maintenance part: "Overhaul for $3,200", with a line "Comes back in 3 days like a ride 3 months old." Greyed out with the reason when the ride is under 24 months old.

Limits. Once in 24 months of age; never the new ride bonus; the ride earns nothing for 3 days.

Tests. A ride aged 48 months costs 35% of its price, closes for 3,600 ticks and comes back with condition 100, age multiplier 1.00 and R = R0 − 1; 12 months later it counts as 15 months old, with age multiplier 0.95 and R = R0 − 5; a ride aged 23 months is refused; the park's arrival boost does not change; save and load in the middle of an overhaul ends it on the same tick.

### F6. Name sign at a coaster's entrance

What it does. Every tracked ride shows its name on an arch or board over its entrance, in the theme's look, so a coaster feels like the player's own.

Rule. Looks only. The sign shows the ride's name as it is now, up to 40 characters, written small enough to fit; it changes when the ride is renamed. The board uses the ride's train color (F1 slot 4) and white letters with a dark edge, so the text is readable on any color. Lit at night.

Saved. None.

Tests (render). A renamed ride's sign shows the new name on the next frame; a 40 character name fits inside the board; a ride with no entrance shows no sign.

### F7. Park records

What it does. The park keeps its records, and the news cheers when one is beaten.

Records, each with the ride's name and the month it was set:

| Record | Measured as |
|---|---|
| Fastest ride | top speed from the ride's test (m/s, shown in km/h as elsewhere) |
| Biggest drop | largest drop from the test |
| Tallest ride | highest point above the ground |
| Longest ride | track length |
| Most upside down | inversions |
| Most exciting | E after its bonus |
| Busiest month | most riders on one ride in one month |

Rule. A record is checked when a tracked ride passes its test (the first five) and at each month end (busiest month, most exciting). A record is set only when it beats the old one by a clear margin (speed 0.5 m/s, drop and height 1 m, length 10 m, inversions 1, E 0.05, riders 1), so retesting the same ride does not spam the news. A record stays when its ride is demolished; the page says "(gone)".

Saved. Park: "records", a list of up to 7 entries {kind, value, ride name, month}, default empty. Old saves start with no records and fill at the first test or month end.

News. "New park record: {ride} is the fastest ride in the park at {value}." (one line per kind, same pattern). Ride panel: a small badge "Park record: fastest". Records page: under Park, "Records".

Limits. One news line per record kind per month at most.

Tests. Passing a test with a higher top speed sets the record once; a retest within the margin does not; demolishing keeps the record marked gone; the busiest month counts the right ride; an old save loads with an empty list.

### F8. Second counter

What it does. A busy stall or shop can open a second counter and serve two guests at once.

Rule. The stall's places (ROSTER 7, today 1) become 2. Cost: 60% of the stall's build price, once. Running cost + 50%. The line in front of it may hold 10 guests instead of 6 (DESIGN 11.1). Food and drink stalls and shops only; not the restroom, first aid room, cash machine or kiosk.

Saved. Stall: "counters", 1 or 2, default 1.

Looks. The stall model gets a second serving hatch and a second server figure (render).

Buttons. In the stall panel: "Open a second counter for $720".

Limits. Two counters at most; it pays only where guests actually queue.

Tests. A stall with 2 counters serves twice as many guests in a minute under a long line; the line limit is 10; the running cost rises by half; an old save has 1.

### F9. Recipes

What it does. Each food or drink stall can change its recipe. Each recipe is a real tradeoff, and guests show what they think.

| Id | Button | For | Effect |
|---|---|---|---|
| standard | House recipe | every item | as today |
| salty | Extra salty | salty foods: fries, popcorn, pretzel, chicken, hot dog, noodles | thirst effect × 1.5 (guests go for a drink sooner, so nearby drink stalls sell more); happiness on finishing +15 → +10 |
| big | Big portion | burger, pizza, tacos, noodles, chicken, hot dog | hunger effect × 1.4; stock cost × 1.35; fair price × 1.25; the bigger container counts as 2 litter if dropped |
| iced | Over ice | soft drink, lemonade | thirst effect × 1.25; weather weight at 24 °C or more + 0.3; at 12 °C or less × 0.7; stock cost × 1.1 |
| sweet | Extra sweet | cotton candy, donut, candy apple, ice cream, hot chocolate | happiness on finishing +15 → +25; hunger effect × 0.8; nausea + 20 on finishing |

A stall offers House recipe plus the recipes whose list holds its item. The data adds "recipes" to each stall that has a choice, House recipe first, for example "recipes": ["standard", "salty", "big"] on the chicken stall. A stall without the key (coffee, the shops, the facilities) has only House recipe and shows no Recipe button.

Rule. The recipe applies to every item sold from then on. Effects multiply the item's numbers in ROSTER 7 and round to whole points or cents. The fair price model (ECONOMY 4.4) uses the changed base price, so the suggested price moves with it.

Saved. Stall: "recipe", a short text id, default "standard". An unknown id loads as standard.

Thoughts. None new; the existing T30 to T32 carry the item's name.

Buttons. In the stall panel: "Recipe", the choices as cards with one line each: "Extra salty: guests get thirsty sooner." "Big portion: fills them up, costs more to make." "Over ice: best on hot days." "Extra sweet: a happier treat, a little queasy."

Limits. One recipe per stall. Each recipe gives and takes something, so no single choice is always right.

Tests. Fries on Extra salty raise thirst by 330 instead of 220; a burger on Big portion lowers hunger by 770 and costs $2.97 to make; lemonade Over ice sells better at 26 °C and worse at 10 °C than House; a stall's recipe survives save and load; an old save loads as standard.

### F10. Misters

What it does. A fine cool mist over a queue on a hot day.

Rule. A new queue item, "queue_mister", placed like a queue screen on a queue tile edge (DESIGN 11.7). Build $350, no running cost. It covers the queue tiles within 4 tiles along the queue. When the temperature is 24 °C or more, a guest queuing on a covered tile has patience × 1.2 (inside the × 1.8 cap of DESIGN 7.9) and thirst rises at 70% of its normal rate. Below 24 °C it does nothing. Breakable and repaired like other path items.

Coverage is stored per queue tile as queue screens are (DESIGN 7.22), so the guest reads one number.

Saved. None new beyond the item itself (path items are saved today).

Looks. A thin pipe on two posts with a soft spray drawn when it is 24 °C or more (render). A soft hiss when the camera is close (audio).

Data. ROSTER 9: queue_mister, Mister, queue edge, $350, scenery value 0, always available from Phase 3.

Buttons. In the Paths build list next to the queue screen: "Mister".

Limits. Works only in heat; inside the shared cap.

Tests. At 26 °C a covered guest has patience × 1.2 and slower thirst; at 20 °C nothing changes; with a screen and a mister the multiplier is 1.68; with screen, entertainer and mister it is 1.8; a broken mister does nothing.

### F11. Scenery that comes alive

What it does. Scenery moves and sounds by itself, and reacts when the player taps it. Looks and sound only.

| Scenery | By itself | When tapped |
|---|---|---|
| Fountains (small, large, jets, dancing) | change pattern every 20 s, in a cycle chosen by the item id, so neighbors differ | a big burst and a splash sound |
| Lamps | at dusk they light one after another along each path, 0.3 s apart, starting from the gate | the bulb flickers on and off once |
| Farm windmill, hay cart | a rooster crows once at dawn from the nearest one to the camera | the sails spin fast for 3 s / a moo |
| Lighthouse | its beam turns at night | three quick flashes |
| Clock tower | chimes on each game day at noon | chimes once |
| Hedge animals | sway a little in wind | a rustle and a small hop |
| Trees | sway as today | a few leaves fall |

Rule. All of it is in the view: it reads the park's tick and the item id, never changes the park and never uses the simulation's random numbers. Taps go to the view only when no tool is active; with a tool active, a tap does what the tool does. A tapped item also opens its info line as today.

Sound limit. Animal and bell sounds (rooster, moo, chimes) are rare and quiet: at most one of them in any 20 seconds of real time across the whole park, at 40% of the effects volume. A sound that would break the limit is skipped, not queued. Fountain splashes and rustles from a tap are not limited, because the player asked for them. The player hears the park for hours, so nothing repeats on a short loop.

Saved. None.

Tests (render and ui). A tap on a fountain with no tool plays its burst and changes nothing in the park's state hash; the lamp order at dusk is the same in two runs; two roosters and a clock due in the same 20 seconds play only the first; nothing plays at 4x when sound is muted for speed.

### F12. A sign with your own words

What it does. A board on a post that says whatever the player writes: "Welcome to Grandpa's Park", "Coasters this way".

Rule. A new scenery item "text_sign", full tile, $40, scenery value 2, always available from Phase 3. Its text is up to 24 characters, cleaned by the same rule as ride names (CommandInput.clean_text in src/sim/core/command_input.gd: it drops control and hidden characters, turns line breaks into spaces and joins runs of spaces). The text never leaves the device and is never sent anywhere. An empty text shows a blank board.

Saved. Scenery item: "text", default "". The loader cleans the text again and cuts it to 24 characters.

Commands. scenery_text (item id, text). Free.

Looks. White letters with a dark edge on the board, the board in the item's color (F1).

Buttons. When placed, the text box opens with the line "What should it say?" and "Done". The sign's panel has "Change the words".

Limits. 24 characters, cleaned, on the device only.

Tests. A text longer than 24 characters is cut; control characters are dropped and a line break becomes a space; save and load keeps the text; an old save loads without "text"; no network or file call is made (the security test of tests/project covers this already).

## 3. Saved fields added by wave 1

| Owner | Field | Range | Default (and what an old save gets) |
|---|---|---|---|
| Ride | paint | 4 of −1 to 23 | all −1 |
| Ride | music | 0 to 6 | 0 |
| Ride | extras | 0 to 15 | 0 |
| Ride | overhaul_month | −1 to the far ceiling | −1 |
| Ride | overhaul_until | 0 to the far ceiling | 0 |
| Stall | paint | 4 of −1 to 23 | all −1 |
| Stall | music | 0 to 6 | 0 |
| Stall | counters | 1 or 2 | 1 |
| Stall | recipe | standard, salty, big, iced, sweet | standard |
| Scenery item | paint | 4 of −1 to 23 | all −1 |
| Scenery item | text | up to 24 cleaned characters | "" |
| Park | records | up to 7 entries | empty |

Power ("program") is saved today. Misters and text signs are new items in lists that are saved today.

## 4. Who builds what in wave 1

| Area | Work |
|---|---|
| sim | F2 (timed rides take power, wear factor), F3 (patience and cost), F4 (B_extras, command, refund), F5, F7, F8, F9, F10 (coverage, patience, thirst), F12 (text field), the saved fields of section 3, and the paint fields of F1 |
| render | F1 (slots in every model builder), F4 looks, F6, F8 second hatch, F10 spray, F11, F12 board and text |
| ui | the panels and buttons of F1 to F5, F7 page, F8, F9, F12 text box, taps of F11 |
| audio | F3 six tunes and the playing rules, F10 hiss, F11 sounds |
| data | F1 palette and sets, F4 "extras" lists, F9 "recipes" lists, the new items of F10 and F12, ROSTER rows |

## 5. Wave 2

Wave 2 starts once wave 1 is in. F20 comes first, since coasters are the heart of the game. The rules of section 2 apply here too: all of it is optional, deterministic and cheap, and every new saved field has a safe default.

### F20. Track effects

What it does. The player puts an effect on a piece of coaster track, and the train sets it off as it passes: jets of water shoot over the riders, fog rolls out of a tunnel, confetti bursts at the top of a hill, the train runs through a tunnel of light rings, or a horn and a whoosh sound as it dives. It is the most fun way to dress a coaster, and riders like it a little more.

Kinds:

| # | Kind | Button | Cost | Run/mo | Allowed on | Effect on the ride | What the player sees and hears |
|---|---|---|---|---|---|---|---|
| 1 | jets | Water jets | $400 | $5 | any piece above ground, not a station | B + 0.06; at 24 °C or more, riders get +5 happiness at the exit and think T69 (chance 30%) | arcs of water over the track as the front car enters the piece, a splash sound |
| 2 | fog | Fog | $350 | $5 | any piece, not a station | B + 0.06 | white fog pours out for 4 s, thicker underground and at night |
| 3 | confetti | Confetti | $300 | $5 | any piece above ground, not a station | B + 0.06 | a burst of paper bits in the ride's paint colors (F1) that drifts and fades in 3 s; it is never litter |
| 4 | rings | Light tunnel | $500 | $8 | straight pieces, flat or gentle slope, not a station | B + 0.06, and the piece's tiles count as tunnel tiles for B_tunnel (RATINGS 9.3) | a row of bright rings round the track that light in turn as the train passes; at night they glow all the time at low strength |
| 5 | sound | Sound effect | $150 | $2 | any piece, not a station | B + 0.03 | one of four sounds chosen on the button (horn, whoosh, roar, chimes), played once as the front car enters |

Rule.
- One effect per piece. At most four effects per ride (sound counts as one). B_effects = the sum of the kinds' values, at most 0.24. It goes into the bonus before the cap: B = min(B_cap, B_scenery + B_tunnel + B_water + B_theme + B_extras + B_effects). The cap for coasters stays 1.5, so effects alone can never make a dull coaster good.
- A light tunnel's tiles count once for B_tunnel even if the piece is also underground.
- Effects are set on any built piece, while the ride is open or closed. No test is needed, because an effect never changes the track, the train's motion or E, I and N before the bonus. The ride's bonus is marked dirty (RATINGS 9.7).
- Cost is charged to ride construction (L20). Removing an effect refunds by the demolish rule (ECONOMY 3: all of it if the ride never opened, else half). Demolishing a piece removes its effect with the same refund.
- Running cost is added to the ride's running cost while the effect is set.
- The jets' happiness and T69 are applied at the ride exit, where the exit rules run already: one check per rider, no new work per tick.
- Track designs (saved coasters) keep their effects, and the design's price counts them.
- The game picks nothing at random: confetti bits, fog shape and the jets' arcs come from the piece id and the tick in the view.

The view sets off an effect when a train's front car enters the piece, reading the train positions it draws anyway. The simulation does not send events for it. At 2x and 4x the pictures still play, faster; the sounds follow the effects rules of the audio (at most one track effect sound every 0.5 s in the whole park, and only for rides on screen).

New thought. T69: "That splash on {ride} cooled me down." Happiness 0 (the +5 is given at the exit), not bad, subject ride, repeat 600 s.

Saved. Track segment: "fx", 0 to 5, default 0 (none). Segment: "fx_sound", 0 to 3, default 0 (horn), used only when fx is 5. A save without them has no effects.

Commands. track_fx (ride id, segment id, kind 0 to 5, sound 0 to 3). Kind 0 removes. Refused: unknown ride or segment, a station piece, a kind not allowed on the piece (for example jets underground, rings on a curve or a steep piece), a fifth effect, or not enough cash. Undo removes it and gives back exactly what was paid.

Buttons. In the track builder, tapping a built piece opens its card (DESIGN 22.2). The card has "Effect" with the five kinds as pictures, each with its cost, and kinds the piece cannot take are greyed with the reason ("Only on straight track", "Not underground"). The ride panel shows "Track effects: 3 of 4" and the bonus line in the ratings "why" list: "Track effects +0.18".

Limits against farming. Four per ride, 0.24 at most, inside the bonus cap, a running cost each month.

Tests.
- One jets piece adds 0.06 to B, four effects add 0.24, a fifth is refused.
- A coaster already at B 1.5 gains nothing.
- Rings on a curved piece and jets on an underground piece are refused; rings on a straight above-ground piece add their tiles to n_tunnel once.
- Setting an effect on an open ride does not set "needs test" and does not change E, I or N before the bonus.
- At 26 °C a rider of a ride with jets gets +5 at the exit; at 20 °C it does not.
- Removing an effect on a ride that has opened refunds half.
- Save and load keep fx and fx_sound; an old save has none; a track design keeps them.
- Two runs with the same seed, one with effects drawn and one headless, stay equal tick for tick except for B and what follows from it.

Areas. sim (segment fields, command, B_effects, exit rule, refund, designs), render (the five effects, triggered by train position), audio (four sounds, splash, limit), ui (card, panel line).

### F21. Train styles

What it does. The player picks how a coaster's cars look, from the car shapes the game already draws. Looks only.

Rule. Each coaster definition lists the train looks that suit it in its JSON: "train_styles", a list of train look ids from src/models/trains/registry.gd (TRAIN_LOOKS), the first being its usual look. A sit-down coaster may only list sit-down looks and a hanging coaster only hanging looks (registry HANGING), so the riders always sit the right way. Spinning cars stay on the spinning coaster and wild mouse cars stay on the wild mouse, since their motion is drawn into the car.

| Coaster types | Styles they list (first is the usual one) |
|---|---|
| looping, corkscrew, hyper, launched, hybrid, vertical drop | their usual look first, then the rest of sleek, hyper, launch_rocket and classic_wood |
| wooden coaster | classic_wood, sleek, mine_cart |
| mine train | mine_cart, classic_wood, steam_train |
| junior coaster | junior_animal, sleek, mine_cart |
| bobsled | bobsled, sleek |
| inverted | inverted, suspended |
| suspended | suspended, inverted |
| stand-up | stand_up, sleek |
| outrider | wing, sleek |
| water coaster | water_boat, log |
| flying, spinning coaster, wild mouse | their usual look only (no key) |

Saved. Ride: "train_look", a train look id, default "" (the usual look). The loader keeps it only if the type's list holds it.

Commands. ride_train_look (ride id, look id). Free. Refused if the list does not hold it.

Buttons. On the Look page (F1), under the slots: "Cars" with a small picture of each style.

Tests. A wooden coaster takes mine_cart and refuses inverted; an old save draws the usual cars; the choice survives save and load and a track design; nothing in the simulation changes.

Areas. data (the lists), render (reads the choice), ui, sim (one saved string).

### F22. Today's special

What it does. The player names one food or drink stall as the park's special. It sells a little cheaper and guests go out of their way for it, so a stall in a quiet corner can come alive.

Rule.
- At most one special in the park. Setting a new one ends the old one.
- While a stall is the special, its item price is set by the game each day to 80% of that day's fair price (ECONOMY 4.4), rounded down to 10 cents. The player's own price comes back when the special ends.
- In a guest's food and drink score (DESIGN 7.8), the special's score × 1.3.
- The special can be changed at most once a game day, so there is nothing to tend.
- A guest who buys the special thinks T72 (chance 20%).

New thought. T72: "{item} on special today? Yes please." Happiness +5, subject item, repeat 600 s.

Saved. Park: "special_stall", a stall id, default 0 (none); "special_day", the day it was last changed, default −1.

Commands. stall_special (stall id, or 0 to end it). Refused: not a food or drink stall, changed already today.

Buttons. In the stall panel: "Make it today's special" with the line "Sells at 80% of the fair price. Guests come further for it." On the special: "Today's special" with "End the special". The stall shows a chalkboard by its counter (render).

Limits. One per park, a price the game sets, once a day.

Tests. The special's price is 80% of the fair price rounded down to 10 cents; the score is × 1.3; a second change on the same day is refused; ending it restores the player's price; an old save has none.

Areas. sim, ui, render (chalkboard).

### F23. Tables and parasols

What it does. A picnic table beside the path. Guests who just bought food sit down to eat, rest their legs and leave no litter.

Items (ROSTER 9):

| id | Item | Placed | Build | Seats | Extra |
|---|---|---|---|---|---|
| picnic_table | Picnic Table | path edge, like a bench | $120 | 4 | |
| parasol_table | Table with Parasol | path edge | $180 | 4 | its seats are covered for rain and in shade (below) |

Rule.
- A guest who has just bought food or a drink and has a table with a free seat within 3 tiles sits at it to eat, instead of eating while it walks. The list of tables within 3 tiles is stored per tile, like bins (DESIGN 7.22), so the guest reads one list.
- It sits for the 20 s it takes to eat (DESIGN 7.5), with the sitting energy rate (+4.0 a second) and the sitting nausea rate. Its container goes straight into the table's own bin, so it is never dropped. The table's bin never fills.
- On the parasol table, at 26 °C or more, thirst rises at 70% while seated, and a seated guest is covered for rain.
- A guest who eats at a table thinks T70 (chance 25%).
- Otherwise a table works like a bench: guests looking for a bench (DESIGN 7.5, energy) use it too, and vandals can break it (DESIGN 7.16).

New thought. T70: "A table to eat at. Lovely." Happiness +5, repeat 600 s.

Saved. None beyond the items, which are path items saved today.

Tests. A guest buying a burger next to a free table sits for 20 s and drops no litter; with all four seats taken it eats while walking as today; parasol seats are covered in rain; a broken table seats nobody.

Areas. sim (sitting rule, per tile list), render (two models), data (two ROSTER rows).

### F24. Signposts

What it does. A signpost with arrows naming the nearest rides. Guests near it see further, so a big park feels less like a maze to them.

Rule.
- Path item "signpost", path edge, $30, scenery value 1, always available.
- A guest whose tile is within 2 tiles of a working signpost sees rides and stalls 16 tiles further than usual for its choices (DESIGN 7.8: 32 tiles plus height becomes 48 plus height for rides, 24 becomes 40 for stalls). The count of signposts covering each tile is stored per tile (DESIGN 7.22).
- Breakable like other path items.

Looks. Three arrows with the names of the three nearest ride entrances in a straight line (ties to the lower ride id), each pointing that way. The view works them out; they change when a ride is built, renamed or removed.

Tests. A guest without a map beside a signpost knows a ride 45 tiles away and one away from the sign does not; a broken sign does nothing; the arrows name the three nearest rides in the same order in two runs.

Areas. sim (sight bonus, per tile count), render (arrows with names), data (ROSTER row).

### F25. Drinking fountains

What it does. A free drink of water for a guest who is really thirsty. It saves a guest from a bad mood and never replaces a drink stall.

Rule.
- Path item "drinking_fountain", path edge, $250, run $5 a month, scenery value 1, always available. One guest at a time, 4 s.
- Only a guest whose thirst is urgent (700 or more, DESIGN 7.5) uses it. It counts as a fix for urgent thirst in the "nearest facility" rule (DESIGN 7.8), and is free.
- It lowers thirst by 250 and adds +5 restroom. So the guest is still at its seek level for a drink and will buy one soon: the fountain takes the edge off, the stall still sells.
- The guest thinks T71 (chance 25%).
- Breakable.

New thought. T71: "Free water! Just what I needed." Happiness +5, repeat 600 s.

Tests. A guest at thirst 750 drinks and ends at 500; a guest at 600 walks past; the fountain earns nothing; a park with drink stalls sells as many drinks a month with fountains as without, within 5% (bot run).

Areas. sim, render, data.

### F26. Posters, awnings and neon for walls

What it does. Dress the face of a wall: posters, a striped awning over a door, or a neon sign that glows at night.

Placement. A new kind of edge piece, a face piece ("face": true in its definition). It hangs on the side of a wall at one level, on the face toward its inside tile or the other way, one face piece per wall face and level. It needs a wall at that edge and level; demolishing the wall removes the face piece with the wall's refund rule. It never blocks anything.

Items (ROSTER 10 for the theme posters, ROSTER 11 for the rest):

| id | Item | Cost | Value | Theme | Note |
|---|---|---|---|---|---|
| poster_fair | Fair poster | $20 | 2 | fairground | one poster picture per theme |
| poster_west | Wanted poster | $20 | 2 | western | |
| poster_pirate | Treasure map poster | $20 | 2 | pirate | |
| poster_space | Star chart poster | $20 | 2 | space | |
| poster_jungle | Expedition poster | $20 | 2 | jungle | |
| poster_castle | Tournament poster | $20 | 2 | castle | |
| poster_spooky | Ghost notice | $20 | 2 | spooky | |
| poster_candy | Sweet shop poster | $20 | 2 | candy | |
| wall_awning | Striped awning | $35 | 2 | none | paint slots Stripes, Frame |
| neon_star | Neon star | $45 | 3 | none | glows at night; counts as a light source for lit paths within 2 tiles (DESIGN 16.6); paint slot Glow |
| neon_arrow | Neon arrow | $45 | 3 | none | as the star |
| neon_heart | Neon heart | $45 | 3 | none | as the star |
| neon_bolt | Neon bolt | $45 | 3 | none | as the star |
| neon_rocket | Neon rocket | $45 | 3 | none | as the star (added 2026-12-25) |
| neon_icecream | Neon ice cream | $45 | 3 | none | as the star (added 2026-12-25) |
| neon_note | Neon note | $45 | 3 | none | as the star (added 2026-12-25) |

Value counts on the inside tile of the wall, as for walls. Theme tags count for the theme bonus (RATINGS 9.5).

Saved. Face piece: the wall's tile, side and level, and "face" 0 (inside) or 1 (outside), default 0.

Tests. A poster needs a wall and is refused on a bare edge; demolishing the wall removes it; a neon sign lights its path tiles at night; a themed poster counts for its theme.

Areas. sim (face slot), data (16 items), render (models, glow).

### F27. Extras for coasters

What it does. Wave 1 extras, for tracked rides. Up to three per ride, bought once, as in F4.

| Id | Button | Cost | Effect | Looks |
|---|---|---|---|---|
| track_lights | Track lights | $4 a meter of track, at least $500 | B + 0.10; during the night phase E_app × 1.10; the track counts as a light source for paths within 2 tiles | bulbs along both rails that chase behind the train at night |
| station_front | Themed station | $1,500 | the station counts as scenery value 12 on its middle tile, tagged with the park's most used theme near it (or none), for the scenery and theme bonus | a facade over the station in that theme |
| photo_plus | Better ride camera | $800 | needs an on-ride photo piece; photo chance + 5 points (DESIGN 11.5) | a flash as the train passes the camera |

Rule. Same as F4: the bonus adds to B before the cap of 1.5; the price paid joins the ride's value for refunds; each extra adds $5 a month to the running cost. Track lights' cost is worked out when bought; building more track later does not charge again. The themed station's theme is worked out when the bonus is, from the scenery around the station.

Saved. Ride: "extras" as in F4, with track_lights 16, station_front 32, photo_plus 64. The range becomes 0 to 127.

Tests. Track lights on 400 m of track cost $1,600; the night appeal is × 1.10 only at night; photo_plus is refused without a photo piece; the photo chance at E_app 5.00 goes from 30% to 35%.

Areas. sim, render, ui.

## 6. Saved fields added by wave 2

| Owner | Field | Range | Default |
|---|---|---|---|
| Track segment | fx | 0 to 5 | 0 |
| Track segment | fx_sound | 0 to 3 | 0 |
| Ride | train_look | a train look id | "" |
| Ride | extras | 0 to 127 (was 0 to 15) | 0 |
| Park | special_stall | a stall id | 0 |
| Park | special_day | −1 to the far ceiling | −1 |
| Face piece | face | 0 or 1 | 0 |

New items: picnic_table, parasol_table, signpost, drinking_fountain, 8 posters, wall_awning, 4 neon signs. New thoughts: T69 to T72.

## 7. Who builds what in wave 2

| Area | Work |
|---|---|
| sim | F20 segment fields, command, B_effects and the exit rule; F21 saved look; F22; F23 sitting and the table list; F24 sight and the sign count; F25; F26 face slot; F27 |
| render | F20 the five effects; F21 reads the look; F22 chalkboard; F23, F24, F25 models; F26 face pieces and neon glow; F27 lights, station fronts, flash |
| ui | F20 piece card and panel line; F21 Cars on the Look page; F22 buttons; F27 cards |
| audio | F20 the four sounds and splash, with the limit |
| data | F21 lists in data/coasters; new items of F23 to F26 in ROSTER and data/scenery; T69 to T72 in DESIGN 8.2 |

## 8. When each feature shows

A new player meets the features one at a time over the first two hours, at the moment each one makes sense. At 1x a month is 8 minutes, so month 2 starts at 8 minutes, month 4 at 24 and month 12 at 88; two hours is about month 15.

No feature is a research item. A research item has to be listed in every scenario's research lists, and points would lock fun away. Instead each one shows by the park's age in months or by a fact about the ride or stall. Both are saved today, so nothing new is saved and nothing is hidden again once it shows, except where a ride's own fact is gone (a demolished ride takes its buttons with it). The sandbox, the scenario editor and the track designer show everything from the start. When a month-based feature shows, the news says it once at that month's start: "New to try: {feature}. {where}." (news kind: park).

| Feature | Shows | Where it shows |
|---|---|---|
| F1 Look (paint) | from the start | "Look" in ride, stall and scenery panels |
| F21 Train styles | from the start | "Cars" on a coaster's Look page |
| F6 Name sign | from the start | no button: every tracked ride has one |
| F11 Scenery that reacts | from the start | no button: tap a fountain, lamp or windmill |
| F12 Sign with your own words | from the start | General scenery list |
| F7 Park records | when the first tracked ride passes its test | news line, then "Records" under Park |
| F2 Mild, Normal, Wild | month 2 | ride panel, Operation |
| F9 Recipes | month 2 | stall panel |
| F23 Tables and parasols | month 2 | Paths list, after the bench |
| F26 Awning and neon signs | month 2 | Walls list. Posters come with their theme, as theme items do today |
| F3 Ride music | month 3 | ride panel |
| F22 Today's special | month 3 | stall panel |
| F24 Signposts | month 3 | Paths list |
| F25 Drinking fountains | month 3 | Paths list |
| F10 Misters | month 4, or from the start in the warm coast and dry heat climates | Paths list, next to the queue screen |
| F8 Second counter | month 4 | stall panel |
| F4 Ride extras | when that flat ride has been open a full month | that ride's panel |
| F20 Track effects | when that tracked ride has passed a test | the piece card in the track builder, and "Effects" in the ride panel |
| F27 Coaster extras | when that tracked ride has been open 3 months | that ride's panel |
| F5 Overhaul | when that ride is 24 months old (year 3) | that ride's panel |

So in the first 8 minutes the player sees only Look, which changes nothing in the game, and the scenery that reacts by itself. By the end of the first hour (month 8) every month-based feature has shown, about one new thing every 8 minutes. Ride extras, track effects and coaster extras come on their own schedule, ride by ride, each one in the panel of a ride the player already knows.

Tests. A park in month 1 shows no Music button and month 3 does; a sandbox shows it from the start; a flat ride open 7 days shows no Extras and at 8 days (one month) it does; the news names a feature once, at the start of its month only; a park in the dry heat climate lists the mister in month 1.
