# Coaster Prairie Tycoon: game design

Design document. Owner of this file: game-designer.

This is the source of every rule in the game. Numbers that are pure balance live in the files under docs/design/ and are cited by section, for example "ECONOMY 4.2". Where a number appears here, this file is its only home.

| File | Holds |
|---|---|
| docs/DESIGN.md | Every rule, every non-money constant for guests, time, weather, staff, research and the park rating |
| docs/design/RATINGS.md | The excitement, intensity and nausea model, the scenery bonus, the guest-facing appeal value |
| docs/design/ROSTER.md | Stats for every ride, coaster type, stall, shop, facility and scenery piece |
| docs/design/ECONOMY.md | Money: costs, prices, fair price formulas, wages, research cost, loans, marketing, park value |
| docs/design/SCENARIOS.md | The tutorial and the 20 campaign scenarios |

All numbers in all five files are starting values for balance. They will change after soak and bot data and playtests. Each tuning pass goes in a dated file in docs/design/.

## 1. Conventions

1.1 Units are SI. Lengths in meters (m), speeds in m/s, accelerations in g (1 g = 9.81 m/s²), temperatures in °C, times in seconds (s) of game time unless a section says otherwise.

1.2 Money is stored as whole cents in 64-bit integers. It is shown as dollars with two decimals, for example $1,234.50. The dollar sign is a display choice only.

1.3 Needs, happiness and the park rating are integers. Ride ratings are stored as integers in hundredths (6.25 is stored as 625).

1.4 Any rule that draws a random number uses the simulation's seeded generator (section 6.6). "Chance p per second" means one draw on the entity's update tick each game second.

1.5 Words. "Ride" means any attraction guests board or enter, including coasters. "Tracked ride" means a ride built piece by piece with the track builder. "Flat ride" means a ride with a fixed footprint placed in one go. "Stall" sells food or drink. "Shop" sells items to keep. "Facility" is a restroom, first aid room, cash machine or information kiosk. "Path item" is a bench, bin, lamp or queue screen fixed to a path tile.

1.6 Data-driven content. Every ride, coaster type, stall, shop, facility, path item and scenery item is a data definition (its fields are the columns of its ROSTER table) plus a mesh builder. Rules in this document act on definition fields (category, covered, allowed modes, breakdown types, need effects, scenery value and so on). Where a rule names items (the phase lists in section 23, the pump fault list in 9.10, the tracked rides in 10.9, the item groups in 16.5), the names say which items carry that field value today; the code reads the field, never the name. Adding a flat ride is one definition and one builder.

1.7 Ties, order and distance.
- Ties. Whenever a rule picks the best, nearest, highest, first or top n of several candidates and two or more tie, the lower id wins. For tiles the lower y wins, then the lower x. For path nodes the lower node id wins.
- Order. Any set or map (rides ridden, staff lists, job lists, award checks) is walked in ascending id order. A weighted random pick lists its candidates in ascending id order and uses one draw.
- Distance. "Within n tiles" means a square: |dx| ≤ n and |dy| ≤ n in tile coordinates. "Walking distance" means path tiles along the path network (7.21). "In a straight line" means the distance between tile centers. A rule says which one it uses; with no word, it is the square.
- Layers. A path node, guest or object is on the surface layer unless it is below the terrain surface (5.9), when it is on the underground layer. Rules about surroundings ("within 2 tiles on the same level") count only the same layer.

## 2. Vision and pillars

2.1 Vision. The player builds and runs a theme park on a tile grid. They shape land, lay paths, build coasters piece by piece and place flat rides, stalls and scenery. Guests arrive, walk, queue, ride, eat and think out loud. The player reads them and fixes what is wrong. The game is fully offline, free and private, and it plays well on a phone and on a PC.

2.2 Pillars.

| Pillar | What it means in rules |
|---|---|
| Building is the toy | Track building, terrain and scenery are fun on their own. Sandbox and the track designer exist for this. Building works while paused. Undo is generous (21.2). |
| The park explains itself | Every number the game uses has a visible reason: guest thoughts, the "why" lines on ride ratings, the park rating breakdown, the monthly statement one tap from the main screen. |
| Short goals, long parks | A scenario always has a next small goal (milestones, 20.4). A five minute session can finish one. A two hour session can finish a short scenario. |
| Fair and honest | No premium currency, no real-time waiting (research takes game time only), no network. Difficulty comes from the map, the money and the objective, never from hidden rules. |
| Deterministic | Same seed and same inputs give the same park. Nothing reads the real clock. |

## 3. How it plays

3.1 Minute to minute. The player alternates between three loops.
- Build loop (seconds to minutes): place paths, a ride, a stall, scenery; build a coaster piece by piece; run its test; read its ratings and "why" lines; adjust; open it; set its price.
- Watch loop (seconds): follow a guest, tap them, read their thoughts and needs; tap a ride to see its queue, wait time, income and reliability; look at the park thought summary to see what most guests feel.
- Manage loop (once per game month, about 8 minutes at 1x): read the monthly statement, change prices, hire or train staff, set research, take or repay a loan, start marketing.

3.2 A five minute phone session. The player opens the app and lands in the saved park (Continue card). The game opens paused. They read the last month's summary, tap one milestone, build one ride or fix one problem, run 4x for two to three game months, and close the app. The app saves on pause (21.1). At 4x, five minutes is about 2.5 game months.

3.3 A two hour PC session. The player plays one scenario from start to finish or most of the way. Typical scenarios run 2 to 5 game years (group D runs to 58 months). A game year is 96 minutes at 1x and 24 minutes at 4x, so a scenario takes about 50 minutes to 2 hours at 4x and 3 to 8 hours at 1x. With a mix of speeds and paused building it fills one to three sessions of this length.

3.4 What we leave out on purpose.
- No card packs, no premium currency, no wait timers, no online features, no accounts, no ads, no in-app purchases.
- No finances buried in menus. Cash is always on the main screen. One tap opens finance. The monthly statement is never more than two taps away.
- No guest deaths, injuries or gore. Crashes end in smoke, a stopped train and guests going home shaken (9.12).
- No real world brand names. No ride names that are a maker's trademark (ROSTER 1.3).
- No pools, water slides, animals, safari rides, spline track or curved paths before 1.0 (section 24).

## 4. Modes

4.1 Campaign. 20 scenarios in four groups of five plus the tutorial (SCENARIOS). Each has a map, starting money, available and researchable content, an objective with a deadline and milestones. Group unlock rules are in 20.6. After a scenario is won the player may keep playing that park with no objective.

4.2 Sandbox. The player picks:
- map size: 32, 48, 64, 80, 96 or 128 tiles square;
- terrain preset: flat, rolling hills, lake, river valley, island, or mountain (generated from a seed the player can see and change);
- climate (16.1);
- money: on or off;
- research: everything available, or research from scratch;
- admission: entrance fee, ride prices, or both;
- starting cash and maximum loan when money is on.

With money off there is no ledger. Building, hiring and running cost nothing. Guests have unlimited cash, pay nothing, and never refuse a ride or item for price. Price controls and the finance screen are hidden. Everything else (needs, ratings, breakdowns, weather, staff work) runs the same. Sandbox has no objective and no loss condition. All land in the map is owned.

4.3 Scenario editor. The player makes a scenario in five steps:
1. Map: size, terrain tools free of cost, water, surface paint, trees and scenery, land ownership per tile (owned, for sale with a price, not available), park entrance position and the public road to it. The road is laid with the path tool in a road style (flat pieces and 2 m per tile slopes, elevated where needed, 5.7). The gate's 3 tiles must be flat. The editor refuses to save until the road joins every arrival point to the gate.
2. Pre-built park (optional): any paths, rides, stalls, shops, facilities, path items and scenery placed with the normal tools. Tracked rides are built with the track builder or placed from a saved design; they are stored in the scenario file as their pieces, measurements and ratings, like a design (4.4). The editor can also set:
   - per ride: state (Open, Closed, Broken, needs test), age in months, condition C, operating settings, and price as an amount or as a multiple of its fair price applied when the scenario loads;
   - per stall or shop: price as an amount or as a multiple of its fair price;
   - per path item: broken or working;
   - litter: a total count and a seed; the editor scatters it over path tiles when saving, and the file holds the count per tile;
   - staff: kind, training level, patrol zone and duties; they start at the entrance;
   - guests at start: a count, and the share of them that start lost. At load the game spawns them with the normal rules (7.3) from the scenario seed, places each on a path node drawn uniformly, gives each a time in park drawn uniformly from 0 to half its max visit, and starts the lost timer (7.15) for the given share, lowest ids first;
   - the entrance fee as an amount or as a multiple of the fair entrance value at load.
   Pre-built objects count in park value at their list cost (13.7).
3. Content: each ride type, coaster type, track feature, stall, shop, facility and scenery theme is set to Available, Researchable or Not in this scenario. Researchable items take an order (15.4).
4. Rules: starting cash, starting loan, maximum loan, loan interest rate, admission mode, guest cash range, climate, start month, starting park rating, guest limit (at most 2,000), and the objective with its deadline and up to five milestones (section 20).
5. Name, short description, difficulty label (1 to 5). Test play, then save.

Player-made scenarios are stored as validated JSON in the app's own storage. They appear in the Scenario editor screen under "My scenarios", where the player can play, edit, copy or delete them. There is no import, export or sharing. They do not count toward campaign unlocks.

4.4 Track designer. A free building field: a flat 64 by 64 map (so a design up to 55 tiles long fits), with terrain and water tools, no money, no guests, every coaster type and tracked ride and every track feature available. The player builds a tracked ride, runs tests, reads ratings and saves the design. A design stores: name, ride type, the piece list (relative to the station), train settings (cars, trains, operating mode, lift and launch speeds, brake speeds), the measured statistics and ratings from its last passed test, its footprint box and its height span. Scenery is not saved with a design.

Saved designs live in the app's own storage, no import or export. In any park mode the ride build menu shows "Saved designs" for each ride type. Placing one shows a ghost of the whole layout. The player can rotate it in 90 degree steps and move it. It can be placed only if every tile is owned, nothing collides, the ride type and every piece family it uses are available in this park, and the player can pay the full cost (built pieces plus trains at this park's prices). Placing it is one build action for undo. The placed ride needs a normal test run before it opens; its ratings are recomputed in place because scenery, tunnels and water nearby differ.

The game ships two built-in designs per coaster type, marked "Built-in" and not deletable. They and the named pre-built layouts in SCENARIOS (for example "gristmill_wood") are made in Phase 4 by the game-designer driving the track designer through the autopilot bot's command interface, since an agent cannot build by hand. The lead schedules that bot work in Phase 4. A data test checks each layout's ratings against the value SCENARIOS states, within 0.30.

## 5. The world

5.1 Coordinates. x runs east, y runs south, z runs up. Tile (x, y) covers x from 4x to 4x+4 m and y from 4y to 4y+4 m. A map is W by H tiles with 32 ≤ W, H ≤ 128. Campaign maps are square. Heights are integer meters.

5.2 Terrain.
- Terrain is a grid of (W+1) by (H+1) corner heights, shared between neighboring tiles. Each corner height is an integer from 0 to 64 m.
- The four corners of one tile may differ by at most 4 m from each other.
- A tile is flat when its four corners are equal. A tile is a path slope when two corners on one edge are at h and the two on the opposite edge are at h+2.
- Each tile has a surface paint: grass, short grass, sand, dirt, rock. Paint is cosmetic except grass (12.2, mowing). The player paints owned tiles by dragging (22.4), at the price in ECONOMY 2.3; the scenario editor paints any tile for free.
- z = 0 is bedrock. Nothing is built below 0.

5.3 Terrain tools (Phase 3). The player selects an area of corners and drags up or down. Each drag step raises or lowers every selected corner by 1 m. Tools: raise or lower, level (set all selected corners to the height of the first one touched), smooth (move each selected corner 1 m toward the mean of its neighbors). When a change makes a tile break the 4 m rule, neighboring corners outside the selection move by the least amount that restores it, spreading outward one ring of corners at a time; within a ring, corners are processed by lower y, then lower x (1.7). Every corner that moves, selected or pushed, costs money per meter moved (ECONOMY 2.3).

An edit is refused as a whole if any moved corner is on a tile that is not owned, or if the new surface would pass through the clearance box of any built object (5.8), or if a moved corner touches a tile with an object resting on the ground (a ground-level path, ride, stall, facility or scenery item, except the map's own trees and plants, which the edit clears, 5.8). Objects on supports above the new surface and tunnels below it do not block the edit.

5.4 Water.
- Each tile has either no water or a water level w (an integer in m). The tile is underwater where the terrain is below w. A tile counts as a water tile when w is greater than its lowest corner.
- The water tool (Phase 3) raises or lowers w by 1 m for the selected tiles. Raising fills the selected tiles only. A water body is a 4-connected group of water tiles with the same w.
- Guests, staff, paths at ground level, rides and stalls cannot stand on water tiles. Paths and track may cross water on supports with their underside at least 1 m above w.
- Boat hire rides (rowing boats, swan pedal boats) need a water body of at least 24 tiles. Their station is a dock on the shore. Bumper boats, log flume, river rapids and splash boats carry their own water in their own pool or channel and do not need terrain water.
- Water costs money per tile per meter of level change (ECONOMY 2.3).

5.5 Land.
- Each tile is Owned, For sale (with a price per tile set by the scenario), or Not available.
- The player builds, paints and edits terrain only on owned tiles.
- The land tool (Phase 3) buys any for sale tile. Land cannot be sold.
- The owned area is drawn with a fence on its border.
- Outside the park there is a public road from one or more map edge arrival points to the park entrance. Guests appear at an arrival point, walk the road and reach the gate. The road is made of path pieces in a road style laid by the scenario (4.3), so it follows the path rules in 5.7. It is not owned and cannot be edited in play.

5.6 Park entrance. One per park, 3 tiles wide and 1 tile deep, placed by the scenario on owned land at the end of the public road. Guests pay the entrance fee here (7.4). Leaving guests walk out through it. The park has an Open or Closed switch at the entrance. While Closed no guests arrive; guests inside stay until they choose to leave.

5.7 Paths and queues.
- A path piece occupies one tile at a deck height z. It is either flat, or a slope rising 2 m across the tile toward one of four directions.
- Two path pieces on neighboring tiles connect when their touching edges are at the same height. A flat piece at z connects to a flat piece at z or to the low end of a slope starting at z.
- A tile may hold more than one path piece at different heights if the clearance boxes do not overlap. Path clearance is from z to z+3 m above the deck.
- A path with its deck 1 m or more above the terrain is elevated and gets supports. A path below the terrain surface is a tunnel path (5.9).
- Path styles: gravel, paved, brick, boardwalk, and one style per scenery theme. Style is cosmetic. Cost differs (ECONOMY 2.2).
- A queue piece is a path piece of the queue kind. It connects to at most two neighbors: other queue pieces, one ride entrance, one ordinary path. Guests enter a queue only to join that ride's line. A queue that is not connected to a ride entrance is a dead end and guests never enter it.
- An area filled with path tiles (a plaza) is legal. Every tile in it is a junction. This matters for getting lost (7.15).
- Path items attach to path tiles: up to 4 per tile, one per edge. Benches, bins, lamps go on ordinary paths. Queue screens go on queue tiles.

5.8 Clearance. Every built object has a clearance box per tile it touches: a z range from bottom to top. Two objects conflict when they share a tile and their z ranges overlap. Scenery may occupy a quarter tile or a tile edge (walls), and conflicts are checked per quarter or edge. Each ride definition and coaster type gives its clearance (ROSTER). Track supports are drawn by the art code and do not block building. Height marks and a clearance preview show conflicts before the player commits (22.3).

The map's own trees and plants. Placing a flat ride, a stall, a ride entrance or exit, a path or queue, a track piece or a scenery item, or raising, lowering, leveling or smoothing land or changing the water level, clears every tree and small plant the scenario put on the map that is in the way, in the same action. In the way means the test that would otherwise refuse it: a clearance box it would overlap, a tile whose ground the edit moves, or a tree the new water would reach. A raised path or track that passes over a tree's crown leaves it standing. Only trees and plants the scenario placed clear this way. Anything the player planted, props, landmarks and everything built still refuse. The preview says how many trees go before the tap. A cleared map tree gives no refund and costs nothing (ECONOMY 2.6), and one Undo brings back the build and the trees together, at no charge (21.2). A saved design clears its way in the same way (4.4).

5.9 Underground (Phase 3).
- Paths, queues, track, stations, ride entrances and exits, stalls and facilities may be built below the terrain surface, as long as their clearance box is at or above 0 and entirely below the surface. Where an object crosses the surface the game draws a tunnel portal.
- Flat ride bodies cannot go underground.
- Underground pieces cost more (ECONOMY 2.4).
- Underground objects count as covered for rain (16.4).
- The view has an underground toggle (22.1).

## 6. Time

6.1 Tick. The simulation advances in fixed ticks. 20 ticks make one game second. Every rate in this document is per game second unless it says otherwise. Physics may substep inside a tick (10.4), but the tick is the unit of game state.

6.2 Calendar.

| Unit | Length | At 1x |
|---|---|---|
| Tick | 1/20 game second | 0.05 s |
| Second boundary | every tick whose number is a multiple of 20 | 1 s |
| Day | 1,200 ticks | 60 s |
| Month | 8 days = 9,600 ticks | 8 min |
| Year | 12 months, January to December, 96 days | 96 min |
| Light cycle (Phase 5) | 10 days = 12,000 ticks, its own count (16.6) | 10 min |

- Dates show as "Day 3 of April, Year 2". Each scenario sets its start month; the default is March of Year 1.
- There is no time of day and no clock. The word "hour" names no game unit anywhere in the design files. Light and dark come from the light cycle (16.6), which is not tied to the day.
- Durations show in game minutes and seconds, the calendar only in the date (6.3).
- Ride capacity is counted per month (9.6): riders a ride can carry in 9,600 ticks of motion.

6.3 Two time scales, said plainly. Motion is real speed: a guest walks 1.0 m/s, a coaster runs at its physical speed, a carousel turns for 60 s. The calendar is compressed: a day lasts 60 s. So a guest's visit lasts 18 to 36 game minutes of motion, which is 18 to 36 days on the calendar. This is normal for the genre and the UI hides it by showing visit time in minutes and the calendar only in the date. "Game minute" means 60 game seconds of motion; it is used only for durations, never for dates.

6.4 End of period processing, in this order, at the tick that ends the period:
1. End of day: weather and temperature for the next day (16.3), park rating update (17.1), daily samples for graphs and awards, ride and staff daily charges (ECONOMY 6), inspection due checks, the thought summary (8.3).
2. End of month (after the end of the day that closes it): loan interest, research month charge, marketing month charge and campaign expiry, monthly statement close, park value sample, objective and milestone checks, autosave (21.1).
3. End of year (after the end of the month that closes it): awards (17.3), yearly statistics reset, ride age counters (already counted in months).

6.5 Order inside a tick. Player commands queued for this tick, in the order given; rides and trains (by ride id); guests (by guest id); staff (by staff id); arrivals; economy accrual; end of period processing. Each guest and staff member runs its needs and decision update once per game second, on the tick where (tick number mod 20) equals (its id mod 20).

A guest's or staff member's position is defined on every tick, but nothing is computed per tick to get it. Movement is stored as a segment: from point A at tick t0 to point B at tick t1, along one path graph edge. The position at any tick t between them is the straight interpolation from A to B at (t − t0) / (t1 − t0). The simulation acts for a guest only at its once per second update, when a segment ends, when a timer ends, or when a ride unloads it. Every rule in this document is written to need only those moments; 7.22 lists how each "surroundings" rule is served without scanning other guests or tiles.

6.6 Determinism. One master seed per park. Each system draws from its own stream seeded from the master seed and a fixed system number, so adding a system does not shift the others. Nothing reads the real clock, the frame time, an unseeded random source, or the camera. Money, needs, happiness and ratings are integers. Every player action is a command stamped with the tick it applies on, so a replay of the commands rebuilds the park exactly.

The brief allows guests far from the camera to update less often if the determinism test still passes. Camera position is not a game input, so a camera-dependent update rate would make replays differ. This design keeps every guest on the same staggered once-per-second schedule and recommends no camera-based update rate. Rendering may skip drawing far guests freely.

6.7 Speeds. Pause (0 ticks per real second), 1x (20), 2x (40), 4x (80). The real time driver turns elapsed real time into a whole number of ticks to run. If a frame cannot run them all, the game runs slower; ticks are never skipped or merged. At most 8 ticks run per rendered frame.

6.8 Building while paused. Every build, demolish, price, staff, finance, research and marketing action works while paused and takes effect at once. Effects that need time (a test run, a staff member walking) start when time runs. The test run button while paused queues the test and shows "Test starts when the game runs".

## 7. Guests

7.1 Guest record. Every guest has these fields from Phase 2, even where a later phase first uses them, so saves do not change shape.

| Field | Type and range | Notes |
|---|---|---|
| id | integer | unique per park, never reused |
| name | string | first name from a word list plus a last initial |
| state | enum | 7.2 |
| position, facing, deck height | tile and offset | |
| goal | enum and target id | 7.7 |
| cash | cents | |
| spent | cents | total spent this visit |
| hunger, thirst, restroom, nausea | 0 to 1000 | 0 is fine, 1000 is worst |
| energy | 0 to 1000 | 1000 is fresh |
| happiness | 0 to 1000 | 1000 is happiest |
| thrill class, i_lo, i_hi | enum, hundredths | 7.3 |
| nausea class | enum | 7.3 |
| price tolerance τ | percent, 90 to 140 | 7.3 |
| patience | seconds, 150 to 400 | 7.9 |
| max visit | seconds, 1,080 to 2,160 | 7.17 |
| arrived at | tick | |
| items | bit set plus held food or drink id | 7.12 |
| rides ridden | map ride id to count, capped at 255 | |
| thoughts | last 5, each with id, subject id, tick | section 8 |
| lost timer, stranded timer | seconds | 7.15 |
| atm uses | 0 to 2 | 11.6 |
| leave reason | enum | 7.17 |
| voucher | none or campaign id | 14.3 |
| group id | 0 means alone | Phase 5, 7.18 |
| age band | child, teen, adult | all adult until Phase 5 |
| vip | none or VIP id | Phase 5, 7.19 |

7.2 States. Arriving (on the public road), At gate, Wandering, Walking to goal, Queuing, Riding, Using (stall or facility), Sitting, Being sick, Leaving, Gone. A guest in Gone is removed at the end of the tick.

7.3 Generation. When a guest spawns, draw in this order:
1. Arrival point: uniform among the map's arrival points.
2. Cash: uniform whole dollars in the scenario's guest cash range, stored in cents.
3. Thrill class and intensity range:

| Class | Share | i_hi drawn uniform in | i_lo |
|---|---|---|---|
| Timid | 15% | 2.50 to 4.50 | 0.00 |
| Moderate | 35% | 4.50 to 7.00 | 0.00 |
| Keen | 35% | 7.00 to 8.80 | 1.00 |
| Daredevil | 15% | 8.80 to 9.90 | 2.50 |

4. Nausea class:

| Class | Share | Highest ride nausea accepted | Nausea gained per point of ride nausea |
|---|---|---|---|
| Low | 30% | 3.50 | 120 |
| Medium | 40% | 5.50 | 90 |
| High | 20% | 7.50 | 65 |
| Very high | 10% | 9.90 | 45 |

One ride at a guest's own limit adds about 420 to 500 nausea in every class (3.50 × 120 = 420, 5.50 × 90 = 495, 7.50 × 65 = 488, 9.90 × 45 = 446).

5. Price tolerance τ (percent) = 90 + 50 × (cash − cash_min) / (cash_max − cash_min), rounded down. Richer guests accept higher prices. If the range is a single value, τ = 115.
6. Patience: uniform 150 to 400 s.
7. Max visit: uniform 1,080 to 2,160 s (18 to 36 days).
8. Needs: hunger uniform 100 to 400, thirst 100 to 400, restroom 0 to 300, nausea 0, energy 800 to 1000, happiness 600 to 750.
9. Items: park map with chance 10%. Umbrella with chance 40% if it is raining at spawn, else 5%.
10. Name.

7.4 Arrival and the gate.
- Guest capacity. G_cap = 50 + the sum over open rides of the ride's guest slots:

| Ride category (ROSTER) | Slots |
|---|---|
| Coaster | 80 + 15 × E |
| Thrill | 50 + 8 × E |
| Gentle | 40 + 8 × E |
| Water | 50 + 8 × E |
| Transport | 40 |

E is the ride's excitement rating (RATINGS 10, not the appeal value). Each ride's slots are the smaller of the table value and three quarters of its capacity per month (9.6), rounded down to a whole number. A ride open for fewer than 3 months counts its slots × 1.3, rounded down.

Why three quarters of the capacity: guests walk, eat and sit between rides, and in the probes of 2026-12-24 a guest rode about 1.2 to 1.4 times a month (480 s), while the rides ran at 30 to 50% of what they could carry. A ride that can carry c riders a month keeps about 0.75 × c guests busy. So a ride cannot add more guests than it can serve, and a coaster reaches its full slots only with enough trains. Example: a junior coaster with one train of 8 seats and an 82 s cycle carries 480 × 8 / 82 = 46 riders a month, so it gives 34 slots, not 132. With 3 trains and blocks that let them run every 27 s it gives about 106. (Until 2026-12-24 this was half the capacity. That held the dearer thrill rides under the gentle ones: a $16,000 free fall tower gave 34 slots, a $2,500 hedge maze 54.)

- Arrival rate in guests per day: λ = G_cap × f_rating × f_season × f_weather × f_market × f_awards × f_crash × f_night / 25. The 25 is the typical visit length in days, so in steady state the park holds about G_cap × (the factors) guests.

| Factor | Value |
|---|---|
| f_rating | 0.2 + park rating / 1000 (17.1). |
| f_season | 16.2 |
| f_weather | 16.4 |
| f_market | ECONOMY 10.2, 1.0 with no campaigns |
| f_awards | 1 + 0.10 × (positive awards held) − 0.10 × (warnings held), clamped 0.7 to 1.3 (17.3) |
| f_crash | 0.85 for 2 months after a crash with riders, else 1.0 |
| f_night | 1.0 until Phase 5. From Phase 5: 0.8 during the night phase of the light cycle (16.6), 0.9 if a fireworks show is scheduled that night, else 1.0. Averaged over a light cycle this is about 0.93. |

- Crowding. If guests in park > G_cap, λ × 0.5. If guests in park > 1.5 × G_cap, λ × 0.2. If guests in park ≥ the guest limit (scenario value, at most 2,000), λ = 0.
- Integer path. Every factor is held as an integer in thousandths (f_rating = 200 + rating; f_season from 16.2 computed in thousandths; and so on). λ_m, the rate in thousandths of a guest per day, starts as G_cap × 1,000; it is multiplied by each factor in the order of the table, dividing by 1,000 with integer division after each multiplication; then the crowding multiplier is applied the same way (500 or 200); then it is divided by 25. λ_m is recomputed at every second boundary (6.2).
- Spawning uses a deterministic accumulator: each tick add λ_m to it; while it is at least 1,200,000 (one guest, in thousandths, times 1,200 ticks per day), spawn one guest and subtract 1,200,000.
- The gate. A guest arriving at the gate compares the entrance fee with the fair entrance value F_entry (ECONOMY 4.3). If fee > F_entry × τ / 100 the guest turns back; the park counts "turned away at the gate: price" for the month. Otherwise the guest pays (or uses a free entry voucher, 14.3) and enters. A guest arriving when the park rating is 800 or more gets thought T52.

7.5 Needs. Each need updates once per game second.

| Need | Change per second | Seeks a fix at | Urgent at | Fixed by |
|---|---|---|---|---|
| Hunger | +0.8 | 500 (chance 2% per second) | 700 (always) | food (ROSTER 7) |
| Thirst | +1.0; × 1.4 at 26 °C or more; × 1.7 at 32 °C or more | 500 (2%) | 700 | drinks, some foods |
| Restroom | +0.3, plus each drink's restroom value | 600 (3%) | 750 | restroom: set to 0 after 10 s |
| Energy | walking −0.4 (× 1.3 at 32 °C or more), queuing −0.2, riding 0, sitting +4.0 | 300 or less (2%) | 150 or less | bench |
| Nausea | −0.6 (−2.0 while sitting) | 600 (3%) | 750 | first aid (set to 0 after 10 s), bench |

Rules that change needs at events:
- Ride exit: nausea + round(ride N × the nausea class's gain per point). Energy −40 for a ride with I ≥ 5.00, else −10.
- Example of the nausea scale: a Medium guest rides a ride with N 5.00 (+450), walks and queues for 200 s (−120), and rides it again (+450). Nausea is 780, so its sick chance is (780 − 650) / 3,000 = 4.3% per second (7.14). One such ride, or several gentle rides, never makes a guest sick: a junior coaster with N 1.43 adds at most 172.
- Eating or drinking: apply the item's need effects (ROSTER 7) when the guest finishes it, 20 s after buying. A guest with nausea ≥ 400 who eats gains +100 nausea.
- All needs are clamped to their range after every change.

Fractional rates are kept exactly: each need is stored in thousandths internally (0 to 1,000,000) and shown as the integer part.

On the way to a ride a guest turns aside for a need at its seek level only when the fix is nearer than the ride. It fixes the need as it leaves the ride instead (7.7). An urgent need turns it aside wherever the fix is.

7.6 Happiness. Clamped 0 to 1000. Changes per second:

| Condition | Per second |
|---|---|
| Each of hunger, thirst at 700 or more | −0.5 (−1.0 at 900 or more) |
| Restroom at 750 or more | −0.5 (−1.5 at 900 or more) |
| Energy at 200 or less | −0.5 |
| Nausea at 600 or more | −0.5 |
| Queuing longer than patience | −0.5 |
| Outdoors in light rain without umbrella | −0.3 |
| Outdoors in heavy rain or storm without umbrella | −0.6 |
| 3 or more litter, or any vomit, within 2 tiles on the same level | −0.3 |
| A broken path item within 2 tiles | −0.2 |
| 36 or more guests in the 3 by 3 tiles around | −0.2 |
| Scenery value within 2 tiles of 30 or more (18.4), while happiness < 900 | +0.2 |
| Within an entertainer's radius (12.5) | +0.5 × the entertainer's level factor |
| Within a queue screen's reach while queuing (11.7) | +0.1 |
| On an unlit path at night (Phase 5, 16.6) | −0.3 |
| None of the negative rows apply and all needs are fine (hunger, thirst, restroom, nausea under 500 and energy over 300), while happiness < 750 | +0.1 |

Event changes:

| Event | Change |
|---|---|
| Ride exit, ride intensity within [i_lo, i_hi] | +(20 + 8 × E_app) |
| Ride exit, ride intensity below i_lo | +(10 + 4 × E_app) |
| Ride exit with nausea 700 or more after the ride | −30 more |
| Food or drink finished | +15 |
| Souvenir bought | +30 |
| Hot drink finished at 10 °C or less | +20 more |
| Any thought with a happiness value (section 8) | that value, once when the thought fires |

E_app is the ride's appeal excitement (RATINGS 13).

Crowding starts at 36 guests in the 3 by 3 tiles (24 until 2026-12-24), because at 24 the walkers near the stalls and hubs of an ordinary, well run park of 300 guests paid 15 to 40 happiness a month for nothing they did wrong (docs/design/tuning-2026-12-24-mood.md); a park that packs four guests on every tile still pays.

7.7 Decisions. A guest decides at these points: entering the park; finishing a ride, stall, facility or bench; finding a goal closed, full or unreachable; every 30 s while Wandering; and every 10 s while Walking to goal, but then only to switch to an urgent need.

Order of choice at a decision point:
1. If any leave condition holds (7.17), leave.
2. If any need is urgent, go to the nearest facility that fixes it (7.8). If several are urgent, pick by this order: restroom, thirst, hunger, nausea, energy.
3. If any need has reached its seek level, roll its chance; on success, go fix it. As the guest leaves a ride there is no roll: it goes to fix the need (the first in the order of step 2). In a group the leader counts a need when any member is at its seek level, with one roll for the group (7.18).
4. If cash is under $10.00 and the guest has atm uses left, go to a cash machine (11.6).
5. Choose a ride (7.8).
6. Otherwise wander.

The seek chances of 7.5 are per second (1.4): between decisions, a guest Wandering or Walking to a ride rolls step 3 at its once per second update, for each need at its seek level that its goal does not fix, and on success goes to fix it. On the way to a ride only a fix nearer than the ride counts: a stall, first aid room or bench that is a shorter walk from where the guest stands than the ride's line. Otherwise it walks on, rides, and fixes the need as it leaves (step 3). Without this a guest at its seek level turned round before it reached a far ride, at 2% a second, often again on the next try, and rides 30 to 50 tiles from the stalls lost about a quarter of their riders in a test park. A group's leader rolls for the group while it walks together; the other members do not roll. (Until 2026-12-24 the chance was rolled only at decision points, about once in 30 s, so guests at the seek level waited for the urgent level instead.)

Wandering: at each junction the guest picks uniformly among exits except the one it came from (dead ends allow turning back). Wandering guests pass stalls and shops and may buy on impulse (7.11).

7.8 Choosing where to go.

What a guest knows. A guest with a park map knows every ride, stall and facility. A guest without a map knows the stalls and facilities within 24 tiles in a straight line from where it stands, every ride it has ridden this visit, and every ride whose entrance is within 32 tiles plus 1 tile for each full meter of the ride's highest point above the ground at its entrance. Tall rides are seen from further away. For a tracked ride the highest point is the top of its built track; for a flat ride it is its height (its clearance in ROSTER). The distance is a whole number of tiles, worked out from the ride as it stands, so it changes when the track does and needs nothing saved. (Decided by the lead on 2026-12-24.) The base was 24 tiles until later that day, the same as for stalls. Low rides were then out of sight in over a third of all choices in a park whose tracked rides stood 30 to 50 tiles from the stalls: at 32 tiles a car ride, a story ride, a mini railway and a monorail there carried 91% more riders in their first month (77 to 147 over three seeds), and the parks with their rides close by did not change.

Nearest facility. "Nearest" means shortest walking distance on the path network, among known, open, reachable facilities of the right kind whose price the guest can pay. For food and drink, the guest scores each known stall: score = weather weight of its item (16.5) × variety (0.5 if it is the same item as the last food or drink, else 1) / (1 + d / 20), where d is walking distance in tiles. It picks the highest score; ties go to the lower stall id (1.7). For other facilities, ties in walking distance go to the lower id. If no stall is known, it wanders and after 60 s thinks T28 or T29.

Ride choice. For each known open ride r:
- Skip r if its intensity I > i_hi.
- Skip r if its nausea N is above the guest's nausea class limit.
- Skip r if the guest's nausea is 400 or more and N ≥ 3.00.
- Skip r if it is open-air and it is raining: in light rain skip with chance 50% per ride per decision; in heavy rain or storm always skip. Covered rides are never skipped for rain (16.4).
- Skip r if the guest has crash fear of r (9.12).
- fit = 1.0 if i_lo ≤ I ≤ i_hi, else 0.5 (I below i_lo).
- novelty by times ridden this visit: 0 → 1.0, 1 → 0.6, 2 → 0.35, 3 or more → 0.15.
- W = the ride's current expected wait in seconds (9.6). d = walking distance in tiles.
- score = (1 + E_app) × fit × novelty × ad / ((1 + d / 30) × (1 + W / 300)), where ad is 1.5 if the ride has an active ride advertising campaign and the guest arrived during it, else 1.0.

Take the three highest scores; a tie for a place goes to the lower ride id (1.7). If the best is under 0.5, wander instead. Otherwise pick one of the three at random with chance proportional to score, using one draw over the three in ride id order.

Guest thoughts about rides they skip: at its once per second update, a guest standing within 3 tiles of the entrance of a ride it would skip for intensity has chance 5% for thought T04 (or T05 if I > 9.90); for nausea, chance 5% for T06. Each fires at most once per ride per visit. Each tile keeps the list of ride entrances within 3 tiles (7.22).

7.9 At the ride entrance and in the queue.
- When the guest reaches the entrance it checks, in order: the ride is open (else T12, decide again); the price: if price > fair ride price × τ / 100 (ECONOMY 4.2), it refuses with T07 and decides again; the wait: if W > patience it refuses with T09; the queue is full (9.6) counts as a refusal with T09.
- Otherwise it joins the queue. The guest pays when it boards (9.4), not when it joins.
- In the queue the guest counts its wait. Patience is multiplied by 1.4 if a working queue screen covers its tile and by 1.3 if an entertainer is within radius (both apply, capped at × 1.8). When wait > patience the guest thinks T11 once. When wait > 1.5 × patience it leaves the queue, thinks T10, loses 60 happiness and decides again.
- If the ride breaks down while the guest is queuing, it thinks T13. If the ride closes, the queue empties and guests think T12.

7.10 Riding. On boarding the guest pays the price (ledger: ride tickets; a free ride voucher pays nothing, 14.3) and sits through the cycle. At the exit it applies the ride exit rules (7.5, 7.6), increments the ride count, and thinks one of: T01 if E_app ≥ 6.00 and fit is 1.0; T03 if fit is 0.5; T02 otherwise. If the price paid was 60% or less of the fair price it also thinks T08. If the ride has an on-ride photo section and a linked photo booth, the guest may buy a photo (11.5).

7.11 Buying. A guest that reaches a stall or shop on purpose checks price against the item's fair price (ECONOMY 4.4): refuse if price > fair × τ / 100, with thought T30. Otherwise it pays and the transaction takes 2 s (the stall's serve_s, ROSTER 7). Impulse buys: when a guest's movement segment ends on the path node that a stall or shop faces, it rolls once for that stall (stalls in id order if several face the node), at most once per 60 s per stall:

| Item | Chance per pass | Condition |
|---|---|---|
| Park map | 25% | has no map |
| Umbrella | 40% | raining and has no umbrella |
| Balloon | 6% | has no balloon |
| Hat | 4%, or 10% if sunny and 24 °C or more | has no hat |
| Sunglasses | 3%, or 10% if sunny and 24 °C or more | has no sunglasses |
| T-shirt | 3% | has none |
| Plush toy | 2% | has none |
| Any food or drink | 5% × the item's weather weight | hunger or thirst 300 or more, and holds no food or drink |

All impulse buys also need enough cash and price ≤ fair × τ / 100. A refused impulse buy makes no thought.

7.12 Items carried. At most one of each: park map, umbrella, balloon, hat, sunglasses, T-shirt (worn), plush toy, ride photo, one held food or drink, one empty container. Souvenirs are kept until the guest leaves. The umbrella opens in rain (no rain penalty while walking outdoors). Food and drink are consumed over 20 s while walking, then become an empty container if the item has one (ROSTER 7).

7.13 Litter and vomit.
- Holding an empty container, the guest checks at each once per second update for a working bin that is not full on a path tile within 3 tiles on its layer (the lowest bin id if several; each tile keeps its list of bins within 3 tiles, 7.22). If one exists, the container goes in it. If none, it carries the container up to 60 s while looking (30 s until 2026-12-24), then drops it on its current path tile as litter.
- A full bin overflows: a container dropped into it becomes litter on that tile.
- Litter on a tile is a count, at most 10 per tile; more litter on a full tile goes to the nearest path tile with room on the same layer: the smallest square ring that has one, then lower y, then lower x (1.7).
- When a guest sees 3 or more litter, any vomit or an overflowing bin within 2 tiles, chance 2% per second for T34, T35 or T36 (whichever applies, first in that order).

7.14 Sickness. A guest with nausea 700 or more has chance (nausea − 650) / 3,000 per second to be sick. It stops for 3 s (state Being sick), leaves one vomit on its path tile (or the nearest path tile), nausea −400, happiness −80, and thinks T26 about the last ride it rode. Guests at 600 or more think T25 once per 120 s. Being sick is shown as a guest bending over with a small green cloud. Nothing more graphic.

7.15 Getting lost and being stranded.
- Wrong turns. At a junction (a path tile with 3 or more connected exits), a guest walking to a goal takes a uniformly random wrong exit with chance 10% if it has no park map, 2% if it has one. Plazas are made of junctions, so guests stumble in big plazas and mazes of paths.
- Lost. When a guest starts walking to a goal it records the walking distance D in tiles. If it has not arrived after 3 × D × 4 + 60 seconds, it is lost: it thinks T44 (or T45 for a ride), loses 40 happiness, drops the goal, wanders for 30 s, then decides again. Guests count as lost for the park rating (17.1) while their lost timer runs, and for 30 s after.
- Unreachable goals. A guest never picks a goal it cannot reach.
- Stranded. If a guest has no walking route to the park entrance for 60 s (for example, the player deleted the path it stood on or cut off its island), park staff lead it out: it is moved to the entrance path tile, thinks T46, and loses 50 happiness. If the guest stood on a tile that lost its path, it first moves to the nearest path tile within 3 tiles at the same deck height; only if none exists does the stranded timer start. This rule keeps any guest from being stuck for more than one game day.

7.16 Vandalism (Phase 3). A Walking or Wandering guest with happiness under 250 has chance 0.2% per second to break one working path item on its tile (a bench, bin, lamp or queue screen; chosen uniformly), unless a security guard's deterrence radius covers the tile (12.4). A broken item does nothing. Guests within 2 tiles think T37 (chance 2% per second) and lose happiness (7.6). Handymen repair broken items (12.2); each repair costs half the item's build price (ledger: repairs).

7.17 Leaving. Checked each second, in this order; the first that holds sets the leave reason:

| Reason | Condition | Thought |
|---|---|---|
| Crash | was riding a train that crashed | T15 |
| Unhappy | happiness < 150 for 60 s in a row | T55 |
| Restroom | restroom reaches 1000 | T57 |
| Tired | energy ≤ 100 | T24 |
| Out of cash | cash < $3.00 and (no atm uses left or no known reachable cash machine) | T50 |
| Visit over | time in park ≥ max visit | T54 if happiness ≥ 600, else T55 |
| Rain | heavy rain or storm, outdoors, no umbrella: chance 0.2% per second | T40 |

In a group of two or more (7.18) one member reads the visit length and the rain for everyone: the first grown-up in the group's order (the leader while it is a grown-up), or the first member when there is no grown-up. When it goes, the next one takes over. Every other member leaves on its own visit length only when that has run twice over, so no group stays for ever. An unhappy member does not send its group home while the group's mean happiness is 150 or more and nobody in it is sick (nausea 750 or more counts as sick); its 60 s count starts again.

A leaving guest walks to the park entrance and off the map along the road. It makes no more decisions and buys nothing. If it is in a queue it leaves the queue. If it is on a ride it leaves at the exit.

7.18 Guest groups (Phase 5). On when the scenario sets "groups": true (SCENARIOS 26.7); off means everyone arrives alone.
- At spawn, a group is drawn: alone 30%, couple of adults 25%, family 25% (two adults and one to three children, equal chance), teens 20% (two to four teens). A group shares one group id and arrives together, but it uses one arrival per member: a family of four takes four of the day's arrivals, so arrivals are the same with groups on or off. (Guest time in the park is within a few percent of the same with groups on or off, because one member holds the group's leaving clocks (7.17); docs/design/tuning-2026-12-24-groups.md.) The first member is the leader.
- Children: i_hi drawn from Timid or Moderate only; nausea class Low or Medium only; cash 0 (the adults pay for them); height band "small", which some rides refuse (ROSTER rides have a "small riders" flag: no for most thrill rides and big coasters).
- Teens: thrill class Keen 50%, Daredevil 30%, Moderate 20%; cash drawn between 60% of the park's minimum guest cash and 60% of its maximum.
- Groups split up at rides, as families do. The members who would take a ride on their own limits (i_hi, nausea limit, queasy, small riders) go on it; the others wait at the exit (state Sitting if a bench is near). A member thinks T61 once it has waited 30 s. A child never waits without a grown-up (an adult or a teen) and rides only with one aboard. When every grown-up would ride and a child would wait, one grown-up stays: the one who waited out the fewest rides, then the one the ride suits least. If no split keeps those rules, the group does not ride and the leader chooses something else. Price counts the same way: a member who finds the price too high (judged by whoever pays for it) waits, and when a payer cannot pay for everyone, the children it pays for stay off first (last first), then the payer. At a stall such a member does not buy and waits by the stall. Only a member who needs it goes to a counter, by the seek levels of a guest alone, with free hands for food and drink (a restroom when its need is at the seek level, first aid when it feels sick, a shop item it does not have; the cash machine is for the leader). A leader who turns a price down remembers that as a guest alone does, even when the others go on. A ride's novelty in the leader's choice (7.8) counts the rides of the members who would go on it.
- The leader picks the ride most members enjoy. In the ride score (7.8) the fit is the group's: each member who would ride counts 1000 when the ride reaches its i_lo and 500 when it is tamer, each member who waits counts 0, weighted and divided by the whole group's weight. A member's weight is 1, plus 2 for each ride in a row it waited out (at most 4 counted), and goes back to 1 when it rides. So over a visit each member gets its turn.
- The group regroups at the exit before the next decision. Nobody is lost for good. The others keep waiting while a member is in a line, aboard or at a counter (a breakdown or a closing ends that on its own). If the exit cannot be reached (a cut path), the group meets at the park gate. If 300 s pass and a member still apart is none of those, the group meets where that member stands.
- The group pays together from the adults' cash. Needs are per member; the leader decides for the most urgent need in the group. First aid is for whoever needs it; the cash machine is for the leader.
- A group leaves together. One member holds the group's clock: the first grown-up in the group, or the first member if there is none. Only it reads the visit length and the rain (7.17). Any teen or adult may start the trip home for the other reasons, but a member unhappy long enough to leave takes the group home only when the group's mean happiness is under 150 (the mark a guest alone leaves at) or a member is sick (state Sick or nausea 750 or more); otherwise its count starts again. A member without the clock still leaves once its own visit has run twice its length, so no group stays for ever. A child who wants to leave does not, on its own, make the group leave. A crash on a ride a member is on sends the whole group home.
- Simplifications: followers do not stop when sick, and only the leader gets the reward for watching fireworks (19.4).
- Groups board the same vehicle when there are enough seats; otherwise the next vehicle.

7.19 VIP guests (Phase 5).
- A VIP visit can be set by a scenario at a date, and otherwise happens at most once per year when the park rating has been 650 or more for a full month (chance 25% at each month end that qualifies).
- The game announces the VIP 2 days ahead with three demands drawn from this list, each fitted to the park's content: ride a ride of a given category with E ≥ x; eat or drink a given item; find no litter within 2 tiles of any path tile the VIP stands on for the whole visit (checked at each once per second update from the dirt counter, 7.22); wait no more than 120 s in any queue; watch a fireworks show (only if a show is scheduled for a night that starts inside the VIP's visit, 16.6).
- The VIP is a normal guest record with vip set, a large cash budget, max visit 1,800 s (30 days, so the visit always spans at least two night phases), and no price refusals. The VIP panel shows the three demands and their status.
- All three met: "VIP praise", f_market gains +0.25 for 2 months, and the scenario may count it as a milestone. One or two met: nothing. None met: f_market −0.10 for 1 month.

7.20 Park-wide guest numbers shown in the guest panel: guests in park, arrivals today, left today by reason, turned away at the gate today, average happiness, average cash, average time in park, guests lost now, the thought summary (8.3).

7.21 Pathfinding requirement. Guest choices in 7.8 need the walking distance from a guest to many destinations. No guest runs a full path search per tick. The design assumes one distance field per destination (each ride entrance, stall, facility and the park exit) over the path graph, rebuilt only when the path network or that destination changes, and read in constant time per step. The sim-engineer owns the structure. Walking distance is counted in path tiles; a slope tile counts as 1. Guests follow the field downhill, with the wrong-turn rule of 7.15. When two neighbors have the same distance, the lower node id wins (1.7).

7.22 How surroundings rules are served. No rule needs work for every guest on every tick, and the once per second update never scans tiles or other guests. Each rule below reads one stored value that the world updates only when something changes. Happiness, surroundings, weather, night, cheer, scenery and chance thoughts run every other second instead, each guest on its own beat, with every amount and chance doubled so the totals stay the same; needs, waiting, sickness, leaving and choosing still run every second (added 2026-12-23, to save time on phones). Guests watching a fireworks show end their watch within a second after it ends, each on its own beat, not all in one tick.

| Rule | Stored value | Updated when |
|---|---|---|
| Litter and vomit within 2 tiles (7.6, 7.13, T34, T35, VIP demand) | per tile and layer, over the 5 by 5 window around it: the dirt total (litter + 3 × vomit, the same weighting as 17.1) and the vomit count. "3 or more litter, or any vomit" is dirt total ≥ 3. T34 fires when dirt total − 3 × vomit count ≥ 3, T35 when the vomit count ≥ 1. The VIP demand "no litter" needs a dirt total of 0. | litter or vomit is dropped or swept (25 tiles change) |
| Overflowing bin within 2 tiles (T36) | per tile and layer: count of overflowing bins in the window | a bin fills or is emptied |
| Broken path item within 2 tiles (7.6, T37) | per tile and layer: count in the window | an item breaks or is repaired |
| 36 or more guests in the 3 by 3 tiles (7.6, T47) | per tile and layer: guests over the 3 by 3 window. A guest counts on the tile of the path node it stands on or is walking toward. | a guest starts a new segment, enters or leaves the park |
| Scenery value within 2 tiles (7.6, T38) | per tile and layer: sum of s over the 5 by 5 window (18.4) | scenery, gardens or grass length change |
| Entertainer radius (7.6, 7.9, T48) | per tile: count of entertainers whose square covers it, kept per training level | an entertainer starts a segment onto a new tile (its old and new squares change), or is hired, fired or trained |
| Security deterrence (7.16) | per tile: count of guards whose square covers it | as for entertainers |
| Queue screen reach (7.9, T49) | per queue tile: covered by a working screen | a screen is built, breaks or is repaired |
| Lit path at night (16.6) | per tile: count of working light sources within 2 tiles | a lamp, ride, stall, shop or facility is built, removed, breaks or is repaired |
| Covered for rain (16.4) | per tile and layer: roof or tunnel flag | roofs or tunnels change |
| Ride entrances within 3 tiles (T04 to T06) | per tile: list of ride entrances | a ride entrance is placed or moved |
| Bins within 3 tiles (7.13) | per tile and layer: list of bins | a bin is placed or removed |
| Crash nearby (T16) and show running (19.4) | one park record each: the event's tick and its tile set | the event starts |

- A guest compares its own stored flags with the current value to fire "entered" thoughts (T48) once.
- Crash fear (9.12) needs no list: a guest has crash fear of a ride if its arrival tick is at or before the ride's last crash with riders plus 2 months.
- Park-wide numbers (7.20, the park rating in 17.1, award samples in 17.3) are running totals: the sum of happiness, the count of lost guests, the count of guests by state, each updated when a guest's value changes.
- Events that touch many guests at once (a ride breakdown touching its queue, a ride closing) touch only the list that ride already keeps.

Every rule in sections 7 to 19 fits this list. None needs a per tick scan of guests.

## 8. Thoughts

8.1 Rules.
- A guest keeps its last 5 thoughts, newest first, each with a thought id, a subject (ride, stall, item or nothing) and the tick it fired.
- The same thought id with the same subject does not fire again for that guest within 120 s.
- A thought's happiness value is applied once when it fires (7.6).
- Placeholders: {ride} is the ride's name, {item} the item name, {price} the price as shown, {object} a path item name (bench, bin, lamp, queue screen).
- Thought texts are UI strings and go through the translation table like every other string.

8.2 The thought list.

| Id | Trigger | Text | Happiness |
|---|---|---|---|
| T01 | Ride exit, E_app ≥ 6.00 and intensity in range | {ride} was amazing! | 0 |
| T02 | Ride exit, other cases in range | I enjoyed {ride}. | 0 |
| T03 | Ride exit, intensity below i_lo | {ride} was a bit tame. | 0 |
| T04 | Passing a ride too intense for this guest (7.8) | {ride} looks too intense for me. | 0 |
| T05 | Passing a ride with I > 9.90 (7.8) | {ride} looks far too wild. Nobody would ride that. | 0 |
| T06 | Passing a ride above this guest's nausea limit (7.8) | Just looking at {ride} makes me feel queasy. | 0 |
| T07 | Refused a ride for price (7.9) | I'm not paying {price} for {ride}. | −10 |
| T08 | Paid 60% or less of the fair ride price (7.10) | {ride} is great value. | +10 |
| T09 | Refused a ride because the line is too long or full (7.9) | The line for {ride} is too long. | −5 |
| T10 | Left a queue after 1.5 × patience (7.9) | I've waited too long for {ride}. I'm giving up. | 0 (the 60 loss is in 7.9) |
| T11 | Waited longer than patience in a queue (7.9) | This line for {ride} is moving so slowly. | −10 |
| T12 | Found the ride closed, or the queue was closed (7.9) | {ride} is closed. What a shame. | −10 |
| T13 | The ride broke down while queuing or riding (9.10) | {ride} has broken down. | −15 |
| T14 | Skipped a ride for crash fear (9.12) | I don't trust {ride} after that crash. | 0 |
| T15 | Was riding a train that crashed (9.12) | I was on {ride} when it crashed. I'm going home. | set to 0 |
| T16 | Within 10 tiles of a crash (9.12) | Did you see what happened on {ride}? | −20 |
| T17 | Hunger reaches 700 | I'm hungry. | 0 |
| T18 | Hunger reaches 900 | I'm starving! | −10 |
| T19 | Thirst reaches 700 | I'm thirsty. | 0 |
| T20 | Thirst reaches 900 | I'm so thirsty! | −10 |
| T21 | Restroom reaches 750 | I need a restroom. | 0 |
| T22 | Restroom urgent and no restroom known for 60 s | I can't find a restroom anywhere! | −20 |
| T23 | Energy falls to 300 | My feet hurt. A bench would be nice. | 0 |
| T24 | Leaving: energy ≤ 100 (7.17) | I'm worn out. Time to go home. | 0 |
| T25 | Nausea at 600 or more (once per 120 s) | I feel a bit queasy. | 0 |
| T26 | Was sick (7.14) | Ugh. I shouldn't have gone on {ride}. | 0 (the 80 loss is in 7.14) |
| T27 | Energy urgent and no free bench known for 60 s | I wish there were somewhere to sit down. | −10 |
| T28 | Hungry and no food stall known for 60 s | I can't find anything to eat. | −10 |
| T29 | Thirsty and no drink stall known for 60 s | I can't find anything to drink. | −10 |
| T30 | Refused an item for price (7.11) | {item} costs too much here. | −10 |
| T31 | Paid 60% or less of an item's fair price | {item} was a bargain. | +10 |
| T32 | Finished food while hunger had been 500 or more | That {item} was delicious. | +5 |
| T33 | Bought a souvenir | I love my new {item}! | 0 (the 30 gain is in 7.6) |
| T34 | Saw 3 or more litter within 2 tiles (7.13) | This path is covered in litter. Where are the bins? | −5 |
| T35 | Saw vomit within 2 tiles (7.13) | Yuck. Somebody was sick here. | −10 |
| T36 | Saw an overflowing bin within 2 tiles (7.13) | The bins here are overflowing. | −5 |
| T37 | Saw a broken path item within 2 tiles (7.16) | Someone has smashed the {object}. | −5 |
| T38 | Scenery value of 30 or more within 2 tiles (chance 2% per second, once per 300 s) | This part of the park is beautiful. | +10 |
| T39 | On an unlit path at night, Phase 5 (chance 2% per second, once per 300 s) | It's too dark around here. Where are the lamps? | −5 |
| T40 | Outdoors in rain without umbrella (chance 2% per second, once per 300 s); also the leave thought for rain | It's raining and I'm getting soaked. | −5 |
| T41 | Opened an umbrella when rain started | Good thing I brought my umbrella. | +5 |
| T42 | Temperature 28 °C or more, outdoors (chance 1% per second, once per 600 s) | It's so hot. I could do with a cold drink. | 0 |
| T43 | Temperature 8 °C or less, outdoors (chance 1% per second, once per 600 s) | Brr, it's chilly. Something hot to drink would help. | 0 |
| T44 | Became lost walking to a stall or facility (7.15) | I'm lost. I should have bought a map. | 0 (the 40 loss is in 7.15) |
| T45 | Became lost walking to a ride (7.15) | I can't find {ride}. | 0 (the 40 loss is in 7.15) |
| T46 | Led out after being stranded (7.15) | I got stuck and someone had to show me the way out. | 0 (the 50 loss is in 7.15) |
| T47 | 36 or more guests in the 3 by 3 tiles around (chance 1% per second, once per 300 s) | It's really crowded in here. | 0 |
| T48 | Entered an entertainer's radius (once per 300 s) | That entertainer cheered me up! | +10 |
| T49 | Queuing under a working queue screen (once per visit per ride) | The screen helps pass the time. | +5 |
| T50 | Leaving: out of cash (7.17) | I've run out of money. | 0 |
| T51 | Wants something and cash is under $10.00 (once per 300 s) | I need to find a cash machine. | 0 |
| T52 | Entered the park with park rating 800 or more | I've heard great things about this park! | +20 |
| T53 | Paid an entrance fee of 60% or less of F_entry | Getting in here was good value. | +10 |
| T54 | Leaving: visit over and happiness ≥ 600 | What a great day. Time to go home. | 0 |
| T55 | Leaving: unhappy, or visit over with happiness < 600 | I'm not having any fun. I'm going home. | 0 |
| T56 | Watched a fireworks show, Phase 5 (19.4) | The fireworks were wonderful! | 0 (gain is in 19.4) |
| T57 | Leaving: restroom reached 1000 (7.17) | I really need a restroom. I'm going home. | 0 |
| T58 | Keen or Daredevil guest, 300 s in the park, no open ride with I ≥ 6.00 (once per visit) | I want something more thrilling than this. | −10 |
| T59 | Timid guest, 300 s in the park, fewer than 2 open rides with I ≤ 4.00 (once per visit) | There's nothing gentle enough for me here. | −10 |
| T60 | Bought an on-ride photo (11.5) | Great photo from {ride}! | +5 |
| T61 | Group member waiting at an exit for 30 s, Phase 5 (7.18) | I'm waiting for my group. | 0 |
| T62 | VIP announced arrival, Phase 5 (7.19), VIP only | I hope this park lives up to its name. | 0 |
| T63 | VIP demand met, Phase 5, VIP only | Very good. That's one thing done right. | 0 |
| T64 | VIP left with all demands met, Phase 5 | A splendid visit. I will tell everyone. | 0 |
| T65 | VIP left with no demand met, Phase 5 | I expected much better. | 0 |
| T66 | Used a first aid room | I feel much better now. | +20 |
| T67 | Used a restroom that charges a fee above its fair price (ECONOMY 4.4) | Paying that much for a restroom? Really? | −15 |
| T68 | Helped off a ride that stayed broken for 60 s (9.10) | Finally out of there. I was stuck on {ride} for ages. | −20 |

8.3 Park thought summary. The park keeps one bucket per day for the last 10 days. When a thought fires, the current day's bucket adds 1 to that thought id and 1 to that thought id with that subject. At each end of day the oldest bucket is dropped and the summary is rebuilt from the 10 buckets: for each thought id, how many times it fired in the park in the last 10 days. (The repeat rule in 8.1 stops one guest from counting the same thought and subject more than once in 120 s, so the count is close to the number of guests who had it.) The summary panel lists the 10 most common (ties to the lower thought id), each with its count, its text with its most common subject filled in (ties to the lower subject id), and a marker for good, neutral or bad (the sign of its happiness value, or neutral at 0, with T05, T07, T09 to T16, T18, T20, T22, T24 to T29, T34 to T37, T39, T40, T44 to T47, T50, T55, T57 to T59 always marked bad). Tapping a row lists the guests now in the park who have that thought among their last 5 (a view query made on the tap, not a simulation step). The marker is an icon and a word, never color alone.

## 9. Rides in operation

9.1 Parts of a ride. Every ride has: one or more stations (tracked rides) or a body (flat rides); one entrance and one exit per station; a queue line from the entrance; vehicles (trains, cars, boats, gondolas or seats); settings (price, operating mode, loading rules, inspection interval); and statistics.
- Entrance and exit are 1 tile each, placed on tiles touching the station platform or the flat ride footprint on the sides the definition allows. Each stands level with its station or ride. Where the ground on its tile is lower, flat or sloped, by at most 2 m at any corner, it stands on a plinth, which costs nothing extra. Ground higher than the station, or more than 2 m lower, refuses it. Nothing may be built under a plinth, and the ground under it does not change while it stands (decided 2026-12-30). The exit must connect to an ordinary path. The entrance should connect to a queue line; it may connect straight to an ordinary path, which counts as a queue of length zero.
- A ride cannot open without a connected entrance and exit for every station.

9.2 States.

| State | Meaning | Next states |
|---|---|---|
| Building | Placed but incomplete (track not closed, no station) | Closed |
| Closed | Complete, not running, no guests | Testing, Open, demolished |
| Testing | Running empty trains for its test (9.14) | Closed (fail or pass), Open (pass with "open after test" set) |
| Open | Running, taking guests | Closed, Broken, Crashed |
| Broken | Stopped by a breakdown, waiting for a mechanic (9.10) | Open (after repair), Closed |
| Crashed | A train crashed (9.12) | Closed, after the player clears it |

Editing track, changing the number of trains or cars, or moving the station requires the ride to be Closed. Any such edit marks the ride "needs test". Moving the whole ride (9.3) does not.

9.3 Placing. A flat ride is placed in one action on owned tiles with a free clearance box, rotated in 90 degree steps. A tracked ride is built in the track builder (section 10). A stall or facility is 1 tile with its serving side facing a path.

Moving a ride (decided 2026-12-30). A whole ride moves in one action, a coaster with all its track. Its first station, or a flat ride's corner, goes to the new place, turned in 90 degree steps, and a tracked ride may go higher or lower; everything else keeps its place relative to that. The ride must be Building or Closed and empty: nobody aboard or in line, not testing, broken, crashed, overhauled or waiting to be demolished. A boat hire does not move. The new place follows every rule of building there, and the ride's own old place never counts as in the way. Entrances and exits come along where they fit beside their station; where they do not, they are taken off and paid back, and the player places them again. Queues, paths and scenery stay where they are, so the queue is joined again. The ride keeps its name, colors, settings, history and its last test: the track is the same track, so its speeds and forces are too, and it needs no new test. A ride that has never opened moves for free. After that a move costs 10% of what the ride cost, in whole dollars. On top, the change in what its pieces and gates cost at the new place (taller or shorter supports, digging under the ground) is paid, or paid back as taking them away would be. One Undo puts it back exactly, money too, unless guests have ridden it since. An Undo never gives back more than the ride's moves took. A mechanic on the way to the ride, or inspecting it, leaves the job when it moves, and a guest who reaches the place where the line was chooses again.

9.4 Loading and dispatch. Each station has these settings:

| Setting | Options | Default |
|---|---|---|
| Leave when load reaches | any guest, 1/4, 1/2, 3/4, full | 1/2 |
| Minimum wait | 0 to 60 s, steps of 5 | 10 s |
| Maximum wait | off, 10 to 120 s, steps of 10 | 40 s |
| Leave if another train is waiting to enter | on or off (tracked rides with 2 or more trains) | on |

A vehicle at the station loads guests from the front of the queue, filling seats front to back, while the station's gates are open. Guests walk from the queue end to their seat, then all seated guests take 4 s together to lower restraints. It departs when the minimum wait has passed and either the load rule is met, or the maximum wait has passed with at least one rider, or the "another train waiting" rule triggers with at least one rider. A maximum wait of "off" still sends the vehicle after 120 s once someone is aboard, so riders are never held for good. Flat rides use the same rules for their single vehicle. Shows (cinema, circus) start on their schedule (9.5) whatever the load.

Boarding pays the price (7.10). Unloading happens at the same station on circuit rides, or at the exit platform on rides with separate unload (the definition says which). Unloading takes 3 s. The riders step off two a tick in seat order from its start, and the vehicle loads again only when the 3 s are up and every rider is off, so a full ride does not send everyone on their way in the same tick.

9.5 Operating modes. Each ride definition lists the modes it allows (ROSTER).

| Mode | Behavior | Settings |
|---|---|---|
| Circuit | Trains leave the station, run the full track, return to the same station | laps 1 to 3 (coasters and tracked rides) |
| Shuttle | Train runs forward to the end of the track, reverses, returns to the station | none |
| Launch circuit | Circuit with the train launched from a launch section | launch speed |
| Transport | Trains stop at every station in turn. Each station is a boarding point with its own entrance, queue and exit. A guest rides the full circuit (on the chairlift, up and back down) and gets off at the station where it boarded. Transport rides are attractions: they never carry a guest from one area to another, and guests never plan walking routes through them, so a guest is never left on land it cannot walk out of. The chairlift is the exception to stopping: its cable never stops, and guests step on and off moving chairs (10.9). | dwell 10 to 60 s (none on the chairlift) |
| Boat hire | Guest takes a boat on the water body, returns it at the dock | hire time 60 to 300 s |
| Race | Karts start together and run a set number of laps | laps 1 to 8 |
| Timed | Flat ride runs for a set time | duration within the definition's range |
| Power | Flat ride with a strength level | power 1 to 5 (default 3) plus duration |
| Walk-through | Guests walk through the attraction at their own pace | none; capacity is the definition's max inside |
| Show | Seats fill, the show runs on a fixed schedule | show interval within the definition's range |

9.6 Cycle, capacity, wait and queue size.
- Cycle time = loading + ride + unloading. The definition gives a typical cycle for flat rides; tracked rides measure it.
- Dispatch interval = the average time between the last 5 departures from the station, each gap less the time the vehicle stood in the station with no rider aboard; before 5 departures it is the cycle time divided by the number of trains. So a quiet ride keeps the capacity it would have when busy, and its slots (7.4) do not shrink because few guests came. For a tracked ride that has not run, the cycle time is its test lap time plus 30 s for loading and unloading.
- Capacity per month = 480 × seats per dispatch / dispatch interval in seconds, rounded down. 480 s is the motion in one month (8 days of 60 s). This is the number the ride panel shows and the slot rule uses (7.4). Example: a carousel with 30 seats and a 100 s cycle carries 144 riders a month. For walk-through rides, capacity per month = 480 × max inside / visit time.
- Expected wait W = ceil((guests in queue + 1) / seats per dispatch) × dispatch interval. For walk-through rides, W = 0 while fewer than max inside, else the average visit time × (queue + 1) / max inside.
- Queue capacity is 6 guests per queue tile. A full queue refuses new guests (7.9).
- Connect for me lays at most 12 new queue tiles (72 guests, about 240 seconds of waiting at 20 seats a minute, just under the median patience of 275). Past that the way goes on as ordinary path, which the exit may share.

9.7 Price. Each ride has a price from $0.00 to $40.00 in steps of $0.10 (ECONOMY 4.1). In parks with admission "entrance only", ride prices are fixed at $0.00 and hidden. A price change applies to the next guest who reaches the entrance. A new ride's price is set to its suggested price (ECONOMY 4.5: 90% of the fair price for this park's admission mode) when it is placed (flat rides) or when it first passes its test (tracked rides), unless the player has already set a price. So every guest accepts a new ride's price on its first day.

9.8 Age and popularity.
- A ride's age counts whole months from the day it first opened. Rebuilding track does not reset age. Demolishing and building new does.
- Age lowers the appeal excitement E_app that guests use for choice and for fair price (RATINGS 13). Older rides draw fewer riders and support lower prices. The ride's own E, I and N ratings do not change with age.
- New rides draw extra guests to the park for 3 months (7.4).
- Repeat riding lowers a ride's score for the same guest (novelty, 7.8).

9.9 Reliability, condition and inspection.
- Each ride definition has a base reliability R0 (percent, ROSTER). Current reliability R = R0 − min(8, 0.3 × age in months), rounded down. The loss stops after about 27 months: an old ride stays 8 points below a new one of its kind, so it breaks more often, but a park with enough mechanics keeps it running. (Until 2026-12-24 the most was 30 points, and a park run with care had a third of its rides broken by year 8.)
- Each ride has a condition C from 0 to 100, starting at 100. Each completed cycle (each train lap for tracked rides, each run for flat rides) lowers C by the definition's wear value (ROSTER, typically 2 to 4).
- At the end of each cycle, the chance of a breakdown is p = (100 − R) / 100 × (0.3 + 1.4 × (100 − C) / 100). For tracked rides with n trains, the chance per train lap is p / n.
- A ride does not break down in its first month open (8 days from its first opening, balance breakdown_grace_days). The chance is still drawn, so the other draws stay the same. A scenario's ride that starts with an age, and a ride after an overhaul, have no such month.
- Inspection interval is a per-ride setting: every 1, 2, 4, 8 or 16 days, or never. Default 4 days. When a ride's time since its last inspection or repair reaches the interval, it is due. A mechanic inspects it (12.3): the ride stays open, the mechanic works at the station for 15 s × the level time factor (12.6), and C returns to 100.
- Each ride's panel shows R, C as a bar, days since last inspection and breakdowns this year.

9.10 Breakdowns. When a breakdown happens, pick its type uniformly among the types the ride definition allows (ROSTER), but Brake fault only when C < 40 and the ride runs 2 or more trains.

| Id | Type | Applies to | Effect | Base repair time |
|---|---|---|---|---|
| B1 | Restraints stuck | rides with restraints | The vehicle at the station cannot leave. | 20 s |
| B2 | Station gates jammed | all rides with a station or entrance | Loading stops. Vehicles finish their cycle and wait. | 15 s |
| B3 | Vehicle fault | tracked rides | The train stops at the next block boundary or station and stays. Other trains hold at their next boundary. | 40 s |
| B4 | Lift stopped | tracked rides with a chain or cable lift | The lift stops. A train on it waits there. | 35 s |
| B5 | Launch fault | rides with launch sections | The launch fails; the train rolls back into the station safely. | 30 s |
| B6 | Power cut | flat rides | The ride stops mid-cycle and waits. | 25 s |
| B7 | Brake fault | tracked rides, 2 or more trains, C < 40 | The next brake or block brake the first train reaches does not slow it. If the block ahead is occupied, the trains collide (9.12). If not, the train runs on and the brake fault becomes a normal stop at the station. | 45 s |
| B8 | Pump fault | log flume, river rapids, splash boats, water coaster water sections | Boats in the channel stop where they are. | 35 s |

While Broken: no dispatches; guests on board stay seated (visible). After 60 s broken, staff help everyone still aboard off, wherever the vehicle stands (trains out on the track too): two riders a tick step off at the exit of the station they boarded at and think T68. The ride stays broken. When it is repaired the cycle finishes normally, with any vehicle out on its run coming back to the station empty; queuing guests think T13 and keep waiting under the patience rules; no new guests join because the ride is not Open. The park gets a notice. If no mechanic can reach the ride, the notice says so.

9.11 Repair. The breakdown calls the nearest mechanic who can respond (12.3). The mechanic walks to the ride's exit and works for the base repair time × the level time factor (12.6). Then C is set to 85 at level 1, 92 at level 2, 100 at level 3, and the ride returns to Open, or Closed if the player closed it in the meantime. A repair counts as an inspection: the interval of 9.9 starts again from it. (Until 2026-12-24 it was 70, 80, 90: a repaired old ride broke again before its next inspection fell due, and the mechanics never got to inspect.)

9.12 Crashes (Phase 3). Crashes happen only on tracked rides.
- Causes: a train runs off an open track end (only possible during a test, since a ride with an open end cannot open); a train enters a block that holds another train and they meet (after a brake fault, or a rollback into a following train); a train reaches the end of a station platform still moving faster than 2 m/s.
- What the player sees: the trains stop, a puff of smoke and sparks, the cars tip off the rail where they met. No injuries are shown or mentioned.
- During a test with no riders: the train is destroyed, its replacement cost is charged (ledger: repairs), the test fails. No other penalty.
- With riders: the ride state becomes Crashed. Riders are helped off by staff, think T15 and leave the park at once. Guests within 10 tiles think T16. The news says "{ride} crashed. Riders were checked by first aid staff and sent home." Penalties: the park safety part of the park rating is zero for 12 months (17.1); f_crash = 0.85 for 2 months (7.4); every guest in the park and every guest who arrives in the next 2 months has crash fear of that ride and will not choose it (T14 when passing).
- Clearing: the player taps Clear on the crashed ride. The destroyed trains are replaced at their cost (ledger: repairs) and the ride returns to Closed, needing a new test.
- Demolishing a crashed ride refunds it as a ride that has been open (ECONOMY 3), and undoing that demolish (21.2) brings it back crashed.

9.13 Closing, reopening and demolishing.
- Closing: no new guests join. Riders on board finish their cycle and leave by the exit. Queuing guests leave the queue (T12).
- Reopening: allowed at once if the ride has no "needs test" mark.
- Demolishing: allowed when Closed and empty. The game closes the ride and waits for it to empty first if the player asks. Refunds follow ECONOMY 3.

9.14 Test runs. Tracked rides need a passed test before opening and after any change in 9.2. Flat rides open without a test; their ratings come from their definition (RATINGS 12).
- The test runs all trains, empty, in normal game time. Each train must complete one full lap (or one full shuttle out and back) and return to its station.
- The ratings come from the first train's first lap (RATINGS 2).
- The test fails, with a message naming the piece where it happened, if: the track is not a closed circuit (circuit modes) or has no end stops (shuttle mode); a train stalls (speed under 0.1 m/s for 3 s anywhere except a station, a lift, a holding brake or a launch section); a train rolls backward across a piece boundary anywhere except on a launch section built to roll back (shuttle mode); a crash happens (9.12); a train goes faster than its type's top speed (ROSTER 2.1, 2.6); a lap takes more than 600 s.
- A failed test leaves the ride Closed with its fail reason shown and "needs test" still set. A passed test stores the measurements and ratings and clears "needs test". If the player ticked "Open after test", the ride opens.
- Changing scenery, tunnels or water near the ride does not need a new test. Its bonus is recomputed (RATINGS 9.6).
- The park engineer. After a failed test the player may change the track, or ask the park engineer to make it pass. The engineer runs the real test on a copy of the track, with the trains and blocks the park would run, and looks for the smallest and cheapest change after which the test passes. It tries, about in this order: a faster setting for the brakes or block brakes the train ran out of speed after; the chain at the foot of a climb the train rolled back on (the lift's drive, 10.1, takes it on to the top); brakes added on flat straights before the station, or before a piece where the train was too fast; brakes on the straights before the last hill home, set just fast enough to get the train over it; the lift or launch speed; fewer trains; a block brake whose drive tires push a slow train on along level track. When the train cannot get over an element, it swaps the element in the same tiles: a large loop for a medium one, a loop for plain track with an S-bend, a roll for plain track. A swap must fit like any piece built by hand (clearance, land, height, research), and the card names it. A speed is tried a step at a time, so it changes no more than it must. It keeps a change when the test gets further with it, takes it back when not, and tries the next. With several faults it mends one after another until the track passes. It never turns a force riders could stand into one they cannot (the limits of RATINGS 11). It runs at most 18 tests, or 400 seconds of tests in all; past that it stops and says what the player can do.
- A pass is not the end of the engineer's search while the ride suits few guests: under half of what the type's best ready design suits (the share the test card shows, RATINGS 12), at least 5% and at most 15%, and 15% for a type with no ready design. Within the same limits it goes on with changes that keep the layout: it leans flat curves that throw riders sideways into their turns (the curve becomes its banked form, and a plain straight on each side, two for the steeper lean, rolls the track in and out, all in the same tiles), adds trims on the level straights before curves still taken too fast, and tries the lift at its slowest and the launch halfway to its slowest. It keeps a change only when the test still passes and the ride suits more guests, or as many with intensity and nausea together at least 0.20 lower. When the limits run out, the plan is the best passing one so far. The card says before the player pays what the ride will rate after the change and how many guests it suits, so a ride that stays hard for reasons the change cannot reach (forces the player built in) is told honestly.
- The player may also ask the engineer to calm a ride that passed its test but suits fewer guests than that share, while the ride is closed. The same limits, price and Undo hold. A plan is offered only when the ride still passes and suits at least 10 points more guests than before, and at least 10%. Otherwise nothing is paid and the card says why. The offer is not made on the card of a ride the engineer has just changed. The player may always open the ride as it is.
- The engineer's card lists each change in plain words with the total price: the parts, less any refunds, plus a fee of 2% of what the ride cost to build, in whole dollars, at least $100 and at most $500, or nothing where money is off. Both go to ride construction (L20). The changes run as one action, and one Undo gives back everything, the fee too. The ride then needs its test, which passes. If the track or the money changed after the engineer looked, the change is refused with the reason, and the player asks again. The engineer charges nothing unless it found a change that passes. When it finds none, the card says what went wrong and what the player can do instead, for example "The train can't get over the half loop on piece 9. Build a higher hill before it, or take it out."

9.15 Ride panel statistics. Status; ratings with "why" lines (RATINGS 11); E_app; price and fair price; riders this month and last month; capacity per month next to riders this month; income this month, last month, this year; running cost this month; profit; age; R and C; breakdowns this year; queue length and W; for tracked rides, every measurement in RATINGS 2. Income, running cost and profit come from the ledger's monthly totals for this ride as the source (13.2): this month is the current month's running total, last month is the previous month's total, this year is the sum of this year's monthly totals.

## 10. Coasters and tracked rides

This section sets what is allowed and what it costs. The coaster-engineer owns piece geometry, the physics integration and the exact shape of every piece. Where an angle or size is stated here it is the working value; the coaster-engineer may refine it in Phase 1 and must report any change so this section and ROSTER stay in step. The 2 m per tile gentle slope is fixed by the lead.

10.1 Piece families. Every track piece belongs to one family.

| Family | Rule level description |
|---|---|
| Straight | Flat, 1 tile long. Also banked straights at each bank level (for S-bends and transitions). |
| Gentle slope | Rises or falls 2 m per tile (about 26.6 degrees). Includes flat to gentle transitions. |
| Steep slope | Rises or falls 8 m per tile (about 63.4 degrees). Includes gentle to steep transitions. |
| Vertical | 90 degrees up or down. Includes steep to vertical transitions. |
| Curve, tight | 90 degree turn inside 1 tile, unbanked (about 2 m radius). Added by this design for mouse, spinning, kart, car and dark rides. |
| Curve, small | 90 degree turn inside 2 by 2 tiles (about 6 m radius). |
| Curve, medium | 90 degree turn inside 3 by 3 tiles (about 10 m radius). |
| Curve, large | 90 degree turn inside 5 by 5 tiles (about 18 m radius). |
| Banked curve | Small, medium or large curve at bank level 1 (30 degrees) or bank level 2 (60 degrees), with bank transitions. |
| Leaning curve | Small, medium or large 90 degree curve in the same tiles as the flat curve, entering and leaving level and leaning into the turn inside the piece, to bank level 1 (30 degrees) or 2 (60 degrees), so it needs no bank transitions. Family multiplier 1.2 (flat curve 1.1, banked curve 1.3). For the types that can lean. Added 2026-12-26. |
| S-bend | Shifts the track one tile sideways over 3 tiles, flat or banked. |
| Helix | Banked curve of 180 degrees per piece that rises or falls at the gentle rate, medium or large radius. |
| Vertical loop | Full loop, entered and left flat in the same direction, 1 inversion. Sizes set by the coaster-engineer within the type's height limit. |
| Corkscrew | Half roll while turning 90 degrees and moving one tile sideways, left or right, 1 inversion. The track must start at least 1 m above the ground, so the riders clear it upside down. |
| Inline roll | Full 360 degree roll on a straight line, 1 inversion. The track must be at least 3 m above the ground. |
| Half loop | Half loop combined with a half roll, ends upright facing the other way and higher (up) or lower (down), 1 inversion. |
| Chain lift | A modifier on gentle, steep or vertical upward straight pieces. The chain pulls the train at the ride's lift speed. After the last chain piece the lift's drive takes the train on at the same speed over every piece that climbs or runs level, curved and banked ones too, until the track really goes down, and pushes it until all of the train is over the top. A dip of at most 6 m after the top, after which the track climbs higher than the train could get by itself, is carried through to the next top. The drive never slows a train, never pushes one rolling back, and stops at any piece with a modifier other than the photo and at any piece that turns riders over (loop, roll, corkscrew, half loop, overbanked turn). It costs nothing and is not drawn as chain. The chain's own end stays the block boundary (10.6). |
| Launch section | Flat straight pieces that speed the train to the set launch speed. |
| Brakes | Trim brakes. Slow a train to the piece's set speed, 0 to 30 m/s. |
| Block brakes | Hold a train until the next block is free, then release it at 2 m/s or the set speed. Bound a block (10.6). |
| Station | Platform pieces, 2 to 12 tiles per station. Stop the train, load and unload. Bound a block. |
| On-ride photo | A flat or gentle piece with a camera. At most one per ride. Enables photo sales (11.5). |
| Water section | Water coaster only: a trough piece in which the boat floats at low speed; gives a splash. Flat, gentle down, and splashdown. |

Bank levels are 0, 1 (30 degrees) and 2 (60 degrees). Each type allows a subset (ROSTER 2.3).

10.2 What a type may build. A piece is allowed when all of these hold:
1. The ride type allows the family (ROSTER 2.3 for coasters, ROSTER 2.6 for other tracked rides).
2. The family is available in this park: the type's core families come with the type; other inversion and special families need their track feature researched (15.3), and the scenario must not have set the feature to "Not in this scenario" (4.3).
3. No part of the piece is higher than the type's maximum height above the lowest point of the ride's track (ROSTER 2.1, 2.6).
4. The piece's clearance box does not collide (5.8), all its tiles are owned, and it stays inside the map.

How the builder shows a failure (UX 4.4, 4.9, 4.14, 4.21 lay these out):
- Rule 1 fails: the control or element is hidden, because this type can never build it. Its slot stays empty so the other controls do not move.
- Rule 2 fails: shown disabled, with the reason in words: "Needs research" or "Not available in this park".
- Rule 3 fails: shown disabled, with the reason and the numbers, for example "Too tall here: 26 m loop, 14 m left".
- Rule 4 fails: the ghost shows with the clearance preview, the reason replaces the first info line, and Build is disabled.
Only the display differs between the four cases; the check is the same command check (ARCHITECTURE 5.4) and the builder never builds a piece that fails any rule.

10.3 Type limits (values per type in ROSTER 2.1, 2.3 and 2.4, and for the nine other tracked rides in ROSTER 2.6): maximum height, top speed allowed in the test, lift speed range, launch speed range, cars per train range, seats per car and seat layout, maximum trains, bank levels, wear and reliability, clearance above and below the rail.

10.4 Measurement. The physics records, for the test lap of the first train, at the middle of the train: top speed, average speed (length / lap time), the largest and smallest vertical g in the rider's frame, the largest absolute lateral g in the rider's frame, airtime seconds, the number of drops and the largest drop height, inversions, length and lap time. Definitions are in RATINGS 2. The design needs g values that do not depend on the tick rate, so physics must substep. At 20 ticks per second a train at 40 m/s moves 2 m per tick, which is too coarse to sample g through a 10 m loop. Working assumption: physics runs 10 substeps per tick (200 Hz) and g values are averaged over a 0.25 s window before taking the max and min. The coaster-engineer confirms or changes this in Phase 1.

10.5 Stalls, rollbacks and crashes in operation. The same rules as the test apply when guests ride. A ride passed its test with empty trains; full trains are heavier but friction and drag scale so that the coaster-engineer must keep loaded and empty laps within 3% of lap time. If a loaded train stalls or rolls back in operation anyway, it is treated as breakdown B3 (vehicle fault) at that spot: no crash, a mechanic repairs it, the riders wait. Station tyres: the level pieces right after the platform carry a train at 2 m/s until the first piece that climbs, drops or carries a modifier, so a train never stands still before its lift (added 2026-12-24).

10.6 Block sections and multiple trains.
- Block boundaries are: each station's end, the top of each chain lift, each block brake piece, and each launch section's start when the launch can hold a train.
- A block is the track from one boundary to the next. A train may pass a boundary only if the block ahead holds no train. Otherwise it stops at the boundary and waits.
- Maximum trains = number of blocks − 1, and never more than the type's maximum trains. A boundary counts only where a whole train fits between it and the next counted one, the train in the station included, also across the end of the circuit. The first one after the station must be a train's length past the end of the platform, because a train that leaves passes every boundary but a launch until its last car is off the platform. The trains are put on these same places. A park of an older build with more trains than fit loses the extra ones on loading, says so, and pays their full price back. With one block (no lift, no block brake) the ride runs 1 train.
- Drive tires carry a train away from a block brake. On the level pieces after it, trims included, they push a slow train up to the release speed, at most 4 m/s and never faster than a trim's set speed. They stop at the first piece that climbs, drops or has another modifier, and at the station. They never slow a train and never push one past a held block.
- The builder shows the block count and the maximum trains as the player builds.
- Blocks apply to coasters only. The other tracked rides (10.9) keep vehicles apart by spacing instead: a vehicle stops when it comes within 8 m of the vehicle ahead and moves on when the gap opens; a vehicle waits at the station, and at the bottom of a lift, until the vehicle ahead has left the next drop's bottom piece. Their vehicle count is limited by ROSTER 2.6, not by blocks, and they cannot crash.

10.7 Costs. Cost of a tracked ride = the sum of its piece costs + support costs + vehicle costs. Piece cost = the type's track price per length unit (4 m of center line) × the family's multiplier × the piece's length in units (ECONOMY 2.5, ROSTER 2.1). Support cost = the type's support price per meter (ROSTER 2.1, 2.6) × the height of the rail above the terrain at the piece's middle × the piece's length in units. Underground pieces use the underground multiplier (ECONOMY 2.4) and need no supports. Each piece is charged as it is built. Undo and demolish follow ECONOMY 3.

10.8 Builder rules.
- A tracked ride starts with its station. Pieces are added at the build point at the end of the track, in either direction from the station.
- At most 600 pieces per ride. At most 4 stations for transport rides; 1 station for every other tracked ride.
- The circuit closes when the build point meets the other end of the station with matching position, direction, slope and bank.
- "Demolish last" removes the piece at the build point. Any piece can be removed with the demolish tool when the ride is Closed; that splits the track and moves the build point there.
- The builder shows, live: total cost, length, maximum height, block count, and a "train can reach here" estimate (simple energy check with friction, no g values). This is a help, not a test.
- Finish (Bart, 2026-12-28). The game completes a coaster from the open end, in one of three styles. Simple is always the default: the plainest way home, as a person would draw it. Long straights and few turns, all one way where it can, level or gently down, no hill it does not need and nothing for show, even when that takes a few more pieces. Where the search for such a way runs out of time, it takes the way Close circuit would. Gentle goes on from the open end as a calm ride, then home. Wild goes on as a thrilling ride, then home. For Gentle and Wild, "Another one" shows a different finish of the same style. Simple has one.
- Simple stays above the ground wherever a way there exists. It comes down to the station's level once and then stays level, with no dip or hill it does not need. A way home that goes into the ground (a tunnel mouth or deeper, where the park allows underground building) is used only when nothing else closes, and the screen says "Goes under the ground."
- Simple is calm as well as plain. Its way home pushes riders no harder than the player's own part does, or than any way home must (0.6 g sideways, 1.8 g into the seat, 0.2 g at the least), because the default finish should not be what keeps guests away. (Measured 2026-12-28 on 220 half built beginner coasters: in 52 it still lowers the share of guests, 65 before the trims and 55 before the brake run.) Where the train would take a piece of the way faster than that, trim brakes go on the straights right before it, and a flat curve leans into its turn where the type has leaning curves. Where the way starts with a turn the train takes too fast, the player's last straight gets a trim brake. Where that is not enough and the way is level up to that turn, a brake run goes on at the open end: up to four new straights with trim brakes set to the speed the turn takes calmly, and the way home is found again from the end of the run. That search looks half as long again as the one that found the way it replaces, 3,000 units of work at least, and then the run is given up; where only the last look found that way, it starts with the last look. The real test on the copy checks each change. A change stays only when more guests would ride, or as many with gentler forces. On a ride of more than one train, a change that is no calmer by the first train's lap is taken back then, without the rest of the test: whatever the other trains do, it would be taken back.
- Gentle levels the open end out, then goes on with a lead before the way home, laid by one of three plans of calm blocks: straights; hills the train crests at 4 m/s or more, or a low one with the chain on its climb where the train is too slow for any; dips where the track runs high; wide quarter turns, leaning or banked where the type has them, with trim brakes before a turn the train would take too fast; and a large helix, down where the track runs high, else up the chain first and down the helix. A block goes in only when every piece of it is allowed and fits as a way home must, passes over no path, ride, stall or other track at any height, keeps the train going and stays within the calm limits of the player's part, all by the speed guess, and sideways no harder than the ride with Simple's finish (0.35 g at least). A block that can not go in is left out. The lead starts with the brakes Simple's way home starts with, if any, and a train faster than 12 m/s gets a trim brake on the first straight of a block. It is laid as the ride will run, with the chain on the player's climbs where the finish puts it. The lead stops at about one and a half times the length of Simple's way home, 64 m at least, and the way home after it is as calm as the player's part alone. The finish adds 60 pieces at most.
- A Gentle finish is taken when its real test passes, it suits about as many guests as Simple's (2 points fewer at most, and never none where Simple's suits some), it is more exciting than Simple's, and it pushes riders past the calm limits no further than Simple's does, with about 0.05 g sideways or 0.08 g up and down to spare. Else the same plan with half its blocks, then the next plan read from its end, then the last plan turning the other way first. "Another one" starts from the next plan, so the first three never try the same lead; the next three turn the other way first. Each is the same every time. When none passes, the finish is Simple's, and the screen says so. When the park can not pay for any finish of the style that passes, the cheapest of them is shown. (Measured 2026-12-29 on the 220 half built beginner coasters, while the budget of work below still counted Simple's search: the first variant gives 124 a gentle finish and 96 Simple's, the second 133 and 87, the third 128 and 92, and every one passes its test. On the first variant's 124 the added part is a median 2.1 times as long as Simple's way home (1.3 to 3.2 for most), the ride is a median 0.14 more exciting (0.04 to 0.41 for most), and it suits as many guests as with Simple's finish, or on 6 of them up to 2 points fewer. A gentle finish takes a median 1.6 s on the dev PC, 3.0 s for 95 in 100, 4.8 s at most.)
- Wild levels the open end out, then goes on with a lead before the way home, laid by one of three plans: a climb on the chain, a big drop, a helix, airtime hills and an element; a climb with a wide turn at its top, a big drop, a fast turn, airtime hills and an element; a launch where the ride has one (else a climb and a drop), a fast turn, an element, airtime hills, a helix and the camelback. A climb goes up to 25 m, on steep slopes where the type has them (17 m where it has none), lower where the type's height limit or the land keep it lower; the height limit counts from the track's lowest rail, as the park does. A type with no chain climbs on its launch, or launches and goes on level where no climb goes in. A drop goes down as far as the ground allows. A train too fast for the foot of a climb or the top of a drop gets up to three trim brakes before it, as for an element. An airtime hill is the lowest one that lifts riders, up to three in a row. A fast turn is the tightest one that pushes riders no more than 0.9 g sideways by the guess. The elements are the type's own loops, corkscrews and rolls, only those allowed and unlocked in the park, and the guess takes the speed at each height of them, so a loop goes in only where the train gets over its top. A train too fast for an element that fits there gets up to three trim brakes on straights right before it, set to the fastest speed it takes the element at within the limits by the guess. Every block keeps within 1.2 g sideways, 4.0 g into the seat and -0.8 g out of it by the guess (-1.0 g at the top of a roll), fits as a way home must, and passes over no path, ride, stall or other track at any height. A block that does not fit is changed for another: the other hand, a large helix for a medium one, a fast turn for a helix, the camelback for an element. One that is in the way tries again two straights further on, once. The lead ends with up to ten trim brakes that bring the train down to 7.5 m/s for the way home, which often starts with a small flat curve: that is about what one takes within the warning limits. Its blocks leave four pieces for them, and more go in where the lead has room. Where no way home can start from the lead's end, it tries one trim fewer, down to none, and then loses its last block, until one can. The lead and its way home add 60 pieces at most, in one batch, and the lead leaves 8 of them at least for the way home.
- A Wild finish is taken when its real test passes and it is more exciting than Simple's by 0.25 or 4% of Simple's, whichever is less, and by 0.05 at least. It is no more than 0.20 less intense than Simple's and under 9.90, or no more intense than Simple's where Simple's is 9.90 or more. It suits some guests where Simple's does, and a quarter of them at least where Simple's would, were its way home no rougher than the player's part. Where Simple's suits fewer than a quarter of guests, it suits half of Simple's share at least, rounded up. Its own part stays within the warning limits. What the finish itself adds before it heads home has something wild in it: an element, the camelback, a launch, a drop of 10 m or more, or airtime. The same in the player's part or on the way home does not count. A candidate is not tested where the guess already rules it out: nothing wild in its lead and riders never lighter than 0.5 g on it, or a way home 1.5 g or more past the warning limits by the search's own walk of the train. Where the half of a plan would lay the same lead as the whole plan, it is not laid again. Where no lead of any candidate comes to a way home (the open end is boxed in), every candidate is laid again, once, with one more of the player's pieces off, while half the budget below is left at least. On the three variants 60 searches came to that round, and 10 of them found a wild finish in it. Of the passing ones of the first plan that has any, the clearly more exciting one is taken, or of two about as exciting (0.30 apart at most), the one that suits more guests. "Another one" starts from the next plan. When none passes, the finish is Simple's, and the screen says so. Where Simple's is already 9.90 intense or more, it says the coaster is wild enough as it is, not that no wild finish was found (plain_why). On the first variant that is 73 of the 113 that stay Simple's. The search still runs on such rides: Wild found its own on 25 of the 98 of them (24 to 31% on the three variants), so ending it at once would lose nearly a quarter of the wild finishes. It takes a median 1.6 s there, 2.6 s for 9 in 10. When the park can not pay for any wild finish that passes, the cheapest of them is shown. (Measured 2026-12-29 on the 220 half built beginner coasters: the first variant gives 107 a wild finish and 113 Simple's, and of the 122 that are under 9.90 intense with Simple's finish, 82 get one. On every second coaster, the second variant gives 56 of 110 and the third 46 of 110, and one of the three gives 58 of them. Every one passes its test. Of the first variant's 113 that stay Simple's, 73 are 9.90 intense or more already. Of the other 40, 11 have no candidate worth a test (no lead comes to a way home, or the guess rules each one out), 7 run out of the budget before a test passes, 13 would be too intense or suit too few guests, 6 have nothing wild in their lead and 3 are not enough more exciting. On the first variant's 107 the ride is a median 1.12 more exciting (0.27 at the least) and 1.06 more intense, and it suits a median 55% of guests where Simple's suits 88%. A wild finish takes a median 1.7 s on the dev PC, 3.2 s for 95 in 100 and 4.0 s at most. On the third variant it takes 4.6 s at most, on a boxed in coaster laid again with one more piece off.)
- Until a candidate of Gentle or Wild passes its test, each test of it is first guessed. The search walks a train round the finished copy from the first piece where it differs from Simple's finish, starting with the speed and the lap so far that Simple's test had there. The walk takes steps of half a meter on the track and of a twentieth of a second on the platform, and works out the ratings as the test would. A candidate the walk puts more than 0.10 short of the excitement the style needs is not tested: Wild by its excitement, Gentle by its excitement with no cut for forces past the warning limits, as calming its way home can take that cut off. Where the walk says the train stops or runs off the platform, the copy is mended as after a test that failed there, untested. So the guess decides what is not tested, and there it also picks the first mend. It never decides what is shown: every finish shown has passed its real test. (Measured 2026-12-29 on the 220 beginner coasters, with every test run as well: the walk's excitement was within 0.10 of the test's on 304 of 307 first tests of Wild and 291 of 294 tests of Gentle, and where it was not, it was too high, which only costs a test. No candidate it ruled out would have been taken. It rules out 80 of 352 tests of Wild and 21 of 349 of Gentle. Each of the 25 walks that said the train stops or runs off the platform was right, to the piece.)
- The search for a Gentle or Wild finish has a budget of work, counted in the search's own units and never by the clock: 60,000 of them for Gentle and 56,000 for Wild, for the style's own search, about 3.5 s at most on the dev PC. Three steps of the guess's walk count as one unit. Simple's finish is on the screen already when the player picks the style: it is handed over and not searched again, and its search does not count. When the budget runs out, the best finish of the style found so far is taken, else Simple's. (Measured 2026-12-29 on the 220 beginner coasters, Simple's handed over: Gentle's first variant gives 163 a gentle finish, 124 when the budget counted Simple's search too, in a median 0.8 s, 3.1 s for 95 in 100 and 3.6 s at most. The second and third give 89 and 90 of 110. Gentle runs out of its budget on 25 of the 220, all but one with no gentle finish found by then, and Wild on 33, 29 of them with no wild finish found by then.)
- "Another one" never shows a finish again. When every finish of the style it can find was shown, there is no other one, and the screen keeps the one it shows. Simple's finish stands in for Gentle or Wild only on the first search of the style.
- A finish puts in what the train needs to get round: the chain on a climb a train would stop on, the player's own or one of the finish's, and brakes on the way home where the train would come into the station too fast. Those go on the last straights of the way home, counting back from the station, as many at once as it takes: the speed the test found the train coming onto the platform at, less what each brake takes off by the speed guess, must come within what the platform can stop. Where not even every straight braked would do by that count, all of them go on, unless that would still leave the train well too fast: then a launched train gets a lower launch speed first, and a train with no launch to lower gets all of them for one test before a piece comes off. A launched train that still comes in too fast with every straight of the way home braked gets a lower launch speed as well. A launched train that never gets to the open end gets a higher one, where the type allows it, before any piece comes off.
- Where a turn inside the way home is too fast, the curve becomes one size wider. Else brakes go on before it where they all fit, else a wider curve or one that leans more takes its place, else fewer brakes.
- When no way home exists from the open end (boxed in, no room, pointing straight down, or a train that never gets past one of the player's pieces), the finish takes off the player's last pieces, as few as it must: one more at a time, or every piece from the one no train gets past. Where the search from an end runs out of time with no way found at all, the finish first takes quick looks, four at most: only the first look of the search, from the same end without drawing where the search drew, then from one piece further back each time. The first end it gets home from is searched in full. Where it gets home from none, the full searches go on from the first of them, as before. So it can take off a piece more than a full search would, where only a full search finds a way from an end before. (Ride 48 of the 220 beginner coasters, whose last three curves box its end in: the same finish, four pieces home with three of the player's off, in 43,384 units of work where it took 143,884.) The station never comes off. When there is no way even then, it says why and builds nothing.
- Before the player pays, the finish runs the real test on a copy of the finished track, trains and all, and shows what the ride will be: whether it passes, its ratings and the share of guests it suits. When a way home fails that test and nothing above mends it, the finish looks again with one more piece off, three times at most, and else offers the first way and says that it fails.
- A finish is one action and one undo: the chain, the launch speed, the pieces off and the pieces built. It keeps every rule of building by hand (land owned, paths, other rides, trees, height limits, the track's own clearance, research) and costs what its pieces cost, with no fee. It works a slice at a time over the frames and gives the same result however it is sliced. (Measured 2026-12-29 on the 220 beginner coasters, the search as it was and as it is run one after the other on the dev PC: Simple takes a median 0.54 s, 1.7 s for 95 in 100 and 3.6 s at most, where it took 0.69 s, 2.2 s and 5.3 s, with the same finish on every one. Five took more than 2 s. Three run two or four trains, and their test runs every train round: on the slowest, a family coaster with two trains, three tests take 2.8 s of its 3.6 s. One finds its way home only with the last look. One added a brake to its way home a test at a time, five times, none of them enough, before it took one more piece off, eight tests and 2.2 s; with the brakes counted it takes six tests and 1.6 s, and another that took five tests takes three, 1.3 s where it took 1.7 s, each with the same finish, as are all ten finishes of the three styles whose test or walk ran a train off the platform.)

10.9 Other tracked rides. Go-karts, car ride, the story ride (tracked dark ride), log flume, river rapids, splash boats, the miniature railway, the monorail and the chairlift use the same builder and the same cost rule (10.7) with their own families and limits: support price, maximum height, top speed for the test, lift speed, bank levels, clearance and vehicle limits are in ROSTER 2.6.
- Go-karts: flat, gentle slopes, tight, small and medium curves, station with a start line. Race mode. Karts drive themselves at up to 8 m/s, slower in curves.
- Car ride and story ride: flat, gentle slopes, tight and small curves. Powered cars at a set speed of 2 to 4 m/s. The story ride is covered (its track sits inside a show building drawn by the art code) and counts scenery placed inside its building at double value (RATINGS 9.2).
- Log flume, river rapids, splash boats: channel pieces in flat, gentle and steep drops, small and medium curves, a lift, and a station. Splash boats have no long slope piece; their big drop is the steep drop into the splash pool. The current carries boats at 2.5 to 3.5 m/s on the flat; gravity on drops.
- Miniature railway and monorail: flat, gentle slopes, small, medium and large curves, 1 to 4 stations, transport mode. Powered at a set speed (railway up to 6 m/s, monorail up to 10 m/s). They may run as a loop with one station.
- Chairlift: straights and gentle and steep slopes only, no curves; exactly 2 stations, one at each end; the cable turns around inside the stations. The cable never stops: there is no dwell, and chairs slow to 1 m/s through the stations, where guests step on and off, and run at the set 2 to 3 m/s on the line. Chairs hang every 12 m of the loop.

10.10 Saved designs. See 4.4.

## 11. Stalls, shops and facilities

11.1 Placement. A stall, shop or facility occupies 1 tile (restrooms and first aid 1 tile too) with its serving side facing a path tile at the same deck height. It may be underground. It has no queue line; guests wait in a short line on the path in front of it, at most 6, and others choose elsewhere.

11.2 Stock. Stalls never run out. Each sale charges the item's stock cost to the ledger (stock). There is no stock to order or store. This keeps the player's attention on prices and placement.

11.3 Prices. Each item has a price from $0.00 to $40.00 in steps of $0.10. The fair price model for items is ECONOMY 4.4, built on each item's base price in ROSTER. A new stall or shop starts each item at its suggested price (ECONOMY 4.5) for the day it is built.

11.4 Food and drink. Each item has need effects, a salty flag, a hot or cold flag, a container (wrapper, cup, box, bowl, bag, stick or none) and a weather weight rule (16.5), all in ROSTER 7.
- Salty food raises thirst through its thirst effect, applied when the guest finishes it. Guests who just ate salty food reach their drink seek level sooner, so drink stalls placed near salty food stalls sell more.
- Hot drinks sell in cold weather and cold drinks and ice cream sell in heat through the weather weight (16.5).
- A stall serves one guest every 4 s.

11.5 Shops and the on-ride photo booth.
- Shops sell souvenirs (balloons, hats, T-shirts, plush toys, sunglasses). Each shop sells one item.
- The information kiosk sells park maps and umbrellas.
- The on-ride photo booth is placed on a path tile within 5 tiles of the exit of a tracked ride that has an on-ride photo piece, and links to that ride. A guest leaving that ride passes the booth and buys a photo with chance 15% + 3% × E_app, if it can pay and the price is fair to it. A booth links to one ride. A ride links to one booth.

11.6 Facilities.
- Restroom: one guest at a time per stall position; a restroom building serves 4 guests at once for 10 s each. Optional fee (default $0.00), ledger: facility fees.
- First aid room: serves 2 guests at once for 10 s each. Free. Sets nausea to 0, thought T66. Guests with nausea at the seek level go there if known, else to a bench.
- Cash machine: one guest at a time, 6 s. The guest withdraws a uniform whole dollar amount from $80 to $200. At most 2 uses per visit. The park earns nothing from it.
- Information kiosk: see 11.5.

11.7 Path items.
- Bench: seats 2 guests. Guests sit up to 30 s or until energy is 900. Breakable.
- Litter bin: holds 80 containers (40 until 2026-12-24). Full bins overflow (7.13). Emptied by handymen. Breakable.
- Lamp: lights the tiles within 2 tiles of it during the night phase (Phase 5, 16.6). Before Phase 5 it is scenery with a small scenery value. Breakable.
- Queue screen: on a queue tile, covers the queue tiles within 4 tiles along the queue. Raises patience (7.9). Breakable.
- Broken items are repaired by handymen (12.2).

11.8 Gardens and fountains.
- Garden beds are 1 tile or quarter tile planted scenery with a scenery value. A bed's water level falls from 100 to 0 over 16 days. Below 30 it wilts: its scenery value counts at 25%. A handyman watering it sets it to 100.
- Fountains are scenery with high scenery value. They need nothing.

## 12. Staff

12.1 Common rules.
- Hire from the staff panel. The new staff member appears at the park entrance. Hiring fee and wages are in ECONOMY 7. Firing is free and immediate; the staff member walks out.
- Staff walk at 1.25 m/s on paths, ignore queue lines except to reach a ride or, for handymen, to sweep a queue tile, and never get lost.
- Staff have no needs and work without breaks.
- Each staff member has a patrol zone (12.7), a training level 1 to 3 (12.6), a name, and for entertainers a costume (cosmetic: one per scenery theme plus plain).
- Staff are not counted as guests.

12.2 Handymen. Duties, each switchable on or off per handyman (all on by default): empty bins, sweep litter, sweep vomit, water gardens, mow grass, repair broken path items.
- Job choice: every time a handyman finishes a job, it picks the nearest job by walking distance among enabled duties inside its zone, using this priority order: sweep vomit, empty overflowing bins, sweep litter on a tile where guests see 3 or more litter within 2 tiles (the same window as 7.13, so spread out litter near a stall counts, added 2026-12-24), repair broken path items, empty bins over half full, sweep any litter, water gardens under 50, mow grass. A higher priority job within 15 tiles beats a nearer lower priority job. Equal distance and priority: the lower tile (y, then x) wins (1.7).
- Queue tiles count for sweeping: litter and vomit on a queue tile are jobs like any other, reached along the queue line from either end. Cleanliness in the park rating counts queue tiles (17.1), so a queue nobody sweeps fills up and holds the rating down. (Added 2026-12-23: a probe park with 5 handymen kept 20 queue tiles at the 10 litter cap for months, and the cleanliness part stayed at 0.)
- Times at level 1: sweep one tile (all litter and vomit on it) 3 s; empty a bin 5 s; water a garden tile 4 s; mow a grass tile 2 s; repair a path item 6 s.
- Grass: each owned grass tile without anything on it grows one length step every 8 days, from length 0 to 3. A tile at length 3 is long grass. Long grass a handyman can reach (a path piece that is not road within 1 tile, the same square a mowing job comes from) lowers the scenery value of each of its 8 neighboring tiles by 1 (18.4). Long grass out of reach only looks wilder and costs nothing, so a player who never builds there loses nothing (decided 2026-12-24). Mowing sets length 0. Short grass paint does not grow.
- A handyman with no job walks its zone.

12.3 Mechanics.
- Priority: repair broken rides first (nearest first), then inspect due rides (most overdue first), then walk its zone.
- A breakdown calls the nearest mechanic whose zone contains the ride's exit tile and who is not already repairing. If no zoned mechanic is free, the nearest free mechanic with no zone. If none, the nearest free mechanic of any zone. Equal distance: the lower staff id (1.7). The call waits if all mechanics are busy; waiting calls are served in the order the breakdowns happened.
- A mechanic who reaches a ride that was fixed meanwhile returns to its zone.

12.4 Security guards.
- Walk their zone. Each guard deters vandalism within a radius of 6 tiles at level 1, 8 at level 2, 10 at level 3, as a square (1.7, 7.16).
- Guards have no other effect. This keeps the role simple and readable.

12.5 Entertainers.
- Walk their zone, slow down near queues (walk at 0.5 m/s on and next to queue tiles).
- Effect radius 5 tiles at level 1, 6 at level 2, 7 at level 3, as a square (1.7).
- Costumes (cosmetic): Bear (plain, always open), Giant Duck (Classic fairground), Prospector (Western mining town), Pirate (Pirate cove), Robot (Space port), Explorer (Jungle ruins), Jester (Medieval castle), Wizard (Spooky hollow), Cupcake (Candy land). A theme's costume can be chosen once the theme is open in the park. The costume changes nothing but the look. Guests inside it gain happiness (7.6) and queue patience × 1.3 (7.9). Level factor for happiness: 1.0, 1.25, 1.5. A guest inside several radii uses the highest level factor once.

12.6 Training (Phase 3).
- Levels 1 to 3. All staff are hired at level 1.
- Training to the next level costs a fee (ECONOMY 7) and takes the staff member off duty for 1 day: it walks to the entrance, disappears for 1 day, and returns at the new level. Its wage rises.

| Level | Work time factor | Walk speed | Mechanic repair condition | Security radius | Entertainer radius and factor |
|---|---|---|---|---|---|
| 1 | 1.00 | 1.25 m/s | 85 | 6 | 5 tiles, 1.0 |
| 2 | 0.80 | 1.40 m/s | 92 | 8 | 6 tiles, 1.25 |
| 3 | 0.65 | 1.55 m/s | 100 | 10 | 7 tiles, 1.5 |

Work time factor multiplies every job time (sweeping, emptying, watering, mowing, repairing, inspecting, breakdown repair).

12.7 Patrol zones.
- The map is divided into zone cells of 4 by 4 tiles. A staff member's zone is any set of cells the player paints for it. An empty set means the whole park.
- A staff member with a zone takes jobs only inside it, except mechanics answering a call under the fallback rules in 12.3.
- Paint and erase by dragging (22.4). A "copy zone" action copies one staff member's zone to others of the same kind.

## 13. Finance

13.1 Admission. Each park has one admission mode set by its scenario (or chosen in sandbox): Entrance only (rides are free, ride prices hidden), Rides only (entrance is free), or Both. The entrance fee is $0.00 to $100.00 in steps of $0.50. In "Rides only" the fee is fixed at $0.00. The fair value guests compare against depends on the mode (ECONOMY 4.2, 4.3). A scenario's fee at the start is the suggested fee for its starting park (ECONOMY 4.5), unless SCENARIOS states a multiple of the fair value (rescue scenarios only).

13.2 The ledger. Every change to cash is one ledger entry: tick, category, signed amount in cents, and the source id (ride, stall, staff member, campaign or none).

What is kept:
- Monthly totals, for the life of the park: for each month, each category and each source id, the sum of the amounts and the number of entries. The current month's totals are running totals, updated with every entry.
- Individual entries, for the current month and the previous month only. They feed the "recent transactions" list in finance and debugging. No rule reads an entry older than the previous month.

Rules that read the ledger read the totals:
- Cash = the sum of every monthly total in every category. The simulation keeps a running cash value for speed and checks it against that sum at every month end; the soak test checks it at every end of day. A mismatch is a bug and is logged with both values.
- Ride income this month, last month and this year (9.15): the L11 totals with that ride as the source for the current month, the previous month, and the sum over this year's months. Running cost and profit per ride work the same way with L25.
- The monthly statement (13.4), the monthly ride income objective (20.1), graphs (13.8) and profit milestones read the category totals per month.
- Voucher uses (14.3) are zero amount entries, so they are read from the entry counts in the monthly totals, by campaign as the source.
- The Fair Prices award (17.3) needs the fair value of each ride ticket at the moment it was paid. That is not a ledger amount: the park keeps, beside the ledger, a monthly total of "fair ride price at each payment" for the same tickets that went into L11.

| Id | Category | Kind | What goes in |
|---|---|---|---|
| L01 | Opening cash | financing | the scenario's starting cash, once |
| L02 | Loan drawn | financing | each borrow |
| L03 | Loan repaid | financing | each repayment (negative) |
| L10 | Park entrance | income | entrance fees |
| L11 | Ride tickets | income | ride prices paid at boarding |
| L12 | Food sales | income | food item prices |
| L13 | Drink sales | income | drink item prices |
| L14 | Shop sales | income | souvenirs, maps, umbrellas, on-ride photos |
| L15 | Facility fees | income | restroom fees |
| L16 | Demolition refunds | income | refunds when demolishing (ECONOMY 3) |
| L20 | Ride construction | expense | flat rides, track pieces, supports, stations, trains, ride entrances and exits |
| L21 | Stall and facility construction | expense | stalls, shops, facilities, photo booths |
| L22 | Paths and scenery | expense | paths, queues, path items, scenery, fireworks launch pads |
| L23 | Landscaping | expense | terrain and water edits |
| L24 | Land purchase | expense | land bought |
| L25 | Ride running costs | expense | daily ride running charges |
| L26 | Stall and facility running costs | expense | daily stall, shop and facility running charges |
| L27 | Stock | expense | stock cost of each item sold |
| L28 | Staff wages | expense | daily wage charges |
| L29 | Staff hiring and training | expense | hiring fees, training fees |
| L30 | Marketing | expense | campaign charges |
| L31 | Research | expense | research charges |
| L32 | Loan interest | expense | monthly interest |
| L33 | Repairs | expense | path item repairs, crashed train replacement |
| L34 | Fireworks | expense | the cost of each show run |

An undo writes a reversing entry in the same category as the entry it undoes, with the same source id (21.2). The reversing entry belongs to the month in which the undo happens, even when the original entry was in an earlier month; it never changes a closed month. Profit for a period = income totals + expense totals (expenses are negative). Financing entries are not profit.

13.3 Daily charges. Running costs and wages are monthly amounts (ECONOMY 6, 7) charged in 8 daily parts at each end of day: on days 1 to 7, floor(monthly / 8); on day 8, the rest. A ride or stall is charged for a day only if it was Open (or, for stalls, built) at the end of that day. A staff member is charged for each day it is employed at the end of the day, including training days. A staff member hired or a ride opened in the middle of a month pays from that day on; the day 8 remainder rule applies to the full monthly amount, so the month's total for something present all month is exactly its monthly amount.

13.4 Monthly statement. Opens from the cash display in one tap. Shows the current year: one column per month so far plus a year total, one row per category from 13.2, income and expense subtotals, profit, and the loan balance, cash and park value at each month end. A second tab shows last year's totals. At each month end a small notice shows "April closed: profit $1,234" (tap to open the statement).

13.5 Loans.
- Each scenario sets a starting loan, a maximum loan and an annual interest rate (ECONOMY 9). Borrow and repay in steps of $1,000, up to the maximum. Repaying needs the cash.
- Interest at each month end = (loan balance in cents × annual rate in basis points + 60,000) / 120,000, using integer division. Ledger L32.
- Loans cannot be forced; there are no repayment deadlines except in "pay off the loan" objectives.

13.6 Running out of cash.
- Cash may go below zero from daily charges and interest. While cash is below zero the player cannot build, buy land, hire, train or start marketing, and research funding is set to None (it can be set again when cash is positive).
- Bankruptcy: cash below zero at three month ends in a row loses the scenario (20.5). In sandbox with money on, the player only gets a warning. Every negative month end is said in the news with how many are left. While cash is below zero, or such a month end still counts, a chip stays on the screen; it opens a card with the rule and up to three ways out from the park's own numbers (borrow, wages, the ride that loses most, a price guests would pay more for). When a month lost money and cash covers less than two more like it, one calm line says so before it gets that far.

13.7 Park value and company value.
- Park value = the sum over rides, stalls, shops and facilities of what was paid to build them (track, supports and trains included) × max(0.4, 1 − 0.01 × age in months), + 50% of what was paid for paths, path items and scenery still standing. Rounded to whole dollars. Land counts nothing: owned tiles add no value, and buying land lowers cash without raising park value. So a park value objective is met only by building.
- Objects placed by the scenario count at their list cost: what building them at this park's prices would cost now (ROSTER and ECONOMY 2), with the age the scenario set. They refund 25% of list cost when demolished (ECONOMY 2.6).
- A scenario-placed tree or scenery item on owned land counts at 50% of its list cost, like scenery the player paid for. Items outside the owned area count nothing.
- Company value = park value + cash − loan. Shown in finance. Used by no objective.

13.8 Graphs (Phase 3). Monthly points, sampled at each month end: cash, loan, park value, company value, guests in park (average of the month's daily samples), park rating, monthly profit, ride ticket income, guests through the gate that month. Daily points for the last 96 days: guests in park, park rating, cash. Up to 240 monthly points are kept; older points are dropped. Each graph has numbers on its axes and a value readout on touch, so color is not needed to read it.

## 14. Marketing (Phase 3)

14.1 Campaign types. Costs, durations and effect sizes are in ECONOMY 10.

| Type | Target | Effect |
|---|---|---|
| Park advertising | the park | raises arrivals |
| Ride advertising | one open ride | raises arrivals; guests who arrive during it score that ride × 1.5 (7.8) |
| Free entry vouchers | the park; only with an entrance fee | raises arrivals; voucher guests enter free |
| Free ride vouchers | one open ride; only when ride prices are charged | raises arrivals; voucher guests ride it once free and score it × 2 until they do |
| Food vouchers | one food or drink item sold in the park | raises arrivals; voucher guests buy that item once at half price and score its stalls × 2 until they do |

14.2 Rules. Start a campaign by choosing its type, target and length. Its monthly charge grows with the park: the larger of the campaign's minimum and its rate per guest slot × G_cap (7.4) at the moment it starts, rounded down to the dollar (ECONOMY 10.1). The charge is fixed for the life of the campaign and shown before the player confirms. It is charged monthly in advance: the first month's charge at start, then at each month end while it runs. A campaign that ends mid-month is not charged again. At most one park advertising campaign, one free entry campaign, three ride advertising campaigns, three free ride campaigns and two food campaigns at a time. f_market = 1 + the sum of the arrival boosts of every running campaign + any VIP effect (7.19), clamped to 0.5 to 1.8 (ECONOMY 10.2). A campaign whose target ride is demolished ends with no refund.

14.3 Vouchers. When a guest spawns while voucher campaigns run, it checks them in order of campaign start; for each, it receives that voucher with chance (that campaign's boost / f_market). A guest holds at most one voucher. Vouchers are used once and never expire within the visit. Free entry uses no fair value check at the gate. Ledger entries for voucher use are zero amounts with the campaign as the source, so statistics can count them.

## 15. Research (Phase 3)

15.1 Funding. Levels None, Low, Normal, High. Points per day: 0, 12, 24, 40. Monthly cost in ECONOMY 8, charged at each month end for the level that was set at that moment (a level changed mid-month charges the new level). A new park starts at Low when its scenario has anything to research, else None (until 2026-12-24 it started at Normal, which cost a new park $300 a month before anything came of it; the player raises it when the park can pay). A scenario may name its starting level with "research_funding": "none", "low", "normal" or "high"; without it the rule above holds. Parks 1 to 3 start at None, so a beginner pays nothing for research until it chooses to, and a hint tells the player about research once: at the first month end with a profit, in a park whose funding is None and whose research list has items left. Words: "Your park made a profit. New rides come from research: open Manage, then Research, and set funding to Low for $150 a month." (UX shows it.)

15.2 Categories: Roller coasters, Thrill rides, Gentle rides, Transport rides, Water rides, Shops and stalls, Scenery and theming. Each has a priority switch, all on by default. Track features belong to Roller coasters.

15.3 Items. Every ROSTER item with a research tier from 1 to 4 (its Res column, for example "Coaster 2") (every coaster type, every other ride, every stall and shop, the kiosk, the first aid room, the cash machine, the photo booth, the large fountain, the jumping jets, the ten landmarks of ROSTER 11.2 and every scenery theme), and these track features: Helixes (tier 1), Block brakes (tier 1), On-ride photo section (tier 1), Vertical loops (tier 2), Corkscrews (tier 2), Half loops (tier 3), Inline rolls (tier 3), Vertical slopes (tier 3). Items marked "always" in ROSTER are always available in every park and are never research items: restrooms, benches, bins, lamps, queue screens, the plain path styles and queue lines, the small fountain, garden beds, the general scenery set and the park dressing pieces (ROSTER 9, 11, 11.2). Each coaster type's core families (ROSTER 2.3) come with the type and need no feature research. Points needed per tier: tier 1, 200; tier 2, 320; tier 3, 480; tier 4, 720. Each item's tier is in ROSTER.

15.4 Order. Each scenario lists its researchable items in order. At each end of day the day's points are added to the current item. The current item is the first unresearched item in the list whose category is on. If every category is off, all count as on. When the points reach the item's cost, the item is researched at the end of that day, the surplus points carry to the next item, and a notice names the item. The research panel shows the current item's name and category, its progress in percent, and the estimated days left at the current funding. When nothing is left, funding is set to None and a notice says research is complete.

15.5 Sandbox research list: all items by tier, then by category in the order of 15.2, then in ROSTER order.

15.6 Newly researched items show a "New" tag in the build menus until first built.

## 16. Weather, seasons, day and night

16.1 Climates. Each scenario sets one. Monthly mean temperature in °C:

| Climate | Jan | Feb | Mar | Apr | May | Jun | Jul | Aug | Sep | Oct | Nov | Dec |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Temperate | 2 | 4 | 8 | 12 | 16 | 20 | 23 | 23 | 18 | 13 | 7 | 3 |
| Warm coast | 12 | 13 | 15 | 17 | 20 | 23 | 26 | 27 | 25 | 21 | 16 | 13 |
| Highland | −4 | −2 | 2 | 6 | 10 | 14 | 17 | 16 | 12 | 7 | 1 | −3 |
| Dry heat | 14 | 17 | 21 | 25 | 30 | 35 | 38 | 37 | 33 | 27 | 20 | 15 |

Seasons: winter is December, January, February; spring March to May; summer June to August; autumn September to November.

16.2 Season factor for arrivals. With T the month's mean temperature: if T ≤ 28, f_season = clamp(0.35 + 0.03 × T, 0.30, 1.10); if T > 28, f_season = max(0.60, 1.10 − 0.04 × (T − 28)). In July and August multiply by 1.1 (summer holidays). Computed with the month's mean, not the day's temperature. In Phase 2 there are no climates yet and f_season = 1.0.

16.3 Daily weather. At each end of day the next day's weather is set. With chance 50% it stays the same as today. Otherwise it is drawn from the climate and season table (percent):

| Climate, season | Sunny | Partly cloudy | Overcast | Light rain | Heavy rain | Storm |
|---|---|---|---|---|---|---|
| Temperate, winter | 15 | 25 | 30 | 18 | 9 | 3 |
| Temperate, spring | 30 | 30 | 18 | 14 | 6 | 2 |
| Temperate, summer | 45 | 28 | 10 | 9 | 4 | 4 |
| Temperate, autumn | 25 | 28 | 22 | 15 | 8 | 2 |
| Warm coast, winter | 35 | 30 | 15 | 12 | 6 | 2 |
| Warm coast, spring | 50 | 28 | 10 | 8 | 3 | 1 |
| Warm coast, summer | 60 | 25 | 6 | 4 | 2 | 3 |
| Warm coast, autumn | 45 | 28 | 12 | 9 | 4 | 2 |
| Highland, winter | 10 | 20 | 35 | 20 | 12 | 3 |
| Highland, spring | 22 | 28 | 22 | 16 | 9 | 3 |
| Highland, summer | 35 | 30 | 14 | 12 | 5 | 4 |
| Highland, autumn | 18 | 25 | 27 | 18 | 10 | 2 |
| Dry heat, winter | 55 | 25 | 10 | 7 | 2 | 1 |
| Dry heat, spring | 65 | 22 | 7 | 4 | 1 | 1 |
| Dry heat, summer | 75 | 18 | 4 | 1 | 0 | 2 |
| Dry heat, autumn | 65 | 22 | 7 | 4 | 1 | 1 |

The day's temperature = the month's mean + a uniform whole number from −4 to +4 + a weather adjustment (sunny +2, partly cloudy 0, overcast −1, light rain −2, heavy rain −3, storm −3). Weather and temperature hold for the whole day. Rain or storm at 0 °C or less is drawn as snow and behaves exactly like rain of the same strength. A forecast for the next day shows during the last 300 ticks (15 s) of each day. Phase 2 has no weather: every day is partly cloudy at 20 °C.

16.4 Weather effects.

| State | f_weather | Open-air rides | Guests without umbrella, outdoors |
|---|---|---|---|
| Sunny | 1.00 | normal | normal |
| Partly cloudy | 1.00 | normal | normal |
| Overcast | 0.90 | normal | normal |
| Light rain | 0.60 | skipped with chance 50% (7.8) | −0.3 happiness per second, T40 |
| Heavy rain | 0.35 | always skipped | −0.6 per second, T40, may leave (7.17) |
| Storm | 0.20 | always skipped | as heavy rain |

f_weather is multiplied by 0.8 when the day's temperature is 5 °C or less and by 0.85 when it is 35 °C or more. Covered means: a flat ride whose definition says covered (ROSTER), a tracked ride with 80% or more of its track length underground or under roof scenery, a stall or facility (guests are under its awning while using it), a tunnel path, or a path tile under a roof. Weather also changes ride appeal (RATINGS 13) and item demand (16.5).

Open note: rain does not change queue patience (7.9) today, open or under a roof, and whether guests in an open queue should lose patience in the rain is still to be decided.

16.5 Item weather weights. Used for stall choice (7.8) and impulse chances (7.11).

| Item group | 10 °C or less | 11 to 21 °C | 22 to 25 °C | 26 °C or more |
|---|---|---|---|---|
| Cold (soft drinks, lemonade, ice cream) | 0.4 | 1.0 | 1.0 | 2.0 |
| Hot (coffee, hot chocolate) | 2.0 | 1.0 | 0.3 | 0.3 |
| Neutral (all other food) | 1.0 | 1.0 | 1.0 | 1.0 |

16.6 Day and night (Phase 5). Light and dark follow a light cycle that is separate from the calendar day. A calendar day is too short (60 s at 1x) to hold a night with a full fireworks show, so the light cycle is 10 days long.

- The cycle is counted from ticks only. Cycle number n = floor(tick / 12,000), where tick is the park's tick count since it was created. Phase position p = tick mod 12,000. A new park starts at p = 0, the start of the day phase.

| Phase | Ticks from cycle start | Length | At 1x | At 4x |
|---|---|---|---|---|
| Day | 0 to 6,599 | 6,600 ticks | 5.5 min | 82.5 s |
| Dusk | 6,600 to 7,199 | 600 ticks | 30 s | 7.5 s |
| Night | 7,200 to 11,399 | 4,200 ticks | 3.5 min | 52.5 s |
| Dawn | 11,400 to 11,999 | 600 ticks | 30 s | 7.5 s |

- The light cycle is 12,000 ticks and the month is 9,600 ticks, so nights fall on different days of different months; the pattern repeats every 5 months. There are 9.6 nights per year.
- Every rule about night uses the night phase only. Dusk and dawn are picture transitions and change no rule.
- Light: the art code dims the sun through dusk, turns on lamps, ride lights and stall lights for the night phase, and brightens through dawn.
- A path tile is lit if a working lamp is within 2 tiles, or a ride, stall, shop or facility is within 2 tiles (a stored count, 7.22). During the night phase, guests on unlit path tiles lose happiness (7.6) and may think T39.
- Arrivals use f_night (7.4).
- Fireworks shows run in the night phase (19.4).
- The HUD shows the phase as an icon beside the date (sun, sunset, moon, sunrise) with a word on tap.
- Reduce motion softens the transitions (21.5).
- Before Phase 5 there is no light cycle: it is always the day phase and none of these rules apply.

## 17. Park rating and awards

17.1 Park rating. An integer 0 to 1000. At each end of day the game computes a target P from seven parts and moves the rating a quarter of the way: rating = rating + (P − rating) / 4, rounded toward the target. The park panel shows each part with its points so the player sees why.

| Part | Max | Formula |
|---|---|---|
| Happiness | 300 | 0.3 × average happiness of guests in the park. With no guests, 150. |
| Ride quality | 200 | 20 × the average E_app of the 10 open rides with the highest E_app. Missing rides count as 0. |
| Variety | 100 | 10 × the number of different ride kinds open, at most 10. Each coaster type, each flat ride type and each tracked ride type is its own kind. |
| Cleanliness | 150 | 150 × max(0, 1 − dirt / path tiles), where dirt = litter count + 3 × vomit count on all path tiles, and path tiles counts ordinary and queue tiles. With no path tiles, 150. |
| Reliability | 100 | max(0, 100 − penalty), with penalty = (25 × rides currently Broken + 5 × breakdowns in the last 8 days) × 5 / max(5, rides), rounded down. "rides" counts every built ride and coaster, open or not, and no stalls. |
| Safety | 100 | 100, or 0 if a crash with riders happened in the last 12 months |
| Guest flow | 50 | max(0, 50 × (1 − 5 × lost guests / guests in park)). With no guests, 50. |

Changed 2026-12-24, so a park that is run with care holds its rating (docs/design/tuning-2026-12-24-mood.md):
- Cleanliness reaches 0 at 1 piece of dirt per path tile (was half a piece), because at half a piece one busy week with working handymen took the whole part away.
- Reliability counts breakdowns over 8 days, one game month, not 30, and counts them per 5 rides, because a fixed 100 points over almost four months sat near 0 for any park of 10 rides or more however many mechanics it had; one bad week now costs a week.

Each part is rounded down to an integer before summing. The scenario sets the starting rating (default 500). A scenario with "live_rating" false keeps the rating at that value and judges no awards; every campaign park has it on (since 2026-12-24, Clover Meadow and Brookside Commons too), so a park that gets better draws more guests. A park saved while its scenario still had the fixed rating switches once, at the first end of day after it is loaded. From then on the rating moves a quarter of the way to the target each day, starting from the fixed value. In the first month it falls at most 60 below the fixed value. For the first two months the goals read the rating as at least the fixed value, so a goal met or half counted is not lost. The year of the switch judges no awards or warnings. The news says "Guests now rate your park every day. See Park, Rating."

17.2 What uses the rating: arrivals (f_rating, 7.4), the T52 thought, objectives (section 20), the low rating loss rule (20.5), VIP visits (7.19).

17.2a Busy park hint (2026-12-25). Shown once per park, as a hint card like the research hint (15.1), at the first month end where all of these hold: the park rating is at least 40 lower than at the month end before; the average number of guests in the park this month is at least 150 and at least the average of the month before; and the Cleanliness part (17.1) is under 110 of 150, which is about 0.27 pieces of dirt per path tile. Words: "Your park is busy, but the rating fell because the paths are dirty. Open Staff and hire another handyman, and put bins along the busy paths." It is not shown in the tutorial or in a park with "live_rating" false. Why: in the thrifty bot runs of 2026-12-25 the rating fell from about 620 to 450 to 550 at every summer peak with one handyman per 250 guests, and those guests then left.

17.3 Yearly awards (Phase 3). Judged at the end of December if the park was open for at least 6 months of that year. Each award or warning lasts 12 months. f_awards (7.4) counts those held. Values "over the year" use the daily samples of that year.

| Award | Kind | Rule |
|---|---|---|
| Sparkling Paths | award | average dirt per path tile over the year under 0.02, with at least 100 path tiles |
| Litter Warning | warning | average dirt per path tile over the year above 0.10 |
| Fair Prices | award | over the year, total ride tickets paid / total fair ride prices at the moment of each payment ≤ 0.75, and average park rating ≥ 600 |
| Rip-off Warning | warning | the same ratio ≥ 1.15 |
| Steady Hands | award | no crash with riders this year, at least 10 rides, at most 1 breakdown per ride on average |
| Safety Warning | warning | any crash with riders this year |
| Big Thrills | award | at year end, 5 or more open coasters with E ≥ 6.50 |
| Easy Afternoon | award | at year end, 8 or more open gentle rides with E ≥ 2.00 |
| Feast | award | at year end, 6 or more different food items and 3 or more different drinks on sale, and at least one food or drink stall per 150 guests in the park |
| Empty Plates Warning | warning | at year end, with 300 or more guests, fewer than one food or drink stall per 400 guests |
| Picture Postcard | award | at year end, the sum of the tile scenery values s (18.4) over the whole park ≥ 20 × path tiles |
| Smiles | award | average guest happiness over the year ≥ 780 |
| Rising Star | award | park rating at year end ≥ rating at the start of the year + 150 |
| Splash | award | at year end, 4 or more open water rides with E ≥ 3.00 |
| Story World | award | at year end, 3 or more rides with a theme bonus, using 2 or more different themes (RATINGS 9.5) |
| Smooth Journey | award | at year end, 2 or more open transport rides with 2 or more stations each |

Award and warning notices name the rule that was met.

## 18. Scenery and theming

18.1 Kinds. Trees and plants; garden beds; props (quarter tile or full tile); walls (on a tile edge, stackable up to 4 levels of 3 m); roofs (full tile, placed on top of walls or posts at a chosen height); fences (tile edge); fountains. Lamps count as scenery for value.

18.1a Edge pieces (walls, fences, hedges and other "E" items, decided 2026-12-24). An edge piece stands on one side of a tile (the tile it faces, its inside tile), at a level from 0 to 3. Each level is 3 m: level L takes from the edge's lower end corner + 3L up to its higher end corner + 3(L + 1). A piece above level 0 stands on the piece below it, and a stack comes down from the top. One piece per edge and level, whichever tile it was placed from. It takes no tile, so the tiles on both sides stay free for paths, props and buildings.
- A wall never cuts a path. It is refused where a path link crosses the edge at its height, and in front of a ride's entrance or exit or a stall's counter. Only a gate piece (role "gate") may stand there, and it blocks nothing. A path piece is refused next to a wall when it would join a path across it.
- It is refused across anything that spans the edge: track running over it at its height, or one ride, stall, the park gate or a 2 by 2 item on both tiles. The map's own trees give way as for anything built (5.8).
- Land under it stays put: raising or lowering a corner at either end of an edge piece is refused, naming the piece.
- Its scenery value counts for its inside tile (18.4), and the ride bonus counts it as a prop on that tile (RATINGS 9.2).
- A ride gate or a stall is refused where it would face a wall on its front edge, and water does not rise onto a wall's inside tile.
- A cap piece (the definition's "cap", such as a top trim) takes a level like a wall, but nothing stands on it.
- Saves made before edge pieces keep their walls and fences as whole tile items, which go on working and look the same. Every new one is an edge piece.

18.1b Roofs on walls (decided 2026-12-24). A roof (an over_path item, 18.2) may stand on walls instead of posts. Walls carry it at level L (1 to 4) when the tile lies between two walls: going straight from the tile both ways, along its row or along its column, a piece at level L − 1 that is not a cap is met on each side, with at most 12 tiles from wall to wall. So a house of any shape up to 12 tiles deep can be roofed all over, and the order of its roofs does not matter, because roofs never carry each other. (Until noon that day the two walls had to stand on the tile itself, which left every house more than one tile deep open.) The roof then starts at the tile's highest corner + 3L and shows no posts. A roof always stands on the wall top, at a full 3 m step: its model's eave is 3 m above its origin, so on one wall level the origin is at the tile's highest corner, and on two levels 3 m above that. A trim (a cap piece) on the same edge does not lift the roof and does not carry it. It is a parapet in front of the eave: walls two levels high with a trim on top carry a roof at level 2, the roof and the trim may be built in either order, and removing the trim never touches the roof. The player may name the level; with none given, the roof stands on the highest level the walls carry, else on posts as before. One roof per tile and height, but roofs at different heights on one tile are fine. A wall that carries a roof cannot be removed until the roof is gone. The land under a roof that stands on walls stays put, also on tiles in the middle of a house that have no wall of their own.

18.2 Each scenery definition has: footprint (quarter, full or edge), clearance height, cost, scenery value 0 to 12 (ROSTER), theme tag (one of the 8 themes or none), and whether it counts as a roof for "covered" and tunnels.

18.3 Placing. Trees, plants, garden beds, walls and fences can be painted by dragging (22.4). Props and roofs are placed one at a time or by dragging a rectangle for roofs. Scenery may be placed on owned land only, above or below ground, and not on water except items marked "water" (lily pads, rocks, piers).

18.4 Scenery value field. Each tile's value s = min(12, the sum of the scenery values of items whose center is on the tile, with wilted garden beds at 25%) − the number of its 8 neighbors with long grass a handyman can reach (12.2), floored at 0. Underground items do not count for guests on the surface. The value "within 2 tiles" of a guest is the sum of s over the 5 by 5 tiles centered on it, on the guest's level (above ground or the same tunnel).

18.5 Rides. Scenery, tunnels, water and theme raise a ride's excitement. The formulas and anti-farming limits are in RATINGS 9: a 3 tile region, the 12 per tile cap, a cap on identical items, diminishing returns, and a hard cap on the total bonus.

18.6 Themes. Classic fairground, Western mining town, Pirate cove, Space port, Jungle ruins, Medieval castle, Spooky hollow, Candy land. Each has walls, roofs, props, trees and a path style (ROSTER 10). A ride whose scenery region is mostly one theme gets the theme bonus and shows "Themed: {theme}" (RATINGS 9.5). Entertainer costumes come in each theme. Theme sets are research items in most scenarios.

## 19. Fireworks show editor (Phase 5)

19.1 Launch pads. A scenery item (quarter tile, needs open sky above it). Up to 16 per park.

19.2 Effects.

| Effect | Heights | Shape |
|---|---|---|
| Peony | low 20 m, mid 40 m, high 60 m | round burst |
| Ring | mid, high | flat ring |
| Willow | mid, high | burst that droops and hangs |
| Crackle | low, mid | burst of small flashes |
| Comet | low, mid, high | single bright trail rising |
| Palm | mid, high | thick arms with trails |
| Strobe | low, mid | slow blinking points (replaced by a soft glow with reduce motion on) |
| Fountain | ground | ground fountain of sparks for 4 s |

Colors: red, gold, green, blue, violet, white. Each effect has a distinct shape, so no effect depends on color alone.

19.3 Editor. The player picks a music track from the synthesized show tracks (60 to 180 s each, fixed tempo). A timeline shows the beats. The player places cues: time, launch pad, effect, color, height. Times snap to half beats; snapping can switch to 0.1 s steps. Up to 200 cues per show. Copy, paste, move and delete cues. Preview plays the show from any point with the music, as a view only: it does not change the park, charge money or affect guests. Up to 5 shows per park are saved with the park.

19.4 Running a show. Each show has a schedule: off, every night, every 2nd night (cycle number n even, 16.6), or every 4th night (n a multiple of 4). If two shows are due the same night, the lower numbered one runs.
- Timing in ticks. A show starts at phase position 7,500 of the light cycle, which is 300 ticks (15 s) into the night phase. It lasts its music length in ticks (60 to 180 s, so 1,200 to 3,600 ticks) and ends at position 11,100 at the latest, 300 ticks (15 s) before dawn. Every cue fires on the tick that matches its time in the show (cue time × 20, rounded down). So the whole show always fits inside one night.
- Cost. Each run charges the sum of its cue costs (ECONOMY 12) to L34 at its start tick; if cash is below the cost, it does not run and a notice says so.
- Watching. When a show starts, the park records its start and end ticks and a tile mask of every tile within 40 tiles of any launch pad the show uses. At its next once per second update, a guest that is Walking or Wandering, on the surface layer and on a masked tile stops where it is (its segment is cut at that tick) and watches until the end tick. Queuing guests keep queuing. Each watching guest gains happiness min(150, 2 × cues in the show) at the end tick and thinks T56, then decides again. A guest that arrives on a masked tile during the show joins at its next update.
- On a night with a show scheduled, f_night is 0.9 instead of 0.8 (7.4).
- A show counts for VIP demands (7.19).

19.5 Speed, pause and the show's sound and picture. The simulation side of a show runs in game time, so it is the same at every speed: the same cues fire on the same ticks, the same guests watch, the same money is charged. Music and picture are view features and follow this rule: they always show the show at its current tick.
- 1x: the music plays from the position (current tick − start tick) / 20 s, and each burst is drawn when its cue fires and animates at normal speed.
- 2x and 4x: the show passes in a half or a quarter of the real time. The music is muted (a short "Fireworks: play at 1x for music" label shows while the show runs). Bursts are drawn when their cues fire; each burst's animation is shortened by the same factor so the sky does not pile up.
- Pause: the show stops with the simulation. The picture freezes in place and the music pauses. On resume at 1x the music continues from the tick position; on resume at 2x or 4x it stays muted.
- Changing speed during a show moves the music to the tick position (unmuting it at 1x, muting it above 1x).
- When a show starts, a notice offers "Watch at 1x", which sets the speed to 1x. A setting "Slow to 1x for fireworks" (off by default) does this by itself. Speed is not park state, so neither affects the simulation.
- Preview in the editor (19.3) is a separate view-only player and is not affected by the park's speed.

## 20. Scenario objectives, winning and losing

20.1 Objective types. Every scenario has exactly one.

| Type | Parameters | Win check |
|---|---|---|
| Guests and rating | guests N, rating R | end of any day: guests in park ≥ N and park rating ≥ R |
| Park value | value V | end of any day: park value ≥ V |
| Monthly ride income | amount X, months K (1 to 3) | end of any month: ride tickets (L11) in each of the last K completed months ≥ X |
| Coasters | count K, excitement x, optional minimum length m, optional "all different types" | end of any day: K open coasters each with E ≥ x (the rating E, not E_app, so age and weather do not undo a win) and length ≥ m. A coaster that has broken down still counts while it waits for its repair (since 2026-12-24), so a breakdown on the last day does not undo the goal |
| Pay off the loan | optional park value V or guests N | end of any day: loan is 0 and the optional condition holds. The scenario's maximum loan may sit a little above its starting loan, as a cushion for a bad winter; anything borrowed must be repaid too (ECONOMY 13). |
| Rescue the park | rating R, guests N, months M | end of any month: park rating ≥ R, guests in park ≥ N and cash ≥ 0 at each of the last M month ends |

In the Phase 2 slice the park rating does not exist yet, so the slice scenario uses "guests by date" without a rating floor (SCENARIOS 24).

20.2 Deadline. Every objective has a deadline: the end of a named month of a named year. The deadline check runs after the month end checks of that month. If the objective was not met by then, the scenario is lost.

20.3 Early win. A scenario is won the first time its win check passes, before or at the deadline.

20.4 Milestones. Each scenario has up to 5 milestones: small goals checked at the end of each day, shown as a checklist. Examples: open 3 rides; open a coaster with E ≥ 5.00; reach 200 guests; reach park rating 600; make a monthly profit of $1,000; research the first thrill ride. Milestones give no money. They exist so a short session can finish something. The scenario list shows how many milestones are done.

20.5 Losing. A scenario is lost when: the deadline passes without a win; or cash is below zero at 3 month ends in a row; or the park rating is below 150 at 4 month ends in a row, counting only month ends after the first 6 months. The loss message says which rule. The player may restart, keep playing the park unscored, or quit.

20.6 Unlocks. Scenarios come in four groups of five (SCENARIOS 1). Group A is open from the start. Group B opens when 3 scenarios of group A are won; C when 3 of B are won; D when 3 of C are won. The tutorial, sandbox, scenario editor and track designer are open from the start. Winning unlocks nothing else. Each scenario's content is its own.

20.7 Results. For each won scenario the game stores the date of the win in game time and the company value at that moment. This is shown in the scenario list as "Won in March, Year 2". No scores are compared with anyone.

## 21. Player comfort

21.1 Saving.
- Autosave at every month end, on every app pause or focus loss, when the player leaves a park for the menu, and after every 20 build actions since the last save (so long paused building sessions are safe). Autosave never depends on the real clock.
- Each park keeps 3 rotating autosave slots. The player also has manual save slots: up to 10 per mode (campaign parks, sandbox parks). The Continue card loads the newest save of the last played park.
- Loading a manual save never writes over another park. If the park it was made from still has a main save or an autosave, the loaded park gets a key of its own and plays as a new park beside it; if not, it plays on as that park. The manual save itself changes only when the player saves to that slot.
- Saves follow the save rules in CLAUDE.md (JSON only, validated on load, atomic write).
- A loaded park always opens paused.

21.2 Undo.
- The undo stack holds the last 30 build actions of the current play session for this park. It is not saved; loading a park starts an empty stack. One gesture is one action (dragging a line of path is one action).
- Batch actions are one undo entry each, built and undone as a whole: closing a circuit with the route the builder found, joining a gap, and placing a saved design (ARCHITECTURE 5.4). A held Build run is one entry per piece (UX 4.12).
- Undoable actions: build or demolish paths, queues, path items, scenery, launch pads, rides, track pieces, trains added or removed, stalls, shops, facilities, ride entrances and exits (placing and moving); terrain and water edits; land purchase; the batch actions above; and changing a built piece's modifier or its speed setting.
- Piece modifier and speed (UX 4.15, 4.18). With the ride Closed, the player may turn a modifier on or off on a built piece (lift, brakes, block brake, launch, on-ride photo), where the piece's family allows it (10.1), and set a brake or block brake piece's speed (0 to 30 m/s, steps of 1 m/s). The piece's cost becomes what the new piece would cost (10.7). If that is more, the difference is charged to L20; if less, the difference is refunded at the demolish rate (ECONOMY 3: 100% for a ride never opened, else 50%) as L16. A speed change costs nothing. Either change marks the ride "needs test" (9.2). Undo restores the old modifier or speed and reverses exactly the amount charged or refunded.
- Undoing a build removes what was built and refunds 100% of what was paid, as a reversing entry in the original ledger category. It is allowed only if the objects are unchanged since, and, for rides and stalls, if they have taken no money from a guest since the action. Land purchase can be undone only if nothing was built on that land since.
- Undoing a demolish puts the objects back exactly as they were and charges back exactly the refund that was paid (a reversing entry in L16). It is allowed only if the space is still free and the cash covers it.
- Undoing a terrain or water edit restores the heights and refunds 100%, allowed only if nothing was built on the changed tiles since.
- Not undoable (they are settings the player changes back directly): prices, ride settings other than piece modifiers and speeds (lift and launch speeds, trains' loading rules, modes), opening and closing, test runs, staff actions, loans, research, marketing, fireworks shows.
- In the track builder, Undo and "demolish last" both remove the last piece. Undo refunds 100% under the rules above; "demolish last" follows the demolish refund rules (ECONOMY 3), which also refund 100% for a ride that has never been open.
- If an undo is not allowed, the button stays visible and says why in text.

21.3 Notices. A news list records events with the date: ride broken, ride repaired, crash, research done, award or warning, milestone met, objective won or lost, guest number milestones (every 500), cash below zero, month closed, VIP events, a ride with no mechanic able to reach it, guests stranded. Each kind can be muted in settings except objective and crash notices. Tapping a notice moves the camera to its subject. The game pauses itself on objective win or loss and on a crash with riders. Nothing else pauses the game unless the player turns on "Pause on breakdown".

21.4 Tutorial. The tutorial scenario is described beat by beat in SCENARIOS 2.

21.5 Accessibility and settings.
- Text size: 100%, 125%, 150%, 175%, 200%.
- Colorblind-safe overlays: every overlay and status uses a pattern, icon or number as well as color, and the palette is chosen to read for the common color vision types. A setting switches between the default palette and a high contrast palette.
- Reduce motion: softens the ride camera (roll limited to 30 degrees, no shake, a fixed field of view that does not widen with speed, horizon held level on flat rides), shortens or removes UI animations, softens fireworks strobe effects and day to night transitions.
- Separate volumes: music, effects, ambient crowd, each 0 to 100%.
- Pause on breakdown (off by default).
- Edge scrolling and key bindings on Windows (22.7).
- Touch targets are at least 48 dp (22.2).

## 22. Interface requirements

The ux-designer writes docs/design/UX.md from this section and brief section 9. This section states what the rules need, not the layout.

22.1 Camera and views. Orthographic isometric view, four 90 degree rotations, pinch zoom on touch and wheel zoom on Windows. One finger drag pans. Two finger twist or on-screen buttons rotate. Views: underground (cuts away the terrain surface around the cursor or selection), ride heights, and overlays: guest happiness, litter and vomit, queue waits, patrol zones, scenery value, land ownership, lit paths (Phase 5). Each overlay shows numbers or patterns as well as color.

22.2 Track build window. Large buttons for direction (curve left and right by radius, straight), slope (down steep, down gentle, flat, up gentle, up steep, vertical where allowed), bank (left, none, right, level 1 and 2 where allowed), and special pieces (each allowed family in 10.1). A ghost preview of the next piece at the build point. Build, Undo and Demolish last buttons. The live readouts in 10.8. Controls follow 10.2: a piece or element this type can never build is hidden (its slot stays empty); one that is not yet researched, not available in this park, or too tall here is shown disabled with the reason in words; a piece that collides shows in the ghost with the clearance preview and the reason in words. A built piece can be tapped to change its modifier or brake speed (21.2). The camera follows the build point. Minimum touch target 48 dp.

22.3 Height marks and clearance. While building track, paths or scenery, the ghost shows its height above the terrain in meters, height marks on the terrain grid, and a clearance preview that marks any collision before the player commits.

22.4 Painting by dragging. Paths, queues, scenery painting (trees, plants, gardens, walls, fences), ground paint, land purchase, patrol zones and terrain all work by drag. Terrain tools select an area, then raise or lower it by dragging up or down; each 1 m step shows its cost before release.

22.5 Info panels. Tapping a ride, guest, staff member, stall, shop, facility or path item opens its panel. Ride panels show 9.15. Guest panels show needs as bars with numbers, cash, items, thoughts, current goal, and the rides ridden. Staff panels show level, wage, zone, duties, and what it is doing now.

22.6 Ride camera (Phase 5). Every tracked ride and every flat ride with seats can be watched from a rider's seat: the front seat of the first train for tracked rides. The camera switches to perspective, follows the vehicle and returns to the park view on exit. It shows no rating effects and changes nothing in the simulation. Reduce motion softens it (21.5).

22.7 Windows. Mouse and keyboard use the same windows and panels as touch. Mouse: left click acts, right drag or middle drag pans, wheel zooms. Keys: rotate view, speeds (pause, 1, 2, 3 for 1x, 2x, 4x), undo, open build menus, close panel. Key bindings are listed in UX.md.

22.8 Always on screen: cash (one tap opens finance), date, light cycle phase icon (from Phase 5, 16.6), guests in park, park rating (from Phase 3), weather (from Phase 3), speed controls, the current objective and its next milestone.

22.9 What panels and previews may show. A tool preview or an open panel never causes simulation work (ARCHITECTURE 5.4). So every value this document asks a panel, readout or preview to show is one of these:
- a value the simulation already keeps: for each ride its E, I, N, E_app, fair price, suggested price, capacity per month, slots, expected wait W, condition and reliability, and its ledger totals (13.2); for the park its G_cap, F_entry, park value (kept as a running total of what counts in 13.7, updated on every build, demolish and month end), rating parts (17.1), thought summary (8.3), research progress and running totals (7.22); for each guest its record (7.1);
- a pure calculation from kept values that changes nothing and draws no random number, such as the cost and clearance in a command check, research days left (15.4), "Suits about p% of guests" (RATINGS 11), and the builder's "train can reach here" estimate (10.8);
- or "not known yet", shown as a dash with that phrase on tap. Examples: ratings and capacity of a tracked ride before its first passed test; a scenery bonus marked dirty and not yet recomputed (the old value is shown with "updating"); a walking distance whose route field has not been built.

## 23. Phase table

Phases follow brief section 12. A system is built in the phase named here and not earlier. "Later" content uses data definitions that may exist earlier as files but are not enabled.

| System | Phase | Notes |
|---|---|---|
| Fixed tick, seeded streams, speeds, building while paused | 1 | prototypes use it; complete in 2 |
| Track builder on touch, physics, measurement, test run for one steel coaster | 1 | prototype only |
| Crowd walking prototype (placeholder guests) | 1 | |
| Look prototype (coaster, carousel, food stall, guests, trees, terrain) | 1 | |
| Map terrain as authored (no terrain tools), paths, queues, path items | 2 | |
| Steel looping coaster type, full test run rules, stalls and rollbacks | 2 | 10, 9.14 |
| Carousel, spinning cups, swinging ship | 2 | ROSTER |
| Burgers, fries, soft drinks stalls; restrooms; benches; bins | 2 | ROSTER |
| Guests: needs, cash, ride choice, price refusal, queues, litter, sickness, lost and stranded, leaving | 2 | 7 |
| Thoughts and the thought summary | 2 | 8 (weather, night, VIP and group thoughts come with their systems) |
| Ratings: coaster formula, flat ride formula, why lines, E_app with age | 2 | RATINGS; scenery bonus from 3; weather multiplier from 3 |
| Ride operation: loading rules, circuit and timed and power modes, cycles, capacity, age, reliability, inspections, breakdowns, repairs | 2 | 9 |
| Handymen and mechanics (whole park, no zones) | 2 | 12 |
| Ledger, admission modes, daily charges, monthly statement | 2 | 13 (no loans) |
| Objective tracking for the slice scenario, milestones | 2 | 20 |
| Save, load, autosave, undo | 2 | 21.1, 21.2 |
| Separate volumes, text size | 2 | 21.5 |
| Park rating | 3 | 17.1 |
| Yearly awards | 3 | 17.3 |
| Research | 3 | 15 |
| Loans | 3 | 13.5 |
| Marketing | 3 | 14 |
| Graphs | 3 | 13.8 |
| Weather, climates, temperature, item weather weights, E_app weather multiplier | 3 | 16.1 to 16.5 |
| Security guards, vandalism, entertainers | 3 | 12.4, 12.5, 7.16 |
| Patrol zones, staff training | 3 | 12.6, 12.7 |
| Terrain tools, water, land purchase, underground building | 3 | 5.3 to 5.5, 5.9 |
| Scenery system, scenery value, ride scenery, tunnel, water and theme bonuses | 3 | 18, RATINGS 9 |
| General scenery set, lamps (as scenery), queue screens, small and large fountains, garden beds, and the Classic fairground theme | 3 | the other 7 themes in 4 |
| Information kiosk (maps and umbrellas) | 3 | needed with weather |
| Transport rides: miniature railway, monorail, chairlift; multiple stations | 3 | |
| Block sections with multiple trains, block brakes, crashes | 3 | 10.6, 9.12 |
| Colorblind-safe overlays | 3 | |
| The rest of the roster in brief section 8 | 4 | ROSTER phase column |
| 20 campaign scenarios and the tutorial | 4 | SCENARIOS |
| Sandbox | 4 | 4.2 |
| Scenario editor | 4 | 4.3 |
| Track designer, saved designs, built-in designs | 4 | 4.4 |
| Ride camera | 5 | 22.6 |
| Light cycle (day and night), lamps lighting paths, f_night | 5 | 16.6 |
| Fireworks show editor and shows, show speed rules | 5 | 19 |
| Guest groups (families, teens, adults) and VIP guests | 5 | 7.18, 7.19 |
| Reduce motion setting | 5 | with the ride camera; checked again in 6 |
| Audio, accessibility and performance passes; store listing | 6 | |

## 24. After 1.0

Nothing here is built for 1.0. One paragraph each.

24.1 Water park. Pools, water slides and changing rooms would be new ride and facility definitions. Pools are a fixed footprint "area ride" like the hedge maze with a capacity and a swim time. Slides are tracked rides with their own families. Changing rooms are a facility that guests must pass before a pool. A new "wet" guest flag would block other rides until the guest dries. All of this fits the data-driven ride system without core changes except the wet flag.

24.2 Animal enclosures and safari rides. Enclosures would be scenery-like areas bounded by fences, holding animal definitions with simple needs (food, space) that handymen or a new keeper role tend. Guests gain happiness from viewing them, using the same "value within 2 tiles" rule as scenery. Safari rides are tracked transport rides whose rating bonus counts animals in view the way RATINGS 9 counts scenery.

24.3 Freeform spline track and curved paths. An optional builder mode where the player drags control points and the game fits a spline, snapping its ends to the tile grid so stations, clearance and supports still work per tile. Physics and ratings already run on a center line, so only the builder and the clearance check change. Curved paths would need a path graph not tied to tile edges, which is a large change to guest movement; it is the riskiest item.

24.4 More scenario packs and scenery themes. New scenarios are data files under data/scenarios/ and new themes are scenery definitions with a theme tag. Packs would ship as part of a game update, since there is no download or import.

## 25. Assumptions I made

1. Calendar: a 60 s day at 1x, 8-day months, 12-month years with a real winter (16.1). This keeps a month at 8 minutes for phone sessions and a year at 96 minutes.
2. Two time scales: motion is real speed, the calendar is compressed, and a guest's visit spans 18 to 36 days (6.3).
3. 20 ticks per second holds for the game state. Coaster physics needs substeps (10.4, about 200 Hz) for g values; that is inside the coaster-engineer's area.
4. Steep slope is 8 m per tile (about 63 degrees); curve radii are about 6, 10 and 18 m; a tight 1 tile curve family is added for mouse, spinning, kart, car and dark rides (10.1). The coaster-engineer may refine geometry.
5. The guest limit is 2,000, the performance target in brief section 6.
6. Stalls have no stock to order; each sale charges its stock cost (11.2).
7. Handymen also repair vandalized path items (12.2), and security guards only deter vandalism (12.4).
8. Rider crashes are kept, shown without injuries, riders "checked by first aid staff and sent home" (9.12). See open question 2.
9. Research shows the name of the item being researched, for clarity (15.4).
10. Coasters have one station; transport rides have up to four (10.8).
11. Land can be bought, never sold (5.5).
12. The game is English only for 1.0, with every string in a translation table (8.1). See open question 3.
13. Every guest updates on the same staggered schedule; no camera-based update rate (6.6).
14. The Phase 2 slice has no weather (every day partly cloudy at 20 °C), a hidden park rating fixed at 500, and no loans (16.3, 17.1, 23).
15. Player-made scenarios do not count toward campaign unlocks (4.3).
16. The brief lists 12 thrill ride entries when both drop towers and both ships are counted, not 10. ROSTER has all 12.
17. Money shows with a "$" sign (1.2). See open question 4.
18. Light and dark follow a 10 day light cycle, not the calendar day, so a night (3.5 minutes at 1x) can hold a full fireworks show (16.6). There is no time of day on screen. See open question 1.
19. Transport rides are attractions only; guests never ride them to get somewhere (9.5). See open question 6.
20. "Within n tiles" is a square, not a circle (1.7), so every surroundings rule can be served from stored per tile counts (7.22).
21. Guest money was doubled in this revision (fair prices, item prices, guest cash, cash machine), because honest ride throughput per month (9.6) made parks earn too little. Build costs, wages and running costs did not change (ECONOMY 4, 5).
22. A guest's position is a movement segment (6.5), as ARCHITECTURE 8.1 stores it.
23. Rescue scenarios start with ride and stall prices at 1.3 × fair and the entrance fee at 1.1 × fair, so the fault is visible but the park still gets some guests (SCENARIOS 7, 12, 17).

25.2 Details owned elsewhere. These are thin in this document on purpose. Each has an owner and a due point.

| Detail | Owner | Where | Due |
|---|---|---|---|
| Random stream list and algorithm | sim-engineer | ARCHITECTURE 5.6 | Phase 1 |
| Save contents and format | sim-engineer | ARCHITECTURE 11 | Phase 1 |
| Data file schema and id rules | sim-engineer | ARCHITECTURE 9 | Phase 1 |
| Piece geometry (entry and exit frames, lengths) | coaster-engineer | a track catalog file in docs/ | Phase 1, before the prototypes end |
| Friction, drag, lift and launch force constants | coaster-engineer | the same file, with the loaded and empty lap rule of 10.5 | Phase 1, before the prototypes end |
| Pathfinding and route field budget at 2,000 guests | sim-engineer | ARCHITECTURE 8.3 and 16, measured by the crowd prototype | Phase 1, prototype review |
| Colorblind palette and pattern list | ux-designer with the art lead | UX 15.1 | Phase 3 |
| Bot runs on every scenario target | game-designer with the bot | a dated tuning file in docs/design/ | Phase 4, before release |

## 26. Open questions for Bart

Each question has my recommendation, which the design uses until you answer.

1. Pacing. At 1x a game day is 60 s, a month 8 minutes and a year 96 minutes (24 minutes at 4x). A scenario runs 2 to 5 game years: about 3 to 8 hours at 1x, or 50 minutes to 2 hours at 4x. Day and night are a separate 10 day light cycle: 10 minutes at 1x (5.5 minutes of day, 3.5 of night) and 2.5 minutes at 4x, about 9.6 nights a year. A fireworks show (1 to 3 minutes) has music only at 1x; at 4x it passes in 15 to 45 s, muted. Rides carry what real motion allows, about 144 riders a month for a carousel, so a $4,500 flat ride pays for itself in about 15 game months (2 hours at 1x) in a spring month. Counted over a whole temperate year, with the winter and the staff a park needs, a desk model of 2026-12-16 puts it closer to 2 years. Is this the feel you want? Recommendation: keep it for the Phase 2 slice and decide after your first playtest; the two knobs are a longer day (more motion per month: faster payback, slower calendar) and guest money (ECONOMY 15).
2. Crashes with riders. The design keeps them, with smoke, no injuries, and riders sent home. Recommendation: keep them; they are rare, need a brake fault or a bad layout, and give the safety rules meaning.
3. Languages. Recommendation: English only for 1.0, with every string in a table so translation can follow.
4. Money sign. Recommendation: keep "$"; it is the clearest sign for a fictional currency.
5. Curve sizes. The brief names three curve radii; the design adds a fourth, tight (about 2 m), for the wild mouse, spinning coaster, go-karts, car ride and story ride (10.1). Recommendation: keep it; those rides need hairpin turns.
6. Transport rides. Guests ride them as attractions and get off where they boarded; they never use them to get from one part of the park to another (9.5). Recommendation: keep this for 1.0, because routing guests through rides adds a second kind of path search and a new way to strand guests; it can come after 1.0.

## 27. Brief coverage

Every bullet in brief sections 5, 7, 8 and 9 and the file and section that covers it.

| Brief | Bullet | Covered in |
|---|---|---|
| 5 | Scenario play with a stated objective and a deadline | DESIGN 20, SCENARIOS |
| 5 | Tile grid with corner-height terrain, underground track and paths | DESIGN 5.1 to 5.3, 5.7, 5.9 |
| 5 | Ride ratings for excitement, intensity and nausea from what the ride does | RATINGS 1 to 11, DESIGN 10.4 |
| 5 | Guests with needs, cash, preferences and readable thoughts | DESIGN 7, 8 |
| 5 | Four staff types with patrol zones | DESIGN 12 |
| 5 | Research funding, loans, marketing campaigns, awards and a park rating | DESIGN 15, 13.5, 14, 17; ECONOMY 8 to 10 |
| 5 | Breakdowns, inspections and crashes | DESIGN 9.9 to 9.12 |
| 5 | A scenario editor | DESIGN 4.3 |
| 5 | A track designer, track designs saved and reused in any park | DESIGN 4.4 |
| 5 | A much larger ride list and themed scenery sets | ROSTER 2 to 10, DESIGN 18.6 |
| 5 | Scenery near a ride raises its excitement rating | DESIGN 18.5, RATINGS 9 |
| 5 | Ride camera in the front seat | DESIGN 22.6 |
| 5 | Day and night with park lighting | DESIGN 16.6 (10 day light cycle), 7.22, 11.7 |
| 5 | Fireworks show editor timed to music | DESIGN 19.1 to 19.4; speeds and pause 19.5 |
| 5 | Guests in groups (families, teens, adults) and VIP guests with demands | DESIGN 7.18, 7.19 |
| 5 | Staff training | DESIGN 12.6, ECONOMY 7 |
| 5 | Free sandbox mode | DESIGN 4.2 |
| 5 | Pools, water slides, animal enclosures and safari rides after 1.0 | DESIGN 24.1, 24.2 |
| 5 | Freeform spline track and curved paths after 1.0 | DESIGN 24.3 |
| 5 | Piece-by-piece build window on touch with large buttons | DESIGN 22.2 |
| 5 | Short goals suit phone sessions | DESIGN 3.2, 20.4; SCENARIOS milestones |
| 5 | Leave out card packs, premium currency, wait timers, online requirements, buried finances | DESIGN 3.4, 13.4, 22.8 |
| 7 | Simulation separate from rendering, fixed tick, seeded RNG, never reads frame delta, same seed same park | DESIGN 6.1, 6.5, 6.6 |
| 7 | Speeds pause, 1x, 2x, 4x; build while paused | DESIGN 6.7, 6.8 |
| 7 | Far guests may update less often if determinism holds | DESIGN 6.5, 6.6, 7.22 (segments and stored counts instead) |
| 7 | Every ride, stall, scenery item and coaster type is a data definition plus a mesh builder | DESIGN 1.6, ROSTER 1 |
| 7 | Track is a chain of pieces with entry, exit, direction, slope, bank, center line, allowed types | DESIGN 10.1, 10.2; ROSTER 2.3 |
| 7 | Piece catalog (straights, three slope classes, three curve radii, banked curves, S-bends, helixes, loops, corkscrews, inline rolls, half loops, chain lifts, launches, brakes, block brakes, stations, photo sections) | DESIGN 10.1 |
| 7 | Physics forces and the recorded measurements | DESIGN 10.4, RATINGS 2 |
| 7 | Ratings from measurements, base values, scenery, tunnels, water; extreme g pushes intensity past acceptance | RATINGS 4 to 10, DESIGN 7.8 |
| 7 | Test run before opening; stall, rollback, crash | DESIGN 9.14, 9.12, 10.5 |
| 7 | Block sections allow more than one train | DESIGN 10.6 |
| 7 | Needs: hunger, thirst, restroom, energy, nausea, happiness | DESIGN 7.5, 7.6 |
| 7 | Cash, preferred intensity, nausea tolerance, carried items | DESIGN 7.3, 7.12 |
| 7 | Pick rides by rating fit, queue length and price; refuse rides too expensive for excitement and age | DESIGN 7.8, 7.9; ECONOMY 4.2; RATINGS 13 |
| 7 | Litter, sickness, getting lost, leaving | DESIGN 7.13 to 7.17 |
| 7 | Thought list per guest and park summary | DESIGN 8 |
| 7 | Pathfinding holds at 2,000 guests | DESIGN 7.21, 7.22; budget owned by the sim-engineer (25.2) |
| 7 | Admission: entrance fee, ride prices or both, set by scenario | DESIGN 13.1, SCENARIOS |
| 7 | Monthly statement, loans with interest, marketing, graphs for guests, cash and park value | DESIGN 13.2 (ledger totals) to 13.8, 14 |
| 7 | Research funding and category priorities; unlocks over time | DESIGN 15 |
| 7 | Handymen, mechanics, security, entertainers; patrol zones, wages, training | DESIGN 12; ECONOMY 7 |
| 7 | Reliability drops with age; inspection interval setting | DESIGN 9.9 |
| 7 | Rain sells umbrellas and empties outdoor rides | DESIGN 16.4, 7.8, 7.11 |
| 7 | Park rating and yearly awards | DESIGN 17 |
| 7 | Autosave and save on app pause | DESIGN 21.1 |
| 7 | Undo for building actions | DESIGN 21.2 (batches, piece modifiers and speeds) |
| 7 | Playable tutorial scenario | SCENARIOS 2 |
| 7 | Accessibility: colorblind overlays, text scaling, reduce motion with softer ride camera, separate volumes | DESIGN 21.5 |
| 8 | 18 coaster types | ROSTER 2 |
| 8 | Thrill rides (12 entries) | ROSTER 3 |
| 8 | Gentle rides and attractions (14) | ROSTER 4 |
| 8 | Transport rides (3) | ROSTER 5, 2.6 |
| 8 | Water rides (6) | ROSTER 6 |
| 8 | Food and drink stalls (17); salty food raises thirst; hot drinks in cold, cold drinks in heat | ROSTER 7; DESIGN 11.4, 16.5 |
| 8 | Shops: balloons, hats, T-shirts, plush toys, sunglasses | ROSTER 8 |
| 8 | Information kiosk (maps and umbrellas), on-ride photo booths | ROSTER 8; DESIGN 11.5 |
| 8 | Restrooms, first aid room, cash machine | ROSTER 9; DESIGN 11.6 |
| 8 | Benches, litter bins, lamps, queue-line screens, fountains, gardens | ROSTER 9; DESIGN 11.7, 11.8 |
| 8 | Eight scenery themes with walls, roofs, props and trees | ROSTER 10; DESIGN 18 |
| 8 | 20 original parks from a flat starter field to hard maps | SCENARIOS 3 to 22 |
| 8 | Six objective types | DESIGN 20.1; SCENARIOS 23 |
| 8 | Scenarios unlock in groups | DESIGN 20.6; SCENARIOS 1 |
| 8 | Modes: campaign, sandbox (money optional), scenario editor, track designer | DESIGN 4 |
| 9 | Build window: large buttons, ghost preview, Build, Undo, demolish last, 48 dp | DESIGN 22.2, 10.2, 21.2, 22.9 |
| 9 | Camera follows the build point; drag pans, pinch zooms, twist or buttons rotate | DESIGN 22.1, 22.2 |
| 9 | Height marks and clearance preview before committing | DESIGN 22.3, 5.8 |
| 9 | Paths and scenery paint by dragging; terrain raises and lowers by dragging | DESIGN 22.4, 5.3 |
| 9 | Every ride, guest, staff member and stall opens an info panel on tap | DESIGN 22.5 |
| 9 | Windows build with mouse and keyboard, same windows | DESIGN 22.7 |

Result: every bullet in brief sections 5, 7, 8 and 9 has a section. Section 9 is covered at the rules level here; its layout is the ux-designer's UX.md.


## 28. Changes after the first review

One line per change, with the finding id from docs/reviews/qa-2026-12-07.md or the letter from the lead's revision request.

| Id | Change |
|---|---|
| H1 | Land adds nothing to park value (13.7, ECONOMY 11). Park value targets and milestones reset: scenario 4 $60,000, 6 $35,000, 14 $160,000, 19 $70,000, 20 $350,000; starting values stated where objects exist. |
| H2 | Every new ride, stall and shop starts at its suggested price for the park's admission mode (9.7, 11.3, ECONOMY 4.5). Scenario fees start at the suggested fee for the starting park ($4.50 "Both", $9.00 "Entrance only"); rescue scenarios use 1.1 × fair (13.1, SCENARIOS 1.1). |
| H3, B | Light cycle of 10 days separate from the calendar day; night 3.5 minutes at 1x (16.6). Shows start 15 s into the night and always end inside it; sound and picture rules for 2x, 4x and pause (19.4, 19.5). f_night 0.8, 0.9 with a show (7.4). |
| H4 | Income targets recomputed from honest capacity with headroom: scenario 2 $2,500, 9 $6,000 × 2, 11 $9,000 × 3, 17 $14,000 × 3 (SCENARIOS). |
| H5 | ROSTER 2.6 gives the nine other tracked rides support price, height, top speed, lift or drive speed, banks, clearance, vehicles and families; they use spacing, not blocks (10.6, 10.9). |
| M1 | "Hour" names no unit: clock removed, second boundary and light cycle added (6.2); capacity is per month (9.6, ROSTER Cap/mo); ECONOMY 14 payback claims redone (about 15 months for a flat ride). |
| M1 | Guest money doubled (fair prices, item prices, guest cash, cash machine, thresholds in 7.7, 7.17, T51) so parks still earn with honest capacity (ECONOMY 4, 5). |
| M2 | Ride slots are capped at half the ride's capacity per month (7.4); slice and samples recomputed (SCENARIOS 24, ECONOMY 14). |
| M3 | Pay-off and income scenarios eased: scenario 6 cash $12,000 and value $35,000; 12 loan $40,000 and 650 guests; 19 loan $60,000 at 10% and cash $8,000; guest targets in 1, 8, 10, 13, 18 lowered. Bot runs required before release (25.2). |
| M4 | Scenario editor can set ride state, condition, price rules, litter, broken items, staff and guests at start; named layouts are stored in the scenario and checked by a data test (4.3, 4.4, SCENARIOS 1.1). |
| M5 | Transport rides are attractions only: guests return to their boarding station (9.5); scenario teaching text changed (9, 11, 13, 18). Open question 6. |
| M6 | Roads are laid with path pieces and checked by the editor (4.3, 5.5); ramps and level gates for scenarios 2, 9, 13, 16, 17, 18. |
| M7 | Global tie and order rule (1.7), applied in 5.3, 7.8, 7.13, 7.21, 8.3, 12.2, 12.3. |
| M8 | RATINGS 14.3 now 29.0 m/s from a 46 m drop (E 2.34); 14.2 now 33.5 m/s (E 7.83, I 6.81, suits 53%). |
| M9 | Nausea gains 120, 90, 65, 45 per point and decay 0.6 per second, with a worked example (7.3, 7.5). |
| M10 | Owners and due points for thin details (25.2). |
| M11 | Checked: UX 10.1 and 10.6 hold the coffee row, source link, Send feedback and the company site. No change. |
| M12 | Scenario-placed objects count at list cost with their set age (13.7). |
| L1 | Visit length is 18 to 36 game minutes (6.3, assumption 2). |
| L2 | Bowl and bag added to the container list (11.4). |
| L3 | No guest rides above 9.90; X07, X08, T05 and RATINGS 1 use 9.90. |
| L4 | 14.2 f_market matches ECONOMY 10.2. |
| L5 | ECONOMY 14.1 includes f_weather; ECONOMY 2.5 says the totals include entrance and exit. |
| L6 | Water coaster default is 1 train (ROSTER 2.4). |
| L7 | Sandbox sizes include 80 (4.2). |
| L8 | Car ride, spin drum and stand-up coaster added to research in scenarios 8, 9 and 18. |
| L9 | Vertical loops removed from research in scenarios 3 and 10. |
| L10 | 1.6 reworded: rules read fields; names only say which items carry a field. |
| L11 | Tight curve kept; now open question 5. |
| L12 | Pillar says "no real-time waiting". |
| L13 | Coasters objective uses E, not E_app (20.1). |
| L14 | 3.3 says 2 to 5 game years. |
| L15 | ECONOMY 13 notes rescue exceptions; the doubled guest cash puts scenarios 15 and 19 inside their band. |
| L16 | Integer path for λ (7.4). Physics float use stays with ARCHITECTURE 5.7. |
| L17 | Built-in designs and named layouts are made through the bot in Phase 4; the lead schedules it (4.4). |
| Low, transport rows | ROSTER 2.6 adds capacity, covered and small rider facts for transport rides. |
| C | Movement is segments; position is defined every tick with no per tick work (6.5); 7.22 lists how each surroundings rule reads a stored count. Thought summary uses daily buckets (8.3). |
| D | 10.2 and 22.2: hide only what a type can never build; show not researched, not available and too tall pieces disabled with the reason. |
| E | Undo covers piece modifier and speed changes; batches are one entry (21.2). |
| F | Ledger keeps monthly totals per category and source for life and entries for two months; every stat reads totals (13.2, 9.15). |
| G | SCENARIOS 2 rewritten to UX 14's 18 steps, with a pre-built restroom and mechanic. |
| I | Research codes spelled as words ("Coaster 2", "always") in ROSTER, DESIGN 15.3 and SCENARIOS 1.3. |
| J | Panels and previews show only kept values, pure calculations or "not known yet" (22.9). Section 21 is not renumbered; autosave is still 21.1. |
| Other | VIP max visit fixed from 1 day to 1,800 s (7.19). |

Changes after the recheck (docs/reviews/qa-2026-12-07-recheck.md), made 2026-12-16 for the beta push.

| Id | Change |
|---|---|
| N1 | Pay off scenarios now build their park from starting cash and repay a smaller loan: scenario 6 cash $30,000, loan and maximum $18,000 at 8%, park value $25,000; scenario 12 cash $40,000, loan and maximum $12,000 at 8%, 300 guests; scenario 19 cash $35,000, loan and maximum $30,000 at 10%, park value $40,000. Milestones scaled to match. A desk model (park built at once, then profit repays) wins each at park rating 600 with at least 5 months to spare, and fails each at 500. The bot confirms before release (25.2). ECONOMY 13 notes the pay off exception. |
| N2 | 19.4: a show ends at position 11,100 at the latest, 300 ticks (15 s) before dawn. |
| L18 | ROSTER Cap/mo is rounded down, as 9.6 says: rocket tower 76, free fall tower 69, flip gondola 102, rising ring 147, swing tower 139, motion simulator 42, haunted house and fun house 106. ECONOMY 14.1 capacity sum is 780. |
| L19 | 7.22 says the stored dirt total is litter + 3 × vomit (as in 17.1), keeps a vomit count beside it, and says how T34, T35 and the VIP demand read them. |
| L20 | SCENARIOS 5: about 30% to 40% of guests turn back at the gate, with the cutoff rule and an example. |
| L21 | Scenario 1's target lowered from 250 to 220 guests (rating 550 unchanged), for about 10% to 25% headroom. |
| L22 | The earning notes of scenarios 6, 12 and 19 recomputed with the new numbers (loan + interest + 1.2 × value target − cash). |
| L23 | Marketing cost grows with the park: the larger of a minimum (the old price) and a rate per guest slot × G_cap, fixed when the campaign starts (14.2, ECONOMY 10.1). Park advertising returns about 1.7 to 1 in a small park, about 2.5 to 1 in a big one in summer, and about break even in winter. ECONOMY 14.2 and 15 updated. |
| Slice | SCENARIOS 24 gets its own map (hills outside the owned land, gate on the last owned row, a short free start path), the map recipe format (24.1), a 20 minute walk through at 1x (24.2), the park starting Open and running, and the coaster milestone moved to 3rd. Files: data/scenarios/clover_meadow_slice.json and data/balance/economy.json. |
| Sandbox | SCENARIOS 25: a Phase 2 sandbox park, Wide Meadow, data/scenarios/sandbox_meadow.json. |
| Other | SCENARIOS 3 and 5 moved their entrance onto the last owned row, since DESIGN 5.6 puts the gate on owned land (scenario 1 at y 41, scenario 5 at y 43). |
| Slice map | The slice map is 64 by 48 with owned land x 4 to 59, y 2 to 41, and no trees inside, so the reference coaster fits east of the start path. The gate, road and start path did not move (SCENARIOS 24). |
| Reference coaster | SCENARIOS 24.3 and data/balance/reference_coaster.json: a 25 m lift (a steep drop needs at least 25 m with the real pieces), trim brake, loop, two airtime hills, a banked turn high and slow, a hop, 6 brakes. 512 m, E 5.59, I 6.62, N 3.35, $11,511 with a 5 car train. Reshaped after the lateral g fix. |
| 9.6 | The dispatch interval leaves out the time a vehicle stood empty in the station, so a quiet ride keeps its capacity and slots (matches DECISIONS 2026-12-16). |
