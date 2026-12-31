# Scenarios

Design document. Owner: game-designer. Cited as SCENARIOS n.

The tutorial and 20 campaign scenarios. All names, maps and numbers are original and are starting values for balance. Scenario files go in data/scenarios/ in Phase 4; the slice scenario (section 24) and the Phase 2 sandbox (section 25) are built in Phase 2.

## 1. Conventions and groups

1.1 Map description.
- Coordinates are tiles (x, y), x east, y south, from (0, 0) in the north-west corner. Ranges are inclusive: "x 4 to 43" is 40 tiles.
- Heights are terrain corner heights in meters. "Flat at 12" means every corner is 12 m.
- Shapes use the distance r in tiles from a named center to each corner point. A height rule like "h = 30 − 2 × (r − 12)" is evaluated per corner and rounded to the nearest meter. After all shapes are applied, the map is smoothed with the 4 m per tile rule (DESIGN 5.2) by raising the lower corner of any pair that breaks it.
- Water is given as a level and a tile area. Tiles in the area get that water level; where the terrain is above the level, there is no water.
- "Scatter N trees of kinds A, B in area, seed S" means the scenario author places them with the editor's scatter tool using that seed, then saves; the saved file holds the final positions.
- Owned land, land for sale and the public road are listed. Everything else is Not available.
- When a scenario says "existing", the objects are placed in the file with the stated settings (DESIGN 4.3 step 2).
- The public road is laid by the author with road path pieces (DESIGN 4.3): flat, or rising 2 m per tile, elevated on supports where the ground is lower. Where a scenario names a ramp, it is part of the road. The gate's 3 tiles are leveled to the stated height, and the editor refuses to save until the road joins the arrival point to the gate.
- A named layout (for example "gristmill_wood") is a tracked ride stored in the scenario file as its pieces, measurements and ratings. It is made in Phase 4 in the track designer through the bot (DESIGN 4.4). Its stated ratings are targets that a data test checks within 0.30.
- Entrance fees: every scenario with a fee starts at the suggested fee for its starting park (ECONOMY 4.5): $4.50 for an empty "Both" park and $9.00 for an empty "Entrance only" park. Rescue scenarios state a multiple of the fair value instead.
- Targets were rechecked in the first review against honest ride capacity (DESIGN 7.4, 9.6) and the doubled guest money (ECONOMY 4). They are desk estimates with about 20% to 40% headroom; the bot must confirm each before release (DESIGN 25.2).

1.2 Fields every scenario has: group, difficulty (1 to 5), climate, start date, admission, starting cash, starting loan, maximum loan, interest rate, guest cash range, land price, guest limit (2,000 unless stated), starting park rating (500 unless stated), available content, researchable content in research order, objective, deadline, milestones, and what it teaches.

1.3 Content shorthand. "Basics" always means the items marked "always" in ROSTER (restrooms, benches, bins, lamps, queue screens, plain paths, small fountain, garden beds, general scenery). Research lists start with the highest priority item.

1.3a Vandalism and security guards (DESIGN 12.4). The scenario file's top-level "vandalism" switch is on in scenario 10 (Lantern Bay Boardwalk, which teaches it), in every later scenario (11 to 20) and in the sandbox. It is off in Clover Meadow and in scenarios 2 to 9, so no bench is smashed before the player has met guards. A scenario that should be calm for a reason of its own would say so here; none does yet.

1.4 Groups and unlocks (DESIGN 20.6).

| Group | Name | Scenarios | Opens when |
|---|---|---|---|
| A | Opening Season | 1 to 5 | at the start |
| B | Growing Pains | 6 to 10 | 3 of group A are won |
| C | Rough Country | 11 to 15 | 3 of group B are won |
| D | Master Builder | 16 to 20 | 3 of group C are won |

The tutorial is open from the start and is not in a group.

1.5 Phone sessions. Every scenario has five milestones. Each is sized so a player can finish one in about 5 to 15 minutes of play at 2x or 4x. The deadline is long; the milestones are the short goals.

## 2. Tutorial: First Gates

This section and UX 14 describe the same 19 steps. UX 14 owns what the screen shows; this section owns the map, the starting park, the marks and the checks. Step numbers match. File: data/scenarios/s00_first_gates.json. The steps and checks are data in src/tools/tutorial.gd.

Changed on 2026-12-23 so the first guest rides at about 2 minutes and the first coaster feels like a treat (UX 14 says why). The engine cannot place an existing park yet (26.2), so there is no restroom, mechanic or path stubs at the start: step 9 hires the mechanic, and a coaster is joined to the paths with one tap.

Map: 40 by 32, base 12, grass. Owned x 2 to 37, y 2 to 29. Entrance at x 13 to 15, y 29, facing south; road from (14, 31) to the gate. 16 oaks (seed 11) and 14 pines (seed 12) outside the owned area. Since 2026-12-24 the land round the tutorial ground has some life, and the ground the tutorial builds on (x 7 to 28) stays flat and free: a brook comes in at the north east corner and runs south to a small pond round (34, 23), water level 11 in a bed cut to 10 (the pond floor at 9); a low hill in the north west corner and another off the south west corner; clumps of oak, birch and bush on both, pines by the head of the brook, reeds round the pond and a few rocks on its banks.

Starting park: a paved path from the gate north, (14, 28) to (14, 20). The park is open and time runs at 1x from the start, so guests walk in while the player builds the first ride.

Rules: no climate (fixed fair weather, so rain never slows the first guests), start 1 May Year 1, admission Rides only, cash $25,000, no loan, maximum loan $0, guest cash $60 to $120, guest limit 300, starting rating 500, no live rating. Available: basics (restroom, bench, bin, lamp, queue screen, trees, bush, hedge, flower bed, small fountain), carousel, spinning cups, junior coaster, burgers, soft drinks. No research. Objective: 40 guests in the park, no deadline. Milestones: open 2 rides; open a food stall and a drink stall; open the junior coaster; hire a handyman. (Until 2026-12-24 the goal was 100 guests and the last milestone 50 guests. The fixed rating of 500 and the tutorial park hold about 110 guests at most, so 100 took 3 months of game time, 6 to 9 minutes at 4x after the steps, and one qa run hung at 98. A scratch run with the tutorial park built on day one took about 5.3 guests a day; the steps end at about 17 to 20 guests, so 40 comes about 4 game days later, about 2 minutes at 2x and 4 at 1x. The guest milestone went so the goal page shows one guest number.) With no deadline the only way to lose is cash below zero at three month ends in a row; see the open question in the tutorial report.

Marks are drawn by the tutorial on the ground; they are not park objects, and a check never needs the exact spot. A step ends when the park state shows its check, whichever way the player did it. If the player undoes or removes something a later step needs, the tutorial returns to the step that built it. Steps 1, 4, 5, 6, 16 to 19 stay done once done (a moment, not a thing); 4 and 5 start again if the carousel is rebuilt, 16 if the coaster is.

| Step | The player is asked to | Marks | Check that ends it |
|---|---|---|---|
| 1 | Look around: pan and zoom | none | the view panned and zoomed once each |
| 2 | Build a carousel, then its entrance and exit | x 8 to 10, y 22 to 24 | a flat ride with an entrance and an exit (any spot, any flat ride) |
| 3 | Connect it to the path | none | its entrance and exit join paths that lead to the gate (RideLink) |
| 4 | Open the carousel | none | it is open (or broken down) |
| 5 | Watch the first guest get on | none | it has had a rider |
| 6 | Tap a guest and see what they are doing and how they feel | none | a guest panel was opened |
| 7 | Place a burger stall and a drink stall | (15, 24) and (15, 25) | a food stall and a drink stall exist; they start at their suggested prices |
| 8 | Put a bin and a bench beside the path | the east edges of (14, 22) and (14, 23) | a bin and a bench on any path |
| 9 | Hire a handyman and a mechanic | none | one of each employed |
| 10 | Lay a path to the coaster site | (15, 20) to (19, 20) | a plain path that leads to the gate reaches x 19 or more near row 20 |
| 11 | Place the junior coaster's station | x 22, y 15 to 20, trains leaving north | a junior coaster (any tracked ride) has a station |
| 12 | Lift to about 10 m, then level out | the dotted route | a chain lift, the track 6 m or more above the station, and the open end level; or the circuit closed |
| 13 | Turn back and drop to the ground | the dotted route | the open end points the opposite way to the station, then is level and within 2 m of the station's height; or the circuit closed |
| 14 | Close the circuit | none | circuit closed (by Close circuit or piece by piece) |
| 15 | Test | none | the circuit is closed and the ride has ratings |
| 16 | Place the entrance and exit, connect, open | none | the coaster has both gates, is connected and is open |
| 17 | Ride it | none | the ride camera was used |
| 18 | Check the money | none | the money page was opened |
| 19 | Read the goal | none | the goal page was opened; the tutorial ends and the objective plays on |

The suggested coaster, built with the real buttons on this map: station of 6 tiles at x 22, y 15 to 20, heading north; Up and Lift, 4 pieces to 9 m; flat, 1 piece (the lift turns itself off, 11 m); Right, 3 pieces (a bank change and two banked medium curves, now heading south at x 27); Straight, 1 piece (back to level); Down, 4 pieces; flat, 1 piece (2 m above the ground); Close circuit finds the last 11 pieces. 25 pieces, about $3,000 with the station. It fits in x 22 to 29, y 3 to 23. The dotted route follows it. A player who builds something else is never told it is wrong: the checks only ask for a lift, a way back down and a closed circuit.

## 3. Scenario 1: Clover Meadow

- Group A, difficulty 1. Teaches: placing rides, queues, stalls and staff; reading thoughts; prices.
- Map (as built, 2026-12-24): Clover Meadow ships as the slice file (section 24): 64 by 48, flat at 12, grass. A stream down the west side, water level 11 in a bed cut by a chain of small hollows; a low hill in each south corner; a small dip at 44,46 outside the fence. Owned x 4 to 59, y 2 to 41. Entrance x 23 to 25, y 41, facing south; road from (24, 47); start path north to y 31.
- Climate Temperate. Start 1 March Year 1. Admission Rides only.
- Cash $20,000; loan $10,000; maximum $25,000 at 6%. Guest cash $60 to $140.
- Available: basics, carousel, spinning cups, big wheel, swing tower, junior coaster, burgers, fries, soft drinks, popcorn, information kiosk, balloons, Classic fairground.
- Research: mini golf, swinging ship, bumper cars, hedge maze, wild mouse, pizza, lemonade, ice cream, hats, first aid room, cash machine, Helixes, Block brakes, On-ride photo section, photo booth.
- Objective: guests and rating: 220 guests and park rating 550. Deadline: end of December, Year 1. (About 6 flat rides open by early summer; with 1 train the junior coaster adds only about 23 slots. The recheck's desk model peaks at 240 to 280 guests in August with that park, so 220 leaves about 10% to 25% headroom. The bot confirms it before release.)
- Milestones: open 3 rides; open a food stall and a drink stall; reach 100 guests; open a coaster; reach park rating 500.

## 4. Scenario 2: Brookside Commons

- Group A, difficulty 1. Teaches: pricing for ride income; elevated paths over water.
- Map (as built, 2026-12-24): 64 by 48, base 12. A brook crosses the north half from west to east (water level 11 in a bed cut by small hollows, inside y 6 to 26). Low hills in the north west corner, at (40, 0) and in the south east corner. A village green of short grass round (12, 36) with a fountain, statue, flower beds and a giant chair. A duck pond south of the brook and joined to it, round (40, 26), with a weeping willow on a little island and reeds round the shore (added 2026-12-24, a place for the rowing boats). Owned x 3 to 60, y 3 to 44. Entrance x 3, y 33 to 35, facing west; road from (0, 34); start path east along y 34.
- Climate Temperate. Start 1 April Year 1 (1 March until 2026-12-24, when a March start cost the first two months). Admission Rides only.
- Cash $18,000; loan $8,000; maximum $20,000 at 6%. Guest cash $60 to $140.
- Available: basics, carousel, spinning cups, big wheel, swinging ship, junior coaster, mine train, rowing boats, burgers, hot dogs, soft drinks.
- Research: log flume, swan pedal boats, fries, lemonade, bumper cars, popcorn, information kiosk, first aid room, Helixes, Block brakes.
- Objective: monthly ride income: ride tickets of $2,500 or more in 1 month. Deadline: end of October, Year 2. (About 300 guests in summer at an average ticket of about $4.50.)
- Milestones: connect both banks with a path; open 4 rides; ride income of $800 in a month; $1,600 in a month; open a coaster.

## 5. Scenario 3: Pinecone Hollow

- Group A, difficulty 2. Teaches: using terrain for drops; coaster ratings and why lines.
- Map (as built, 2026-12-24): 64 by 64, base 16. One deep round hollow centered (32, 38), radius 18, with a flat floor at 0, dirt paint on x 24 to 40, y 30 to 46, and its sides stepped by the 4 m rule. Low hills in the two south corners. Owned x 6 to 57, y 6 to 26. For sale at $15 a tile: x 6 to 57, y 27 to 57, which holds the hollow. Entrance x 31 to 33, y 6, facing north; road from (32, 0). A lookout rock and an ore cart by the gate.
- Climate Temperate. Start 1 April Year 1 (1 March until 2026-12-24, when a March start cost the first two months). Admission Both, entrance $4.50 (suggested for the empty park).
- Cash $25,000; loan $15,000; maximum $35,000 at 7%. Guest cash $70 to $160.
- Available: basics, junior coaster, wooden coaster, mine train, wild mouse, carousel, spinning cups, swing tower, burgers, pizza, soft drinks, coffee, information kiosk, Western mining town.
- Research: Helixes, looping coaster, Block brakes, big wheel, bobsled coaster, fries, haunted house, hot chocolate, On-ride photo section, photo booth, first aid room.
- Objective: coasters: 3 open coasters with E ≥ 5.00. Deadline: end of December, Year 2.
- Milestones: open a coaster with E ≥ 4.00; open a coaster with E ≥ 5.00; reach 300 guests; open 2 coasters with E ≥ 5.00; reach park rating 600.

## 6. Scenario 4: Harbor Lights Pier

- Group A, difficulty 2. Teaches: entrance fee parks; land purchase; building over water.
- Map (as built, 2026-12-24): 64 by 64, base 12. Sea to the north, water level 9, made by three large hollows; the shore runs near y 22 with a sand beach behind it, and sand on the drive. A walled harbor east of the pier path (terraces): a stone quay at 10, the basin floor at 4, and two moles at 10 that run north to y 7 over the sea for sale. Low hills in the south corners. Owned x 4 to 59, y 14 to 57. For sale at $40 a tile: x 4 to 59, y 4 to 13 (sea). Entrance x 31 to 33, y 57, facing south; road from (32, 63). An anchor, cannon and chest at the pier head, a lighthouse at 35,50 by the drive and a second at 49,8 on the east mole.
- Climate Warm coast. Start 1 April Year 1. Admission Entrance only, entrance $9.00 (suggested for the empty park).
- Cash $30,000; loan $10,000; maximum $40,000 at 6%. Guest cash $80 to $180. Land price $60 (land adds nothing to park value, DESIGN 13.7).
- Available: basics, big wheel, carousel, swing tower, swinging ship, observation tower, junior coaster, wooden coaster, ice cream, burgers, fries, soft drinks, lemonade, information kiosk, balloons, sunglasses, hats, Pirate cove.
- Research: spinning cups, wild mouse, swan pedal boats, bumper boats, pizza, cotton candy, T-shirts, first aid room, cash machine, Helixes, Block brakes, Large fountain.
- Objective: park value $60,000 or more. Deadline: end of September, Year 2. At the start the park value is about $800 (the existing paths, benches and bins). Reaching $60,000 means building about $75,000 to $85,000 of rides, stalls and scenery from $30,000 cash, $30,000 of extra loan and 18 months of profit.
- Milestones: buy 10 tiles of sea; build a path over the water; park value $25,000; park value $45,000; reach 300 guests.

## 7. Scenario 5: Old Gristmill Fair

- Group A, difficulty 2. Teaches: diagnosing a park from thoughts and the rating breakdown; maintenance; fair prices.
- Map (as built, 2026-12-24): 64 by 48, base 12. A mill pond in the north east round (56, 10), water level 11, with its outflow east. A mill race from the pond south west past the east side of the gate and off the south edge near x 40, in a bed at 10 m with water at 11. Low hills in the north west and south east corners. Owned x 4 to 59, y 4 to 43. Entrance x 22 to 24, y 43, facing south; road from (23, 47). The run down fair of 26.8 stands on dirt paint at x 18 to 28, y 34 to 42, with the farm windmill at 37,36 beside the race.
- Existing park, all aged 60 months unless stated: carousel at x 10 to 12, y 30 to 32, condition 30; big wheel at x 16 to 20, y 12 to 13, state Broken; spinning cups at x 26 to 28, y 30 to 32, Closed; wooden coaster (named layout "gristmill_wood", E about 4.20, 6 cars, 1 train, test passed) in x 6 to 28, y 6 to 22, condition 20; a burger stall and a soft drink stall; every ride and stall price at 1.3 × its fair price, set at load; 1 restroom at (41, 41). Paths: a 6 by 6 paved plaza at x 20 to 25, y 36 to 41; paths to every ride with two dead-end loops at x 30 to 36, y 20 to 26; 300 litter spread over path tiles, seed 505. Staff: 2 handymen with zones covering only x 16 to 31, y 32 to 43; no mechanics. 8 broken benches.
- Climate Temperate. Start 1 April Year 1 (1 March until 2026-12-24, when a March start cost the first two months). Admission Both, entrance at 1.1 × the fair entrance value at load, rounded down to $0.50. Guests whose τ is below 100 × fee / F_entry turn back at the gate until the player lowers it. Because of the rounding that cutoff falls between about 105 and 110, so about 30% to 40% of guests turn back (for example F_entry $6.18 gives a fee of $6.50 and a cutoff of 105, so 30%). Starting park rating 280.
- Cash $4,000 (below the difficulty 2 band on purpose); loan $20,000; maximum $30,000 at 8%. Guest cash $70 to $160.
- Available: basics, carousel, big wheel, spinning cups, wooden coaster, swing tower, fun house, burgers, hot dogs, soft drinks, lemonade, popcorn, information kiosk, first aid room.
- Research: mine train, bumper cars, haunted house, coffee, balloons, cash machine, Helixes, Block brakes, Classic fairground.
- Objective: rescue: park rating 600, 300 guests and cash of $0 or more at 3 month ends in a row. Deadline: end of December, Year 2.
- Milestones: hire a mechanic; repair the big wheel; park rating 400; park rating 500; dirt under 0.05 per path tile.

## 8. Scenario 6: Saltmarsh Flats

- Group B, difficulty 3. Teaches: profit, interest and paying debt.
- Map (as built, 2026-12-24): 64 by 64, flat at 8. A marsh: water level 7 everywhere, so water shows only where the ground is cut: creeks (terraces at 4) along the west and north edges that wind inland, and nine small pools. Grass, dirt and sand paint in soft patches. Owned x 6 to 57, y 6 to 57. Entrance x 57, y 30 to 32, facing east; road from (63, 31). Reeds and lily pads at the pool by the gate.
- Climate Temperate. Start 1 April Year 1 (1 March until 2026-12-24, when a March start cost the first two months). Admission Both, entrance $4.50 (suggested for the empty park).
- Cash $30,000; loan $18,000; maximum $18,000 at 8%. Guest cash $70 to $160.
- Available: basics, carousel, spinning cups, bumper cars, swinging ship, junior coaster, mine train, wild mouse, burgers, hot dogs, fries, soft drinks, lemonade, information kiosk.
- Research: swan pedal boats, river rapids, pizza, ice cream, rowing boats, T-shirts, cash machine, first aid room, Block brakes, Helixes, Classic fairground, Pirate cove.
- Objective: pay off the loan, with park value $25,000 or more at the same time. Deadline: end of December, Year 3. (The player must earn about $21,000 over 34 months: the $18,000 loan, about $3,000 of interest and about $30,000 of building (1.2 × $25,000, ECONOMY 11), less the $30,000 starting cash; about $620 a month. Interest at the start is $120 a month. A desk model that builds about $30,000 of flat rides and stalls at once, then repays, wins in about month 29 at park rating 600, month 25 at 700, and not at 500.)
- Milestones: a monthly profit of $1,000; repay $6,000; repay $12,000; park value $20,000; reach 250 guests.

## 9. Scenario 7: Copperbluff Quarry

- Group B, difficulty 3. Teaches: height, tunnels into rock, keeping intensity under control.
- Map (as built, 2026-12-24): 64 by 64, a plateau at 30. The quarry: a round hollow centered (32, 36), radius 20, with a flat floor at 0, its walls stepped by the 4 m rule, rock paint on the walls and dirt on the floor. Low hills in the two south corners. Owned x 4 to 59, y 4 to 59. Entrance x 31 to 33, y 4, facing north; road from (32, 0). Ore carts, barrels, a water tower and a big rock by the gate.
- Climate Highland. Start 1 April Year 1. Admission Both, entrance $4.50 (suggested for the empty park).
- Cash $35,000; loan $20,000; maximum $50,000 at 7%. Guest cash $80 to $180.
- Available: basics, mine train, wooden coaster, looping coaster, junior coaster, corkscrew coaster, swing tower, carousel, observation tower, burgers, fried chicken, coffee, hot chocolate, soft drinks, information kiosk, Western mining town.
- Research: Block brakes, Helixes, Vertical loops, Corkscrews, inverted coaster, wild mouse, free fall tower, bobsled coaster, Half loops, first aid room, noodles, photo booth, On-ride photo section.
- Objective: coasters: 4 open coasters with E ≥ 6.00, all of different types. Deadline: end of December, Year 3.
- Milestones: a coaster that drops into the pit; a coaster with 6 or more tunnel tiles; 2 coasters with E ≥ 6.00; 3 coasters with E ≥ 6.00; reach 500 guests.

## 10. Scenario 8: Twin Ponds Estate

- Group B, difficulty 3. Teaches: entrance-only pricing; water rides; scenery and gardens.
- Map (as built, 2026-12-24): 64 by 64, base 12. Two ponds, water level 11, cut by hollows: the west pond round (17, 30) with an island in the middle, the east pond round (46, 34), joined by a canal of small hollows along y 32 to 36. Low hills at the corners and the north edge. A short grass avenue on x 29 to 35 from the gate to y 38. Owned x 4 to 59, y 4 to 59. Entrance x 31 to 33, y 59, facing south; road from (32, 63). Poplars, rose beds and two hedge swans along the avenue, and a statue at 32,43 in a hedge niche closed on three sides (x 30 to 34). Round bushes, not hedges, stand loose in the park and along the drive, because a hedge is an edge piece (DESIGN 18.1a) and only looks right in a run.
- Climate Temperate. Start 1 April Year 1 (1 March until 2026-12-24, when a March start cost the first two months). Admission Entrance only, entrance $9.00 (suggested for the empty park).
- Cash $30,000; loan $10,000; maximum $40,000 at 6%. Guest cash $80 to $180.
- Available: basics, rowing boats, swan pedal boats, log flume, carousel, big wheel, observation tower, hedge maze, mini golf, junior coaster, wooden coaster, burgers, pizza, ice cream, lemonade, coffee, information kiosk, Large fountain, Medieval castle.
- Research: river rapids, bumper boats, story ride, car ride, splash boats, haunted house, mine train, donuts, plush toys, first aid room, cash machine, Jumping jets, Helixes, Block brakes.
- Objective: guests and rating: 800 guests and park rating 650. Deadline: end of October, Year 3. (About 16 rides with full slots in summer.)
- Milestones: boats on a pond; reach 300 guests; park rating 600; reach 600 guests; win any award.

## 11. Scenario 9: Windmill Ridge

- Group B, difficulty 3. Teaches: ride capacity (trains, loading rules, block brakes), transport rides as attractions with a view, pricing at fair value.
- Map (as built, 2026-12-24): 64 by 64, base 12. A ridge of overlapping hills across the map along y 25 to 32, about 12 m above the land, with a hill on the north edge at (64, 0). Owned x 4 to 59, y 35 to 55, south of the ridge. For sale at $30 a tile: x 4 to 59, y 8 to 34, the ridge and the land north of it. Entrance x 4, y 46 to 48, facing west; road from (0, 47). A farmyard by the gate: picket fence, a booth, flower beds, the farm windmill at 12,51 and a hay cart. Three more farm windmills stand on the ridge top (on the hill tops at 24,25, 40,28 and 54,32), so the name shows from the gate (added 2026-12-24).
- Climate Temperate. Start 1 April Year 1 (1 March until 2026-12-24, when a March start cost the first two months). Admission Rides only.
- Cash $28,000; loan $15,000; maximum $40,000 at 7%. Guest cash $80 to $200.
- Available: basics, carousel, big wheel, spinning cups, hedge maze (added 2026-12-24: the park had no gentle ride, so most guests found nothing to ride), miniature railway, looping coaster, corkscrew coaster, wooden coaster, swinging ship, looping ship, swing tower, twisting arm, burgers, tacos, fries, soft drinks, lemonade, information kiosk, photo booth, On-ride photo section, Block brakes, Classic fairground.
- Research: chairlift, monorail, rising ring, hyper coaster, flip gondola, spin drum, spinning coaster, noodles, pretzels, sunglasses, hats, cash machine, first aid room, Helixes, Vertical loops.
- Objective: monthly ride income: ride tickets of $6,000 or more in each of 2 months in a row. Deadline: end of December, Year 3. (About 570 guests at an average ticket of about $5.50; the ceiling at the 2,000 guest limit is about $21,000.)
- Milestones: a transport ride up the ridge; ride income $1,500 in a month; $3,000; $4,500; a coaster running 2 trains.

## 12. Scenario 10: Lantern Bay Boardwalk

- Group B, difficulty 4. Teaches: replacing a bad coaster; security and vandalism; replacing old rides.
- Map (as built, 2026-12-24): 64 by 64, base 12. Sea to the east, water level 10, made by a column of large hollows; the shore runs near x 48 with a sand beach. Two headlands at 13 close the bay at its north and south ends, rocky at the tips, with a lighthouse at 61,6 on the north one. Low hills in the west corners. Owned x 4 to 58, y 4 to 59. Entrance x 4, y 30 to 32, facing west; road from (0, 31). The run down boardwalk park of 26.8, with palms and lamps on the drive.
- Existing park, rides aged 84 months: a boardwalk of elevated paved path at deck 14 along x 38 to 41, y 6 to 57 with ramps down at y 12, 30 and 50; a wooden coaster, named layout "lantern_wood", in x 8 to 30, y 6 to 24 with small banked curves taken fast (E about 3.10, I about 9.40, test passed), condition 25; big wheel, carousel, spinning cups, swinging ship, bumper cars, all condition 40 to 60; 3 stalls (burgers, fries, soft drinks); every ride and stall price at 1.3 × its fair price, set at load; 4 bins for 160 path tiles; 10 broken benches; 2 handymen, 1 mechanic, no security, no entertainers; 200 litter, seed 1010.
- Climate Warm coast. Start 1 March Year 1. Admission Rides only. Starting park rating 230.
- Cash $2,000; loan $30,000; maximum $45,000 at 9%. Guest cash $80 to $200.
- Available: basics, everything in the existing park, junior coaster, wild mouse, looping coaster, swing tower, ice cream, lemonade, cotton candy, information kiosk, first aid room, Pirate cove.
- Research: spinning coaster, bumper boats, log flume, rocket tower, hot dogs, balloons, T-shirts, cash machine, Helixes, Block brakes, Classic fairground.
- Objective: rescue: park rating 650, 600 guests and cash of $0 or more at 3 month ends in a row. Deadline: end of December, Year 3.
- Milestones: fix or replace the wooden coaster (no open ride with I > 8.80); hire a security guard; park rating 450; park rating 550; reach 400 guests.

## 13. Scenario 11: Redrock Canyon

- Group C, difficulty 4. Teaches: heat (thirst, cold drinks, water rides); paths between levels, with transport rides as attractions that span them.
- Map (as built, 2026-12-24): 96 by 96, a plateau at 28, sand paint. A canyon runs north to south about x 32 to 67, cut by a chain of hollows; its floor is a terrace at 4 m and the river bed a narrower terrace at 2 m along x 46 to 52, with water at 4 m, level with its banks. Three mesas rise to 64 m, centered (20, 34), (78, 22) and (84, 66), banded with rock paint; low hills in the north corners. Owned x 4 to 91, y 6 to 89. Entrance x 13 to 15, y 89, facing south; road from (14, 95). A water tower, cacti, barrels and the canyon rock arch by the gate.
- Climate Dry heat. Start 1 March Year 1. Admission Rides only.
- Cash $40,000; loan $20,000; maximum $60,000 at 8%. Guest cash $100 to $220.
- Available: basics, carousel, observation tower, spinning cups (added 2026-12-24, as in 9), mine train, launched coaster, river rapids, splash boats, monorail, free fall tower, rocket tower, go-karts, tacos, fried chicken, lemonade, soft drinks, ice cream, information kiosk, first aid room, sunglasses, hats, Western mining town.
- Research: chairlift, hyper coaster, vertical drop coaster, hybrid coaster, motion simulator, water coaster, bumper boats, pretzels, cash machine, Vertical slopes, Inline rolls, Half loops, Block brakes, Helixes, Jungle ruins.
- Objective: monthly ride income: ride tickets of $9,000 or more in each of 3 months in a row. Deadline: end of December, Year 4. (About 800 guests at about $5.80 a ticket; spring and autumn are the best months in dry heat. Ceiling at 2,000 guests: about $22,000.)
- Milestones: a transport ride from the floor to the mesa or plateau; a water ride on the floor; ride income $3,000 in a month; $6,000 in a month; reach 700 guests.

## 14. Scenario 12: Frostline Lodge

- Group C, difficulty 4. Teaches: seasons and winter; covered rides; hot drinks.
- Map (as built, 2026-12-24): 96 by 96, a valley at 14. On each side one broad slope rises from the valley edge (near y 28 and y 68) to about 50 m at the map edge, made by four big hills off the map; terraces at 20, 30 and 42 m cut it into meadow shelves with short cliffs between them, and three crags per side stand at the map edge with rock paint on top. Short grass on the high ground. A lake, water level 13, in an uneven hollow round (68, 48). A stream comes out of a notch in the north slope at (57, 13) and winds down to the lake (a bed cut to 12, water 13, birches and reeds on its banks). Two low knolls with pine clumps at (30, 36) and (44, 62), and a small rocky crag by the lake at (83, 58). Pines inside the fence stand in clumps, not one by one (2026-12-24). Owned x 8 to 87, y 24 to 71. Entrance x 8, y 47 to 49, facing west; road from (0, 48). A well, lanterns and an ice swan in the lodge yard by the gate.
- Climate Highland. Start 1 March Year 1. Admission Both, entrance $4.50 (suggested for the empty park).
- Cash $40,000; loan $12,000; maximum $12,000 at 8%. Guest cash $80 to $200.
- Available: basics, bobsled coaster, mine train, wooden coaster, chairlift, observation tower, carousel, spinning cups, 3D cinema, haunted house, coffee, hot chocolate, noodles, pretzels, soft drinks, information kiosk, first aid room, Medieval castle.
- Research: hybrid coaster, story ride, motion simulator, circus show tent, outrider coaster, bumper cars, swan pedal boats, cash machine, T-shirts, plush toys, Helixes, Block brakes, Inline rolls, Half loops, Spooky hollow.
- Objective: pay off the loan, with 300 guests in the park at the same time. Deadline: end of December, Year 4. (In Highland a park reaches 300 guests only in summer: July's f_season is 0.95 and January's 0.30. 300 guests in July need G_cap about 460, about 7 flat rides and their stalls, about $45,000 to $50,000 of building. The player must earn about $20,000 over 46 months: the $12,000 loan, about $3,000 of interest and about $45,000 of building, less the $40,000 starting cash; about $430 a month, almost all of it made from May to September. The loan must be clear by a summer: the last chance is August, Year 4. A desk model wins in the summer of Year 3 or Year 4 at park rating 600, and in the summer of Year 2 at 700.)
- Milestones: a chairlift; a profit in a winter month (December, January or February); repay $4,000; repay $8,000; reach 250 guests.

## 15. Scenario 13: Marigold Isles

- Group C, difficulty 4. Teaches: land purchase, bridges, transport rides with a view over water, spreading crowds.
- Map (as built, 2026-12-24): 96 by 96, base 12. Sea everywhere, water level 11, made by rings of hollows that leave five islands: the main island at the gate (about x 4 to 36, y 34 to 60), B to the north east (about x 44 to 62, y 16 to 34), C to the south east (about x 44 to 66, y 60 to 82), and D (round (80, 44)) and E (round (84, 80)) further east. Owned: the main island, B, C and the sea between them, x 4 to 66, y 16 to 88. For sale at $60 a tile: x 67 to 91, y 16 to 88, with D and E. Entrance x 8, y 47 to 49, facing west; road along a causeway from (0, 48). Flower beds and palms by the gate, a sea serpent in the water at 8,56.
- Climate Warm coast. Start 1 April Year 1. Admission Both, entrance $4.50 (suggested for the empty park).
- Cash $45,000; loan $20,000; maximum $70,000 at 7%. Guest cash $100 to $220. Land price $120.
- Available: basics, monorail, miniature railway, swan pedal boats, rowing boats, bumper boats, log flume, water coaster, junior coaster, wild mouse, carousel, big wheel, swing tower, ice cream, lemonade, soft drinks, fries, tacos, information kiosk, first aid room, sunglasses, Pirate cove.
- Research: flying coaster, inverted coaster, splash boats, river rapids, looping ship, rising ring, candy apples, cotton candy, cash machine, plush toys, Helixes, Block brakes, Vertical loops, Corkscrews, Inline rolls, Candy land.
- Objective: guests and rating: 1,200 guests and park rating 700. Deadline: end of December, Year 4.
- Milestones: buy an island; a path bridge to it; a transport ride with stations on 2 islands (each station reached by path; guests ride the loop and return to where they boarded, DESIGN 9.5); reach 700 guests; park rating 650.

## 16. Scenario 14: Sunken Garden Works

- Group C, difficulty 4. Teaches: park value through quality; tunnels; theming.
- Map (as built, 2026-12-24): 80 by 80, base 14. The old reservoir: five overlapping hollows round (40, 40) give a pit with a flat floor at 0 and dirt paint, its sides stepped by the 4 m rule; water level 3 fills the south part of the floor. Owned x 4 to 75, y 4 to 47, the north half with the top of the pit. For sale at $40 a tile: x 4 to 75, y 48 to 75. Entrance x 39 to 41, y 4, facing north; road from (40, 0). Willows and twisted trees round the pit. Inside the gate a hedge garden: two hedge squares flank the path from the gate, one with a small fountain and two rose beds, one with a stone well and two flower beds, each open toward the path, with poplars in the far corners; the beds stand next to the path from the gate, so a handyman on it can water them (a bed starts fresh and wilts after 12 days, a month and a half, without water; the blurb tells the player to hire handymen); banners at the gate, a hedge rabbit and a hedge elephant where the path meets the cross path, and a hedge along the north side of the cross path at both ends (2026-12-24; before that, 50 single hedges stood loose).
- Climate Temperate. Start 1 March Year 1. Admission Both, entrance $4.50 (suggested for the empty park).
- Cash $50,000; loan $30,000; maximum $80,000 at 7%. Guest cash $100 to $200.
- Available: basics, inverted coaster, suspended coaster, spinning coaster, story ride, haunted house, fun house, carousel, big wheel, rowing boats, burgers, pizza, noodles, soft drinks, coffee, information kiosk, first aid room, cash machine, Large fountain, Jumping jets, Spooky hollow, Jungle ruins.
- Research: flying coaster, hybrid coaster, great pendulum, observation tower, river rapids, circus show tent, donuts, candy apples, T-shirts, plush toys, Corkscrews, Inline rolls, Half loops, Block brakes, Helixes, Medieval castle.
- Objective: park value $160,000 or more. Deadline: end of December, Year 4. At the start the park value is a few thousand dollars (the pump house and hedges).
- Milestones: park value $50,000; $90,000; $130,000; a coaster with 10 or more tunnel tiles through the rim; a themed ride.

## 17. Scenario 15: Thistledown Downs

- Group C, difficulty 5. Teaches: everything at once: paths, maps, closing bad rides, prices, staff.
- Map (as built, 2026-12-24): 96 by 96, base 12, gently rolling: low hills (radius 6 to 12, 5 to 10 m) in the middle, the corners and along the edges. The racecourse infield is short grass on x 23 to 73, y 27 to 69, framed by the path loop of the starting park (26.8). Rolling downs on the east side from three big hills off the east edge, a brook at their foot along x 78 to 82 for the whole height of the map, and a pond with reeds round (78, 80) that drains off the south edge near x 74. Owned x 4 to 91, y 4 to 87. Entrance x 47 to 49, y 87, facing south; road from (48, 95), with white rails along it. A hedge garden on the hilltop in the middle of the infield (a 3 by 3 square open on each side, a small fountain and flower beds), a hedge along the south side of the promenade (y 70, x 23 to 36), and clipped hedge corners at the east end of the infield (2026-12-24; before that, 40 single hedges stood loose).
- Existing park, rides aged 48 to 120 months: 22 rides (6 flat thrill, 10 gentle, 3 coasters, 3 water rides) placed around the oval; named layouts "downs_loop" (looping coaster, E about 2.00 because of X03 and X01 forces), "downs_wood" (wooden, E about 5.00) and "downs_mouse" (wild mouse, E about 4.80), each with 1 train and its test passed; ride and stall prices at 1.3 × fair and the entrance fee at 1.1 × the fair entrance value, both set at load (only the richer guests pay them); paths include three 8 by 8 paved plazas and a 12 by 12 maze of 1 tile wide paths at x 60 to 71, y 20 to 31; no information kiosk; 2 restrooms; 6 handymen, 2 mechanics, no zones; 900 guests in the park at the start, 20% of them lost (DESIGN 4.3 step 2).
- Climate Temperate. Start 1 March Year 1. Admission Both. Starting park rating 210.
- Cash $1,500; loan $60,000; maximum $70,000 at 10%. Guest cash $80 to $200.
- Available: basics, everything in the existing park, information kiosk, first aid room, cash machine, swing tower, junior coaster, mine train, hot dogs, lemonade, pizza, balloons, Classic fairground.
- Research: inverted coaster, hyper coaster, go-karts, story ride, chicken, coffee, T-shirts, Helixes, Block brakes, Vertical loops, Corkscrews, Medieval castle.
- Objective: rescue: park rating 700, 1,200 guests and cash of $0 or more at 4 month ends in a row. Deadline: end of December, Year 4.
- Milestones: an information kiosk selling maps; lost guests under 5%; park rating 450; park rating 600; cash of $0 or more at 3 month ends in a row.

## 18. Scenario 16: Cinderpeak Caldera

- Group D, difficulty 5. Teaches: big coaster design, force management, building on a mountain.
- Map (as built, 2026-12-24): 128 by 128, base 12. An island in the sea (water level 10, rings of hollows), its shore about 50 tiles from the middle. The cone: a hill of radius 21 at (64, 58) and a ring of smaller hills round it, rock paint on its sides; the crater is a hollow with dirt paint and a crater lake at level 40 (x 57 to 71, y 51 to 65). Two old lava flows run from the foot of the cone toward the shore: terraces at 16 m (west, past the gate) and 15 m (east), 3 to 4 tiles wide with stone sides and rock paint. A warm pool at (74, 100): water at 10 over a terrace at 9, level with the dry rim, which is painted stone all the way round. Owned x 16 to 111, y 16 to 109. Entrance x 63 to 65, y 109, facing south; road along a causeway from (64, 127). A stone head, big rocks and fern palms by the gate.
- Climate Warm coast. Start 1 March Year 1. Admission Both, entrance $4.50 (suggested for the empty park).
- Cash $60,000; loan $40,000; maximum $100,000 at 8%. Guest cash $120 to $260.
- Available: basics, hyper coaster, launched coaster, vertical drop coaster, outrider coaster, flying coaster, inverted coaster, hybrid coaster, monorail, rocket tower, great pendulum, all food and drink stalls, information kiosk, first aid room, cash machine, Jungle ruins, Space port.
- Research: Block brakes, Helixes, Vertical loops, Corkscrews, Inline rolls, Half loops, Vertical slopes, On-ride photo section, chairlift, photo booth, motion simulator, splash boats, T-shirts, plush toys.
- Objective: coasters: 6 open coasters with E ≥ 7.00 and length 800 m or more each. Deadline: end of December, Year 5.
- Milestones: a coaster that drops into the crater; 1 coaster with E ≥ 7.00; 3 coasters with E ≥ 7.00; 5 coasters with E ≥ 7.00; reach 1,000 guests.

## 19. Scenario 17: Halfmoon Lagoon

- Group D, difficulty 5. Teaches: high capacity, multi-train block sections, pricing at scale.
- Map (as built, 2026-12-24): 128 by 128, base 12. Sea everywhere, water level 11. Rings of hollows and two large ones at (64, 74) and (64, 104) leave a crescent island open to the south: its north arc carries the gate, and its two horns run down the west side (about x 12 to 32) and the east side (about x 96 to 120) to about y 84, round the lagoon. Sand paint, with a grass band along the north arc. Owned: the crescent, in x 8 to 119, y 14 to 100. Entrance x 63 to 65, y 18, facing north; road along a causeway from (64, 0). Palms and a chest by the gate.
- Climate Warm coast. Start 1 March Year 1. Admission Rides only.
- Cash $50,000; loan $30,000; maximum $90,000 at 8%. Guest cash $120 to $280.
- Available: basics, log flume, river rapids, splash boats, rowing boats, swan pedal boats, bumper boats, water coaster, wild mouse, spinning coaster, monorail, miniature railway, swing tower, rising ring, all drink stalls, ice cream, tacos, fries, burgers, information kiosk, first aid room, sunglasses, hats, Block brakes, Pirate cove, Candy land.
- Research: hyper coaster, launched coaster, outrider coaster, looping ship, flip gondola, motion simulator, noodles, chicken, cash machine, T-shirts, Helixes, Vertical loops, Inline rolls, On-ride photo section, photo booth.
- Objective: monthly ride income: ride tickets of $14,000 or more in each of 3 months in a row. Deadline: end of December, Year 5. (About 1,200 guests at about $6.20 a ticket, with ride capacity of at least 2,300 riders a month; the ceiling at the 2,000 guest limit is about $24,000, so the target is about 60% of it.)
- Milestones: a coaster running 2 or more trains; ride income $5,000 in a month; $8,000; $11,000; reach 1,200 guests.

## 20. Scenario 18: Glassridge Heights

- Group D, difficulty 5. Teaches: vertical path design (ramps and elevated paths between terraces), transport rides as attractions that span levels, crowding near 2,000 guests.
- Map (as built, 2026-12-24): 128 by 128, base 24. In the north a ridge of overlapping hills, 22 m high, along y 12 to 20, with a band of rock paint on its face. In the south a drop made by a row of deep hollows along y 92 to 96: a deep valley with its floor at 0 from about y 82 to 106, the land rising back to 24 at the south edge, rock paint on the drop. Between them the plain at 24, with three rock outcrops ringed by crystal trees (at 46,58, 80,48 and 104,62, 5 to 7 m high), a tarn at the foot of the ridge round (66, 38) (water 23 on a shelf at 22), pines in clumps, and a reedy pond on the valley floor round (30, 96) (2026-12-24). Owned x 10 to 117, y 16 to 117. Entrance x 10, y 49 to 51, facing west; road from (0, 50). The lookout path of 26.8 on the plain below, crystal trees and glow ferns by the gate.
- Climate Temperate. Start 1 March Year 1. Admission Both, entrance $4.50 (suggested for the empty park). Guest limit 2,000.
- Cash $40,000; loan $30,000; maximum $80,000 at 9%. Guest cash $100 to $240.
- Available: basics, chairlift, monorail, miniature railway, looping coaster, corkscrew coaster, wooden coaster, mine train, observation tower, big wheel, swing tower, spiral slide, all food and drink stalls, information kiosk, first aid room, cash machine, queue screens, Space port, Classic fairground.
- Research: hyper coaster, inverted coaster, flying coaster, stand-up coaster, free fall tower, story ride, 3D cinema, motion simulator, plush toys, T-shirts, Helixes, Block brakes, Vertical loops, Corkscrews, Inline rolls, Half loops, Candy land.
- Objective: guests and rating: 1,700 guests and park rating 750. Deadline: end of December, Year 5. (About 30 rides with full slots; 1,700 leaves room under the 2,000 limit and the crowding rule.)
- Milestones: a walking route that climbs 3 terraces; a transport ride with stations on 3 or more terraces; reach 900 guests; park rating 700; reach 1,300 guests.

## 21. Scenario 19: Driftwood Delta

- Group D, difficulty 5. Teaches: tight money, cheap bridges, efficient rides, debt.
- Map (as built, 2026-12-24): 128 by 128, base 12, water level 11. A delta: the main channel enters from the north beside the gate, runs south down the middle (about x 44 to 64) and splits near y 56 into arms that fan out to the sea; a sand beach along y 123 to 125, and short grass paint in places. Owned x 10 to 117, y 2 to 58. For sale at $50 a tile: x 10 to 117, y 59 to 117, the delta arms. Entrance x 46 to 48, y 2, facing north; road from (47, 0). An old boat, pier posts, driftwood and reeds by the gate.
- Climate Temperate. Start 1 March Year 1. Admission Both, entrance $4.50 (suggested for the empty park).
- Cash $35,000; loan $30,000; maximum $30,000 at 10%. Guest cash $80 to $200. Land price $80 (land adds nothing to park value).
- Available: basics, junior coaster, wild mouse, wooden coaster, mine train, carousel, spinning cups, bumper cars, swinging ship, swing tower, rowing boats, swan pedal boats, log flume, burgers, hot dogs, fries, popcorn, soft drinks, lemonade, information kiosk.
- Research: river rapids, water coaster, looping coaster, go-karts, big wheel, pizza, coffee, balloons, first aid room, cash machine, Block brakes, Helixes, Classic fairground, Pirate cove.
- Objective: pay off the loan, with park value $40,000 or more at the same time. Deadline: end of December, Year 5. (The owned land holds a $40,000 park, so no land has to be bought. The player must earn about $55,000 over 58 months: the $30,000 loan, about $12,000 of interest ($250 a month while the loan is full), and about $48,000 of building (1.2 × $40,000), less the $35,000 starting cash; about $950 a month. A desk model wins in about month 44 at park rating 600, month 33 at 700, and not at 500: this is the hardest of the three on purpose.)
- Milestones: a monthly profit of $1,500; repay $10,000; repay $20,000; park value $25,000; reach 350 guests.

## 22. Scenario 20: Starlight Exposition

- Group D, difficulty 5. Teaches: running a very large park with everything.
- Map (as built, 2026-12-24): 128 by 128, base 12, water level 11. A lake in the shape of a cross with a round middle at (64, 90) and a small island in it, cut by hollows, with a short grass green round it; a raised lawn (a terrace at 16) round (64, 46); a short grass avenue from the gate north to y 104. Owned x 6 to 121, y 6 to 121. Entrance x 63 to 65, y 121, facing south; road from (64, 127). Poplars and flower beds along the avenue, a clock tower at 60,106 and the tethered balloon at 72,108.
- Climate Temperate. Start 1 March Year 1. Admission Both, entrance $4.50 (suggested; the monorail starts Closed, so the park counts as empty).
- Cash $80,000; loan $50,000; maximum $150,000 at 7%. Guest cash $120 to $300.
- Available: basics, monorail, every tier 1 item in ROSTER, every scenery theme.
- Research: every tier 2, 3 and 4 item in ROSTER, in tier order, then category order (DESIGN 15.5).
- Objective: park value $350,000 or more. Deadline: end of December, Year 5. At the start the park value is about $40,000: the monorail at list cost (about $22,000) and half the list cost of the pavilions, paths and bridges.
- Milestones: reopen the monorail; park value $120,000; $200,000; $280,000; rides themed in 4 different themes.

## 23. Objective coverage

| Objective type | Scenarios |
|---|---|
| Guests and rating | 1, 8, 13, 18 |
| Park value | 4, 14, 20 |
| Monthly ride income | 2, 9, 11, 17 |
| Coasters above a rating floor | 3, 7, 16 |
| Pay off a loan | 6, 12, 19 |
| Rescue a failing park | 5, 10, 15 |

Difficulty runs from a flat starter field (scenario 1, difficulty 1) to hills, water and tight budgets (scenarios 16 to 20, difficulty 5). Climates used: Temperate 13, Warm coast 5, Highland 2 (scenarios 7 and 12), Dry heat 1 (scenario 11); total 21 with the tutorial.

## 24. Phase 2 slice scenario: Clover Meadow, slice edition

Built in Phase 2 to test the playable slice (brief section 12). File: data/scenarios/clover_meadow_slice.json. It is set in Clover Meadow (section 3) on its own simpler map:
- Map: 64 by 48, flat at 12, grass. It is wider than tall to suit a landscape screen. Two low hills outside the owned land, for looks only: centered on corner (0, 48) with radius 6 and height 5 m, and on (64, 48) with radius 6 and 6 m. Neither reaches an owned tile, the road or the gate.
- Owned x 4 to 59, y 2 to 41 (56 by 40 tiles). Entrance x 23 to 25, y 41 (the last owned row), facing south. Road from the arrival point (24, 47) north to the gate. The land was enlarged on 2026-12-16 so the reference coaster (24.3) fits north of the flat rides with room left for rides and paths, and a player who starts a coaster without a plan still has room for a 25 m lift in any direction but south.
- Trees: 30 oaks (seed 101), 30 pines (seed 102) and 10 birches (seed 103), all outside the owned land, so none stands where a coaster goes. No tree on the road, the gate or the start path, or on a tile next to them.
- Start path, already built and free: a paved path from the gate north, (24, 40) to (24, 30), and a crossbar on row 30 from x 18 to x 30. The first rides and stalls go right beside it.
- The park starts Open and the game starts at 1x, so guests walk in during the first minute.
- Content: the looping coaster, carousel, spinning cups, swinging ship, burgers, fries, soft drinks, restrooms, benches, bins, and the general scenery that exists in Phase 2 (oak, pine, birch, maple, round bush, hedge, small and large rock, plain and picket fence, flower bed). Handymen and mechanics. Every track family the looping coaster allows (ROSTER 2.3) is available without research, except block brakes, which come in Phase 3; the coaster runs 1 train.
- Widened on 2026-12-23, so the first park has more to build while it stays gentle: big wheel, mini golf, hedge maze, fun house, spiral slide, swing tower; hot dogs, popcorn, cotton candy, ice cream, lemonade; balloons, hats, information kiosk; lamps, queue screens, small fountain, rose beds, planters, statue, brick wall, flat roof, and the Classic fairground set. Still no research, no loan, no weather and no live rating, so old saves keep everything they could build. Bumper cars and pizza stay out on purpose: tests use them as the research examples on this map. Desk check by the probe bot (section 26): 8 flat rides from the $50,000 reach 250 guests in May, Year 1.
- The slice is scenario 1 of the campaign. Section 3 describes the full Clover Meadow it stands in for.
- No weather (partly cloudy, 20 °C, f_season 1.0), no research, no loans, no park rating (fixed at 500 internally, so f_rating is 0.70), no marketing, no awards.
- Admission Rides only. Start 1 March, Year 1. Cash $50,000. Guest cash $60 to $140. Guest limit 2,000.
- Objective: guests and rating with no rating floor: 425 guests in the park (250 until 2026-12-24; section 31). Deadline: end of December, Year 1 (deadline_months 10: the deadline is the end of the 10th month counting the start month as the first). Win and loss follow DESIGN 20, except the low rating loss rule, which is off.
- Milestones, in this order: open 2 rides; open a food stall and a drink stall; open the looping coaster; reach 80 guests; reach 200 guests (80 since 2026-12-24, was 100, so the steps climb from First Gates: 40, 80, 200, then the goal of 425). The coaster comes third so that once the first two are done, about 6 minutes in, the next thing on the list is the coaster.
- Check of reachability: the coaster at E 5.50 with 1 train of 24 seats and a 100 s cycle carries 115 riders a month, so it gives 57 slots (not the table's 162). With the carousel (52), cups (56) and ship (64), G_cap is 50 + 57 + 52 + 56 + 64 = 279; at f_rating 0.7, about 195 guests. A second carousel and a second set of cups (about $8,500) take G_cap to 387 and guests to about 271. The first build (the reference coaster about $12,000, three flat rides $15,000, stalls, restrooms and paths about $6,000) leaves about $17,000, so the second pair can be built at once. The reference coaster (24.3) has 20 seats and laps in 72 s, so its cycle is about 97 s with loading: 98 riders a month and 49 slots, a little under the 57 assumed above.

24.1 Map recipe. The scenario file's "map" key is a short recipe that ScenarioState.start() turns into the park. All coordinates are tiles, except hill centers, which are corners.
- "base": the height of every corner in meters.
- "hills": a list of {"x", "y", "r", "h"}. Each adds h × (1 − (d / r)²)² meters to every corner at distance d < r from corner (x, y); h below 0 makes a hollow. In integers: with d² the squared distance in corner steps and q = r² − d², add h × q² / r⁴, rounded to the nearest meter, halves away from zero. The bump is steepest at d = 0.58 r, where it rises 1.54 × h / r meters per tile; the two diagonal corners of a tile are 1.41 tiles apart, so h ≤ 1.8 × r always keeps the 4 m rule (DESIGN 5.2). Hills are added in list order, then the map is smoothed as in 1.1.
- "owned": [x0, y0, x1, y1], an inclusive rectangle of owned tiles. Every other tile is Not available.
- "gate": {"x", "y", "dir"}: the middle tile of the 3 tile entrance, and the direction (0 north, 1 east, 2 south, 3 west) that points out of the park. The gate's 3 tiles are leveled to the base height.
- "road_from": the arrival point on the map edge. The road runs in a straight line from it to the gate's middle tile.
- "trees": a list of {"def", "count", "seed", "inside_owned"}. Each scatters count items of that scenery id over free tiles, inside or outside the owned land, using its own seed.
- "start_path": the tiles of the free starting path, in order. Each tile follows the one before it, except where the list jumps back to a tile beside one already listed to start a branch.

24.2 The first 20 minutes at 1x. A desk walk through, with a minute by minute model of the arrival accumulator (DESIGN 7.4), guest trips and needs. At 1x a day is 1 minute and a month is 8 minutes. The plan assumed is a new player who opens the carousel at 3:00, a burger stall and a soft drink stall at 5:00, the cups at 6:00, the ship at 8:00, a restroom at 9:00, and hires a handyman and a mechanic at 10:00.

| Time | G_cap | Guests in park | Rides taken so far | Ticket income so far | T58 so far | Cash |
|---|---|---|---|---|---|---|
| 1:00 | 50 | 0 (the first walks in at 1:08) | 0 | $0 | 0 | $50,000 |
| 2:00 | 50 | 2 | 0 | $0 | 0 | $50,000 |
| 5:00 | 117 | 9 | 9 | $26 | 0 | about $43,300 |
| 10:00 | 272 | 36 | 59 | $214 | 6 | about $31,500 |
| 15:00 | 272 | 74 | 163 | $663 | 18 | about $31,800 |
| 20:00 | 272 | 112 | 331 | $1,357 | 39 | about $32,400 |

- Guests within 2 minutes. With no ride open G_cap is 50, so λ is 50 × 0.70 / 25 = 1.4 guests a day. The accumulator spawns the first guest at tick 857 (43 s); the road is 6 tiles, so the guest walks in at about 1:08 and a second at about 1:50. This holds only because the park starts Open and the clock runs from the start.
- First ride money within 5 minutes. A guest pays when it boards (DESIGN 7.10). After the carousel opens, the guests already inside choose it at their next decision (at most 30 s while wandering), walk about 40 s and pay: the first ticket comes at about 4:00. A slower player who opens the carousel at 4:00 sees the first ticket at about 5:00. Its suggested price is $2.90 and every guest accepts it.
- A reason to build the coaster by about 15 minutes. Three things point at it. The milestone list shows "Open the looping coaster" as soon as the first two are done (about 6:00). From about 7:00, Keen and Daredevil guests who have been in the park 300 s think T58, "I want something more thrilling than this", because no open ride has I ≥ 6.00 (the ship's I is 4.60). By 15:00 18 guests have thought it, and it leads the thought summary. And the cash is there: about $31,800 at 15:00 against about $12,000 for the reference coaster (24.3).
- Money stays easy. The first 20 minutes cost about $18,000 of building and earn about $1,400 of tickets and about $600 of food and drink sales, less about $170 of stock. In these 20 minutes cash never falls below about $31,000, and after the reference coaster about $20,000 is left, so a new player cannot get stuck.
- After the coaster. Opened at about 25:00 with I ≥ 6.00, it stops new T58 thoughts and lifts G_cap to 346 while it is new. The park passes 100 guests at about 19:00 and settles near 195 to 210 once the new ride bonuses end (about 30:00 to 35:00). The objective then needs one or two more flat rides, which one or two months of profit pay for, so 250 is reached around month 5 to 7 of 10.

Nothing in the slice file was changed by this check: the $50,000, the short road and the start path already meet the three times. The one change is the milestone order (the coaster moved from 4th to 3rd), and the rule that the park starts Open and running.

24.3 The reference coaster. A first looping coaster built from the real track catalog (src/sim/track/track_catalog.gd). It replaces the piece list in UX 4.25, which assumed shorter pieces. The bot reads it from data/balance/reference_coaster.json (key "reference_coaster"): the piece list, the train, and for each of the slice and the sandbox where the station, gates and paths go. Reshaped on 2026-12-16 after the lateral g fix, because the first version rated E 1.39, I 15.00, N 10.00 (a flat S-bend and medium banked curves at 20 m/s).

What the catalog and the physics force:
- A steep drop needs at least 25 m. The shortest steep drop is flat to gentle down (2 m), gentle to steep (8 m), steep to gentle (12 m), gentle to flat (3 m). So the lift is 25 m, and the train reaches about 22 m/s at the bottom.
- A medium loop entered at 22 m/s gives about 5.6 g. A trim brake at 18 m/s before it keeps the loop near 3.7 g.
- Bank changes are straight pieces, so a rider on one feels the lean as sideways g: about 0.5 g at bank 1 and 0.87 g at bank 2, whatever the speed. Bank 2 never gets under about 0.85 g, so the reference ride uses bank 1, and only where the train is slow.
- Curves are flat, so a turn is either slow and high, or banked.
- Crests give airtime. Taken at 12 to 15 m/s a gentle crest gives about −0.5 g; faster gives too much negative g.
- A train coming home fast overruns the platform (DESIGN 9.12), so the ride ends with 6 brake pieces at 3 m/s.

The ride, heading east out of the station, built with track_build in this order:

| Pieces | What |
|---|---|
| Station | 6 tiles |
| 1 to 12 | Chain lift: flat to gentle, 10 gentle up, gentle to flat. 15 tiles, 0 to 25 m |
| 13, 14 | Two medium curves left, unbanked, at 25 m: a slow 180 degree turn at the top (4.5 m/s) |
| 15 to 18 | First drop: flat to gentle down, gentle to steep, steep to gentle, gentle to flat. 10 tiles, 25 m to the ground |
| 19 | Trim brake at 18 m/s |
| 20 | Medium vertical loop, out to the right |
| 21 to 26 | Airtime hill, 7 m: flat to gentle, gentle, gentle to flat, flat to gentle down, gentle down, gentle down to flat |
| 27 to 32 | The same hill again |
| 33 to 36 | Climb to 9 m: flat to gentle, 2 gentle, gentle to flat |
| 37 to 40 | Banked turn at 9 m at about 10 m/s: bank change to lean left, two banked medium curves left, bank change to level |
| 41 to 44 | Down to the ground: flat to gentle down, 2 gentle down, gentle down to flat |
| 45 to 48 | Bunny hop, 5 m: flat to gentle, gentle to flat, flat to gentle down, gentle down to flat |
| 49 to 54 | Brakes at 3 m/s, 6 pieces |
| 55 | S-bend right, slow, into the station's back end |

Measured on 2026-12-16 with 1 train of 5 cars: the test passes; E 5.59, I 6.62, N 3.35. Length 512 m, lap 72.2 s, top speed 21.7 m/s, vertical g −0.56 to 3.72, sideways g 0.55, airtime 3.9 s, 6 drops, 1 inversion, biggest drop 25 m, highest point 25 m. About 55% of guests will ride it: I 6.62 is inside the Keen and Daredevil limits and the top 15% of the Moderate range (DESIGN 7.3), and N 3.35 is under every nausea limit. It costs $11,511 for track, supports and the train, and $12,035 with the entrance, exit, queue and paths on the slice. With the default 6 car train it costs $500 more and rates E 5.58, I 6.55, N 3.32.

Room. The track covers a box 54 tiles long and 7 wide. On the slice the station is at x 36 to 41, y 21, heading east, and the ride fills x 6 to 59, y 15 to 21, north of the bot's flat ride row (y 24 and below). The entrance is at (37, 22) and the exit at (40, 22), both facing south. The queue runs south from (37, 23) to (37, 29). A path on row 30 from x 37 to 31 joins it to the end of the crossbar. The exit path runs south from (40, 23) to (40, 29), then west along row 30 to x 38. On the sandbox it stands at the same place.

Other shapes tried (about 2,000 layouts in a script, all on the sandbox):
- E 5.5 or more with N under 3.5 needs about 6 drops and 4 s of airtime, so about 500 m of track. None cost less than this one.
- Under $11,000 the best found is E 5.48, I 7.45, N 3.82 at $10,984 (a steep chain lift, one 11 m hill). N over 3.50 turns away the 30% of guests in the Low nausea class, so it was not chosen.
- Within $11,000 and N under 3.5, the best is E 5.34, I 6.48, N 3.27 at $10,908 (one 7 m hill, steep lift).

A first ride without a plan. A new player who builds a gentle lift to 13 m, a large flat turn at the top, a gentle drop, 8 straights, a large turn at bank 1, then presses Close circuit gets E 2.95, I 4.51, N 2.26 for $7,324 (with a 6 car train). Close circuit now starts its route with a brake, and the test passes. About 85% of guests will ride it (all but the Timid class). Taller versions rate higher but rougher: the same ride with a 15 m lift and 10 straights gets E 3.22, I 5.29, N 2.68 for $7,688. A flat large turn at the bottom in place of the banked one gives sideways g of 1.70 and I 6.35, so leaning the fast turns is the one tip that matters most (HOW_TO_PLAY).

Money. $12,035 is well under the $31,800 a new player holds at 15:00 at 1x (24.2). The slice keeps its $50,000 on purpose: the slice tests the builder, so a player can afford a bigger first design or a rebuild. A ride never opened refunds 100% (ECONOMY 3).

## 25. Phase 2 sandbox: Wide Meadow

File: data/scenarios/sandbox_meadow.json. A free building park for the playable slice, before the full sandbox of DESIGN 4.2 exists.
- Map: 64 by 64, flat at 12, grass, no hills. Owned: every tile from y 0 to y 61; the two rows south of the gate are the road and a strip of trees (8 oaks, seed 201; 6 pines, seed 202). Entrance x 31 to 33, y 61, facing south; road from (32, 63). Start path: (32, 60) north to (32, 52).
- Content: everything. The file's "available" list is empty, which means every ride, coaster, stall and scenery item the game has, including ones added later. Admission Rides only. Start 1 March, Year 1. Cash $200,000. Guest cash $60 to $140. Guest limit 2,000. Climate Temperate, live park rating on, no starting loan, maximum loan $50,000 at 6% (ECONOMY 9). No research. Vandalism on, so guards can be tried (1.3a). (Changed on 2026-12-23; it was the slice content and no loans.)
- No objective and no milestones. The low cash rules of DESIGN 13.6 give only a warning, as in any sandbox with money on.

## 26. Data files as built (2026-12-23)

The campaign now exists as data in data/scenarios/. The engine could do less than sections 2 to 22 ask for, and the second balance pass moved many goals and money values, so each file uses the nearest thing the engine supports and the numbers the bot proved. This section says what was built. Where it and sections 3 to 22 differ, the files and this section are what ships; sections 3 to 22 stay the long term target design. The exception is their map lines, marked "as built": since 2026-12-24 they describe the maps in the files.

26.1 Files and order. Scenario 1 is the existing slice file, clover_meadow_slice.json (section 24), kept with its id, objective and easy start so old saves load. Scenarios 2 to 20 are s02_brookside_commons.json to s20_starlight_exposition.json. The campaign screen reads the park number and its group (1.4) from the id: clover_meadow_slice is park 1 and "sNN_" is park NN. There is no group field in the scenario file, so renaming a file moves it in the campaign.

26.2 What every file has in common.
- Objective: the designed kind from sections 3 to 22, through the formats of 26.7: guests with a rating, park value, ride income over 1 to 3 months, coasters, paying off the loan, or a rescue. Targets are smaller than the design's, set from the probe runs (26.4), so a plain park can win and a good one wins early. Each group mixes the kinds, so no two parks in a group ask for the same thing (26.3). Clover Meadow keeps its guest goal (section 24).
- Changing a goal later (2026-12-23). A saved park keeps the rules it began with, and a newer scenario file only counts where it helps the player: a lower target of the same kind, a later deadline, or more things to build (ScenarioRules). So goals may be retuned between versions without making anyone's running park harder.
- Milestones: five each, mixed from the kinds of 26.7 and chosen to teach the park's lesson: buying land, a path over water, repairing a ride, a security guard, lost guests, a VIP's praise and so on. Money milestones sit at about a third and two thirds of the goal.
- Maps are recipes: base height, hills and hollows, owned land, land for sale, gate, water, ground paint, trees and a start path. The loader takes at most 256 hills, 256 water areas and 256 paint areas, with h from -64 to 64 and r up to 128; a longer list is ignored as a whole and a hill out of range counts as 0, so the generator checks both. Hollows that bottom out give flat floors at 0 m and hills that top out give flat tops at 64 m: the mesas of 11 and the rim of 16 use that. The cone of 16 is kept narrow (radius 21 tiles on an island of radius 56) so a 48 tile coaster fits on the flat ring between the cone and the shore. Every level area that paths join differs from the gate by an even number of meters, because a path slope climbs 2 m.
- Players can now raise, lower, level and smooth ground and dig lakes (DESIGN land rules). Goals may count on it: a shore too steep for a dock can be leveled.
- First sight (2026-12-23). Every park shows one landmark that fits its name from the start camera at the gate, built from scenery and ground paint: 2 a village green with a fountain, statue, beds and two oaks; 3 pines round a lookout rock with an ore cart; 4 an anchor, cannon and chest at the pier head, with lamps up the drive and along the seafront; 6 a pool ringed with birches, lily pads and a leaning palm; 7 the quarry yard with ore carts, barrels, a water tower and rocks; 8 the poplar drive with rose beds and a statue where it parts; 9 a farmyard with a birch windbreak, a fence, a booth and beds; 11 a water tower with cactus, barrels and red rock; 12 a well lit by two lanterns in a ring of pines; 13 marigold beds and palms; 14 the old works with a well, banners and a fountain; 16 a stone head among black rocks and fern palms; 17 palms and a sea chest on the lagoon shore; 18 a crystal garden; 19 an old boat pulled up on the bank with jetty posts and driftwood rocks; 20 an avenue of poplars and beds from the gate to a crossing with four statues. 1, 5, 10 and 15 show their starting parks; Clover Meadow also has a stream and an oak clump past the fence; the sandbox has an island in its lake. The starting scenery of a park counts in park value at half its cost (26.7), a few hundred dollars here. A windmill, lighthouse, reeds, driftwood, a boat on the bank and a hay cart are being made; the spots kept for them are listed below.
- First sight, second pass (2026-12-23). Maps use the soft shapes of section 27: no paint or water edge is a ruler line except where a path frames it (the racecourse infield in 15). Every campaign park dresses its gate with "scatter" outside the fence, so the first screen has trees and story while the building land stays free: 1 a maple lane, an oak wood, a flower meadow with a picket fence and bushes along the stream; 2 oak clumps and a flower border; 3 a pine wood; 4 palms up the drive; 5 an old oak lane and hedgerows; 6 marsh bushes and birches; 7 rocks and dry pines; 8 parkland trees and a lane of round bushes; 9 a picket-fenced lane with field trees; 10 coast palms; 11 cactus and red rocks; 12 a dark pine lane; 13 palms and marigolds; 14 a lane of round bushes and willows; 15 white rails along the drive and old oaks; 16 fern palms and black rocks; 17 palms; 18 crystal trees and birches; 19 bushes and birches on the river banks; 20 oak groves either side of the avenue. Neighbors in the list differ in ground, water and trees: meadow, brook, pine hollow, harbor, fair, marsh, quarry, estate, ridge, boardwalk, desert, mountain valley, islands, reservoir, racecourse, volcano, lagoon, terraces, delta, show ground.
- The face of each map, second part (2026-12-23). The new pieces of ROSTER 11.2 stand where the start camera sees them, on level free ground with a tile of grass to the nearest path (top left tile given). Pieces on the park's land are starting scenery and open in that park from the start; a piece outside the fence is a one tile "scatter" entry. 1 Clover Meadow: a hay cart at 27,44, outside the fence by the maple lane. 2: a giant garden chair at 16,27 on the village green. 4: a lighthouse at 35,50, beside the drive. 5: a popcorn cart at 26,39 and a balloon arch at 20,41 by the gate. 6: reeds at 49,37 by the gate pool, and reeds in the bank scatter of every creek. 8: two hedge swans at 30,50 and 34,50 facing the drive. 9: the farm windmill at 12,51 (2x2) by the farmyard and a hay cart at 18,49. 10: a rowing boat at 8,27 by the gate. 11: the canyon rock arch at 17,82 behind the ghost town corner. 12: an ice swan at 13,50 in the lodge yard. 13: a sea serpent in the water at 8,56, south of the gate. 14: a hedge rabbit at 37,7 and a hedge elephant at 43,6 at the gate. 19: driftwood at 56,7 and reeds at 52,6 beside the old boat, and reeds and driftwood in the river bank scatter. 20: a clock tower at 60,106 and the tethered balloon at 72,108 (2x2) on the promenade. 17 has no free water near its gate for a sea serpent, so its palms stay the face. The other landmarks are research items (ROSTER 11.2).
- The face of each map, third part (2026-12-24). Every map was looked at from the start camera and from far out. Seven changed; only new starts get the new map, a running park keeps its own. Goal land and starting rides are untouched, and every park still starts with no errors.
  - 11 Redrock Canyon: the river runs in a bed. The canyon floor is a terrace at 4 m, the bed a narrower terrace at 2 m, and the water stands at 4 m along a line, level with its banks, so the shore can be drawn.
  - 12 Frostline Lodge: the mountains were a wall of 4 m steps painted rock over about half the map. Now one broad slope per side rises from the valley to about 50 m, cut by terraces at 20, 30 and 42 m into meadow shelves with short cliffs between them, and a few crags at the map edge. Stone shows only on the cliffs and crags; the shelves are grass, the high ground short grass, rock paint only on the crag tops. The lake has an uneven shore.
  - 4 Harbor Lights Pier: a walled harbor east of the pier path, 8 m deep, with a stone quay and two stone moles 1 m above the sea that run out over the sea tiles for sale and a second lighthouse at the tip of the east mole.
  - 5 Old Gristmill Fair: a mill race runs from the mill pond past the east side of the gate and off the map, with reeds on its lower banks and the farm windmill at 37,36 beside it as the old mill (it is now open in that park, no longer a research item).
  - 10 Lantern Bay Boardwalk: two headlands, 1 m above the land, close the bay at its north and south ends, rocky at the tip, with a lighthouse on the north one; lamps stand among the palms on the drive.
  - 15 Thistledown Downs: rolling downs on the east side, a brook at their foot along the whole map, and a reedy pond east of the hedge maze that drains off the south edge.
  - 16 Cinderpeak Caldera: two old lava flows, 3 to 4 m high with stone sides, run from the cone toward the shore, the west one past the gate, and a warm pool ringed with stone lies east of the gate.
- Always there (2026-12-24): the picnic table, parasol table, drinking fountain, queue mister and text sign (FEATURES) are in the "available" list of every campaign park, not the tutorial (its list stays short); the sandbox opens everything anyway. tests/content/test_offered_somewhere.gd fails when any ride, coaster, stall or scenery item is offered by no scenario, directly or through a theme.
- Land for sale: 3, 4, 9, 13, 14 and 19 sell land next to the park (26.7). Growing outward is part of the goal there, and a land milestone asks for the first purchase.
- Starting parks: 5, 10 and 15 are run down parks to rescue (26.8). 4 starts with benches and bins on its seafront, 14 with hedges and twisted trees around the old reservoir, 18 with a lookout path on the plain below, and 20 with eight small groups of themed scenery, one per theme. Trees inside the owned land are placed as scenery in the starting park, because map trees are scattered before it and would block it.
- Tracked rides. Go karts, car ride, story ride, log flume, river rapids, splash boats, mini railway and monorail are in the lists where sections 4 to 22 put them, and all of them in the sandbox. Two gentle ones come earlier than the design had them, because they are charming and easy to build: the car ride is open in 3 and the mini railway is in 5's research. The chairlift has no data file yet and waits (26.9).
- The vertical drop coaster is back: research in 11 and 20, open in 16. Rowing boats and swan boats need an owned lake of 24 tiles or more with a straight, level shore no more than 1 m above the water. Parks 2, 8, 13, 17, 19 and 20 and the sandbox have such a shore and offer boats. 4, 6, 12 and 14 list boats in their design and stay without them until their shores are reshaped; players can level a shore themselves now, so this can change.
- Themes are single research items now ("theme_pirate" and so on, tiers from ROSTER 10): one id opens every piece of the theme. Themes that fit a park are open from the start; the one or two the design puts in research stay there as something to look forward to: 5 fairground; 6 fairground and pirate; 10 fairground; 11 jungle; 12 spooky; 13 candy; 14 castle; 15 castle; 18 candy; 19 fairground and pirate. A park's own starting scenery may use a theme still in research. Coaster features (vertical loop, helix and so on) stay in research lists as designed.
- Systems come in one or two at a time, and each blurb says what is new: 2 seasons, weather and a loan; 3 the live park rating and an entrance fee with ride tickets; 4 research and gate only admission; 5 low rating, short cash and advertising; 10 vandalism, security guards and dark nights where lamps matter (1.3a); 11 gardens that handymen water and mow. Clover Meadow keeps none of these.
- Night rules ("night": true) are on from 10 and in the sandbox. VIP visits are set in 14 (month 8), 18 (month 10) and 20 (months 7 and 19); with the live rating on, VIPs also come on their own. Fireworks launch pads are offered in 13, 16, 17, 18, 20 and the sandbox, where a show over water or from a height fits. Not in Clover Meadow.
- Gardens ("gardens": true: beds dry out, grass grows, handymen water and mow) are on from 11 onward and in the sandbox (since 2026-12-24; before that only in 14, 18 and 20). 11 is the first park with them and its blurb says so in one sentence. 14 keeps gardens as part of its picture (keep the beds in bloom for the VIP) but no longer calls them new. Parks 1 to 10 and the tutorial stay without, so the early lessons about rides, money and staff read plainly.
- Guest groups ("groups": true: couples, families and teens who arrive, ride and leave together, DESIGN 7.18) are on from 4 and in the sandbox. Clover Meadow, 2 and 3 keep every guest alone, so the first lessons about rides, prices and the rating read plainly. Group size does not change guest numbers (one arrival per member). Since 2026-12-24 a group stays as long as a guest alone: one member holds the clock for the visit length and the rain, an unhappy member takes the group home only when the group's mean happiness is under 150 or someone is sick, and T61 waits for 30 s of waiting (DESIGN 7.18). Measured with every rule of that day, a park with groups earns about 15% less in 9 and about 9% less in 5 than the same park without them. Most of that is members who wait or walk round to the exit instead of riding, and groups who walk to a stall together. Four rules for when a group looks for a stall were tried and none did clearly better, so the lead kept the first one: any member who needs something counts. Children cannot ride the thrill rides and big coasters (ROSTER "small riders"), so a park with only those loses families sooner.
- Building below ground ("underground": true, DESIGN 5.9) is on in the sandbox and in three campaign parks (2026-12-23), each saying so in its blurb: 7 Copperbluff Quarry (track through the old workings in the pit walls), 12 Frostline Lodge (a tunnel under the mountains) and 16 Cinderpeak Caldera (track through the cone). These three have the high ground that gives a tunnel a point. 10 Lantern Bay was suggested too, but its flat seafront gives a tunnel nothing to go under, so it stays off. A park already saved keeps the rules it began with (ScenarioRules), so only new starts change.
- First aid rooms are open from 7 on, where intense coasters come in. The on-ride photo section is in research from 7 on and the photo booth from 8 on, where they were not already listed. Queue screens are always available.

26.3 The scenarios. Money in dollars. Loan is the starting loan, then the most the bank lends and the rate.

| # | File id | Diff | Map | Climate | Admission | Cash | Loan | Goal | What makes it different |
|---|---|---|---|---|---|---|---|---|---|
| 1 | clover_meadow_slice | 1 | 64 x 48 | none | rides | 50,000 | none | 425 guests, by Dec Y1 | Flat field by the road, a stream and old oaks past the fence. No research, loans or weather. The park rating is live (since 2026-12-24) |
| 2 | s02_brookside_commons | 1 | 64 x 48 | Temperate | rides | 30,000 | 8,000; 30,000 at 6% | ride tickets $2,500 in a month, by Oct Y2 | Brook through the middle, two banks at 12 m, boats |
| 3 | s03_pinecone_hollow | 2 | 64 x 64 | Temperate | both | 45,000 | 15,000; 45,000 at 7% | 3 coasters at E 4.50 or more, all of different types, by Dec Y2 | Owned strip on the rim of a deep pine hollow; the hollow is for sale at $15 a tile |
| 4 | s04_harbor_lights_pier | 2 | 64 x 64 | Warm coast | gate | 43,000 | 10,000; 10,000 at 6% | park value $50,000, by Sep Y2 | Bay along the north edge, the sea for sale for piers, gate only admission |
| 5 | s05_old_gristmill_fair | 2 | 64 x 48 | Temperate | both | 12,000 | 20,000; 40,000 at 7% | rescue: rating 480 and 200 guests at 3 month ends in a row, by Dec Y2 | Run down fair to rescue: old wooden coaster, broken wheel, dirty paths, high prices |
| 6 | s06_saltmarsh_flats | 3 | 64 x 64 | Temperate | both | 22,000 | 5,000; 12,000 at 8% | pay off the loan with 220 guests, by Dec Y3 | Low marsh at 8 m: creeks drawn as lines with bushy banks run round the edge and reach in to round pools, dry sandy humps to build on; pay off the loan |
| 7 | s07_copperbluff_quarry | 3 | 64 x 64 | Highland | both | 80,000 | 20,000; 60,000 at 7% | 4 coasters at E 5.50 or more, each 600 m or more, all of different types, by Dec Y3 | Plateau at 30 m around a quarry pit with rock and dirt floors |
| 8 | s08_twin_ponds_estate | 3 | 64 x 64 | Temperate | gate | 55,000 | 10,000; 45,000 at 6% | 1,000 guests at rating 650, by Oct Y3 | Rolling grounds, two ponds joined by a stream, a folly island, a poplar drive to the manor; boats, gate only admission |
| 9 | s09_windmill_ridge | 3 | 64 x 64 | Temperate | rides | 55,000 | 15,000; 45,000 at 7% | ride tickets $3,500 in each of 2 months in a row, by Dec Y3 | A ridge that curves across the map with rock faces; the land over it is for sale; a farmyard by the gate |
| 10 | s10_lantern_bay_boardwalk | 4 | 64 x 64 | Warm coast | rides | 10,000 | 30,000; 55,000 at 9% | rescue: rating 600 and 350 guests at 3 month ends in a row, by Dec Y3 | Run down seaside park: a rough coaster, broken benches and lamps, dark nights, vandals |
| 11 | s11_redrock_canyon | 4 | 96 x 96 | Dry heat | rides | 90,000 | 20,000; 60,000 at 8% | ride tickets $4,000 in each of 3 months in a row, by Dec Y4 | Flat topped mesas, a canyon and a river in a dry desert |
| 12 | s12_frostline_lodge | 4 | 96 x 96 | Highland | both | 30,000 | 20,000; 24,000 at 8% | pay off the loan with 350 guests, by Dec Y4 | Valley between two mountain ranges, long winters; pay off the loan |
| 13 | s13_marigold_isles | 4 | 96 x 96 | Warm coast | both | 100,000 | 20,000; 70,000 at 7% | 750 guests at rating 650, by Dec Y4 | Five islands in a warm sea, boats, the eastern islands for sale |
| 14 | s14_sunken_garden_works | 4 | 80 x 80 | Temperate | both | 52,000 | 30,000; 30,000 at 7% | park value $60,000, by Dec Y4 | Drained reservoir with a lake in its floor, old works by the gate, gardens to tend, the south for sale |
| 15 | s15_thistledown_downs | 5 | 96 x 96 | Temperate | both | 15,000 | 60,000; 90,000 at 10% | rescue: rating 650 and 700 guests at 3 month ends in a row, by Dec Y4 | Run down racecourse park: 12 old rides crowded by the gate, heavy debt |
| 16 | s16_cinderpeak_caldera | 5 | 128 x 128 | Warm coast | both | 140,000 | 40,000; 100,000 at 8% | 5 coasters at E 6.50 or more, 350 m or longer, all of different types, by Dec Y5 | Volcano island: steep cone, crater lake, flat lowland ring |
| 17 | s17_halfmoon_lagoon | 5 | 128 x 128 | Warm coast | rides | 140,000 | 30,000; 90,000 at 8% | ride tickets $3,000 in each of 3 months in a row, by Dec Y5 | Crescent of land around a lagoon, boats |
| 18 | s18_glassridge_heights | 5 | 128 x 128 | Temperate | both | 150,000 | 30,000; 80,000 at 9% | 1,000 guests at rating 650, by Dec Y5 | Terraces and ridges, a lookout path on the plain below, gardens |
| 19 | s19_driftwood_delta | 5 | 128 x 128 | Temperate | both | 30,000 | 10,000; 20,000 at 10% | pay off the loan with 270 guests, by Dec Y5 | One river comes in from the north east and splits into winding arms round sandbars and islands; boats; the south half for sale |
| 20 | s20_starlight_exposition | 5 | 128 x 128 | Temperate | both | 100,000 | 50,000; 150,000 at 7% | park value $300,000, by Dec Y5 | Show ground: a round basin with an island right in front of the gate, four curved canals to round pools, a raised lawn with a pavilion of each theme, gardens |

Start month is March, except 4, 7 and 13 (April). Starting park rating is 500, except 5 (280), 10 (230) and 15 (210). Vandalism and dark nights start at 10 (1.3a). Each group mixes the goal kinds, so no two parks in a group ask for the same thing in the same way.

26.4 How the numbers were set (second pass, 2026-12-23). A probe bot plays each scenario headless from its start month for 12 months, through the first winter, in runs of about 30 seconds that save and reload the park. It builds flat rides (one of each kind first, then the most guest room per dollar), a food and a drink stall per 4 rides, a restroom per 8, bins and benches along paths, a handyman per 150 guests (more when litter builds up) and a mechanic per 6 rides. Where a coaster type is open and a box of free owned land fits, it builds one from a fixed layout (wild mouse, mine train, looping, junior or a small wooden layout), clearing scenery out of the way first as a player would. In a rescue park it first sets prices back to normal, reopens closed rides and hires a mechanic. It borrows when cash falls under $1,500 and keeps about $3,000 in hand, like a careful player. It never researches, markets, raises prices above normal or hires guards. Each goal is set at or under what the bot reached, so a player who builds a real park wins with room to spare. Coaster goals are proven on the map with the same fixed layouts (26.6).

26.5 Balance notes from the probes (second pass, 2026-12-23).
- The economy is front loaded. A park makes most of its money from May to October and loses a little each month from December to April. Every park now has loan room left after its start (ECONOMY 16), and in the second runs no park went bankrupt in its first year. The closest was 15, a difficulty 5 rescue, which ended its first March with $577 and the whole loan used, after winning in October.
- Guest numbers follow ride capacity, and ride capacity follows money, so the goals scale with cash more than with map size.
- The cleanliness part of the rating fell to 0 at 0.15 dirt a path tile, and one guest being sick in a queue cost 20 to 30 points. It was the biggest source of rating swings in the runs. It now reaches 0 at 0.5 a tile (DESIGN 17.1, ECONOMY 16 change 8), so the goals only get easier.

26.6 What is proven. Each park was played for 12 months by the bot of 26.4 with no script error and no loss. The table says how each goal now in the file is known to be reachable. The runs, the lowest cash and the winter results are in docs/design/tuning-2026-12-23.md.

| # | Goal | How it is known |
|---|---|---|
| 1 | 250 guests | Unchanged; the slice runs of section 24 |
| 2 | $1,500 of tickets in a month | Bot: $1,601 in July Y1 |
| 3 | 2 coasters at E 3.00 | Built on the map: junior 3.13 on the rim, mine train 3.38 on bought land |
| 4 | park value $45,000 | Bot $36,312 at month 12, plus $10,000 of loan room |
| 5 | rescue at 480 | Bot: August to October Y1 |
| 6 | pay off the loan, value $25,000 | Bot: $4,000 left in March Y2 and falling |
| 7 | 2 coasters at E 3.00, different | Built on the map together: junior 3.13 and wooden 3.39 |
| 8 | 400 guests at 600 | Bot with groups: 422 guests at 651 in August Y1 |
| 9 | $1,500 of tickets, 2 months | Bot: September and October Y1 |
| 10 | rescue at 560, 270 guests | Rules of 2026-12-24, bot with care: rating 589 or more all year; guests 257, 312 and 249 at the ends of July to September Y1, so it just misses in Year 1 and one more ride wins it in Year 2. Goal replays (2026-12-24, two seeds): won in month 18 and month 6 |
| 11 | $2,000 of tickets, 3 months | Bot: May to July Y1 |
| 12 | pay off the loan, 150 guests | Bot: $15,000 down to $6,000 by January Y2 |
| 13 | 650 guests at 600 | Bot with groups: 694 guests at 688 in July Y1 |
| 14 | park value $100,000 | Bot $91,266 at month 12, plus $12,000 of loan room, three years early |
| 15 | rescue at 600, 350 guests | Rules of 2026-12-24, bot with care: with 4 mechanics July to October Y1 (rating 631 to 690, 417 to 572 guests); with 2 mechanics the rating falls to 558 in October as old rides break, and it misses. Goal replays (2026-12-24, two seeds): won in month 7 and month 6 |
| 16 | 3 coasters at E 4.50, 350 m | Raised from 3.50 on 2026-12-23 after the coaster calibration. Seven of the park's coaster types have a built-in design from 6.57 to 7.38 that fits on its land (tuning file) |
| 17 | $4,200 of tickets, 3 months | Bot: June to August Y1 |
| 18 | 750 guests at 600 | Bot with groups: 805 guests at 646 in July Y1. Rules of 2026-12-24: a 5 ride park never fell below 609 in Year 1 |
| 19 | pay off the loan, value $20,000 | Bot: about $7,000 a year off the loan, so about four years of the five |
| 20 | park value $280,000 | Bot $256,488 in November Y1, plus $49,000 of loan room |

26.7 Goals and starting parks in the file (added 2026-12-23). The engine now checks every objective kind of DESIGN 20.1, more milestone kinds, and places a starting park. Every key below is optional unless it says needed. The loader checks every key; a bad objective falls back to no goal, one bad milestone drops the list, and a bad starting park falls back to none, each with an error line that the data test fails on. Money is in cents, ratings and excitement in hundredths, as everywhere in the data.

Objective kinds. Every objective may have "text" and "deadline_months" (the start month is month 1; 0 or missing means no deadline).
- guests: target (needed), rating. Met at the end of any day.
- park_value: target (needed). End of any day.
- ride_income: target (needed), months 1 to 3. Met at the end of a month when ride tickets reached the target in each of the last months.
- coasters: target (needed, a count), excitement, length (meters), different (true or false: all of different types). Open and broken down coasters count. End of any day.
- repay_loan: value (park value), guests. The loan is 0 and the extra conditions hold. End of any day.
- rescue: rating, guests, months (needed). All three, plus cash at $0 or more, at each of the last months month ends.
When the live park rating is on, a park also loses if the rating is below 150 at four month ends in a row, counted only after the first six months (DESIGN 20.6). Clover Meadow and Brookside Commons have had the live rating since 2026-12-24, like every other campaign park, so the rule applies there too. A park that bad is far from the goal anyway.

Milestone kinds. Each has kind, target (needed unless said) and text. At most 5.
- open_rides, open_food_and_drink (no target), guests, rating, park_value, coaster_trains, award, cash_streak (month ends in a row at $0 or more), loan_repaid (cents repaid since the start).
- open_ride_type, open_stall_type: def (needed). open_ride_category: category (needed: coaster, thrill, gentle, water or transport), area (the entrance inside [x0, y0, x1, y1]).
- coaster_excitement: excitement (needed); target is how many coasters.
- monthly_profit, ride_income: one completed month at or over target. monthly_profit may limit the months with "months": [11, 0, 1] (0 is January).
- research_done: def, or category with target items in it.
- staff: role (needed: handyman, mechanic, security, entertainer). repair_ride: def (no target).
- max_intensity: no open ride over target. dirt_per_tile: dirt under target thousandths a path tile. lost_guests: under target percent of the guests in the park.
- land_bought: target tiles bought, inside area if given. path_over_water. paths_join: from and to (needed, [x, y]), joined by paths.
- vip_praise: target VIP visits that ended in praise (DESIGN 7.19).

VIP visits. "vip": {"months": [N, ...]} announces a VIP at the end of each scenario month N (month 1 is the start month); the VIP arrives 2 days later. With the live park rating on, VIPs also come on their own as DESIGN 7.19 says, at most once a calendar year. Without the live rating, as in Clover Meadow, only the months in the file bring one.

Gardens and grass. The top-level switch "gardens": true turns on DESIGN 11.8 and 12.2: garden beds dry out over 16 days and wilt below a water level of 30 (their scenery value counts at 25%), and owned grass tiles with nothing on them grow one length step every 8 days, up to long grass, which takes a point of scenery value off each neighbor. Handymen water beds and mow grass from a path within one tile. Off by default, so beds stay fresh and grass stays short. It asks more of the player, so it stays off in Clover Meadow. Parks 11 to 20 and the sandbox turn it on (26.2).

Map keys. "owned" may be one rectangle or a list of them. "paint" is a list of {paint, area}, painted in order: grass, short_grass, sand, dirt or rock. "for_sale" is a list of {"rect": [x0, y0, x1, y1], "price": cents per tile}, at most 256 entries, price 1 to 100,000,000. Missing means nothing is for sale. The player buys it with the Land tool, and the milestone land_bought counts what was bought. Owned tiles inside a rectangle stay owned. Example: "for_sale": [{"rect": [6, 27, 57, 57], "price": 1500}] sells the south half of Pinecone Hollow at $15 a tile.

Night. The top-level switch "night": true turns on the night rules of DESIGN 16.6: fewer arrivals in the night phase (f_night, 7.4) and guests unhappy on unlit paths (T39). Without it the light cycle is only in the picture.

Groups. The top-level switch "groups": true turns on guest groups (DESIGN 7.18). Off, every guest arrives alone.

Starting park: the key "existing". Everything is placed by the same commands a player uses, so it must follow every rule: owned land, room to fit, items listed in "available", queues that reach their entrance, coasters that close and pass their test. Nothing is charged or booked. What is placed is marked as the scenario's, so it counts in park value and a demolish refunds a quarter (ECONOMY 2.6). A test places every scenario's starting park and fails on any refusal.
- rides: [{def, x, y, rot, entrance: [x, y, dir], exit: [x, y, dir], state ("open", "closed" or "broken"; default open), age_months, condition (0 to 100), price_factor (percent of the fair price), name}].
- coasters: [{def, layout, x, y, z, dir, station_length, pieces, close, trains, cars, entrance, exit, state, age_months, condition, price_factor, name, excitement, intensity, nausea}]. layout is an id naming the design. pieces is the list of track piece ids built forward from the station: "id", "id:modifier", "id:brake:speed" (tenths of m/s) or {piece, modifier, brake_speed}. close true finishes the circuit with the builder's closing search. Every state but "untested" runs the test lap at the start. excitement, intensity and nausea are the ratings the designer expects; the test checks the built coaster's excitement within 0.30.
- stalls: [{def, x, y, rot, open (default true), price_factor}].
- paths: [{tiles, kind ("path" or "queue"), style}]. One entry is one stroke. A tile is [x, y] on the ground or [x, y, z, slope] for raised paths and bridges (slope -1 is flat, else the direction it rises toward).
- items: [{x, y, edge, def, broken, z}]. z picks the piece when a tile has more than one.
- scenery: [{def, x, y, rot, side}]. side is for walls, fences and hedges (edge pieces, DESIGN 18.1a): 0 north, 1 east, 2 south, 3 west. The piece stands on that side of tile x, y, facing into it; a second entry on the same side stacks on the first. Without side an edge piece stands on the side its rot faces (side = 4 − rot, so rot 0 is north and rot 1 is west). The loader refuses side on anything else.
- staff: [{kind, level (1 to 3), zone (a list of tile rectangles), duties (the duties that are on; the rest are off)}].
- litter: {count, seed}: pieces dropped one at a time on path tiles picked with the seed.
- fee_factor: the entrance fee as a percent of the fair entrance value, rounded down to $0.50.

Placing order: rides, coasters, paths, items, stalls, scenery, staff, then tests, ages, prices, opening and breakdowns, then litter.

A short worked example, on Clover Meadow's map. An old carousel has broken down, two benches by the gate are broken, a handyman sweeps the middle, and there is litter about.

```json
"objective": {"kind": "rescue", "rating": 550, "guests": 200, "months": 2, "deadline_months": 10},
"milestones": [
	{"kind": "repair_ride", "def": "carousel"},
	{"kind": "dirt_per_tile", "target": 200}
],
"existing": {
	"rides": [{"def": "carousel", "x": 19, "y": 25, "entrance": [20, 28, 2], "exit": [18, 26, 3],
		"state": "broken", "age_months": 30, "price_factor": 150}],
	"paths": [
		{"kind": "queue", "tiles": [[20, 29]]},
		{"kind": "path", "tiles": [[17, 26], [17, 27], [17, 28], [17, 29], [17, 30]]}
	],
	"items": [
		{"x": 24, "y": 35, "edge": 1, "def": "bench", "broken": true},
		{"x": 24, "y": 36, "edge": 3, "def": "bench", "broken": true}
	],
	"staff": [{"kind": "handyman", "zone": [[16, 24, 31, 40]], "duties": ["sweep_litter", "empty_bins"]}],
	"litter": {"count": 40, "seed": 7}
}
```

Not built yet, from sections 2 to 22: guests already in the park at the start, tunnel tiles, filling a pit or crater, transport stations on several islands, routes that climb terraces, themed ride counts, and repairing broken queue screens.

26.8 Starting parks as built. A scratch composer built each one with the player's own commands on the scenario's map (coasters from the small test circuits of the track tests, flat rides placed near the paths and linked by path and queue), and wrote what it placed into "existing". Every ride is connected and rideable unless the list says broken or closed. The starting park test (tests/sim/park) places all of them with no refusal and checks each coaster's excitement.
- 5, Old Gristmill Fair. A short wooden coaster, "Old Gristmill Wood" (E 3.39), condition 20; carousel, condition 30; big wheel, broken; spinning cups, closed; burgers, soft drinks and a restroom. All aged 60 months, ride and stall prices at 130% of fair. 8 benches, all broken, and 2 bins. 2 handymen zoned to the gate plaza, so the far paths go dirty, and the blurb says so. 120 pieces of litter on its 80 path tiles (300 until 2026-12-24, when two handymen could never dig out), so cleanliness starts at 0 and comes back once the player has swept up a third of it, the entrance fee at 110% of fair, 68 trees and bushes. Cash $12,000, loan $20,000 of $40,000, rating 280. The fair is crowded: old rides must go before there is room for a big coaster, and the blurb says so.
- 10, Lantern Bay Boardwalk. A rough wooden coaster, "Lantern Bay Wood": tight flat turns taken fast, E 1.06 and I 14.43 (measured 2026-12-23), condition 25, so the milestone asks the player to fix or replace it. Big wheel, carousel, spinning cups, swinging ship and bumper cars, condition 40 to 60. Burgers, fries and soft drinks. All aged 84 months at 130% prices. 10 benches, all broken; 4 bins; 8 lamps, 6 of them broken, on dark paths. 2 handymen and a mechanic, no guard. 200 pieces of litter. The beach and boardwalk path run along the sea. Cash $10,000, loan $30,000 of $55,000 at 9%, rating 230.
- 15, Thistledown Downs. A looping coaster, "Downs Loop" (E 4.09), aged 96 months; a wild mouse, "Downs Mouse" (E 3.98, from the December 2026 calibration); 10 flat rides crowded by the gate, while the racecourse oval of path stands empty; 7 stalls with 2 restrooms and a balloon shop, prices at 130%. 16 benches (4 broken) and 8 bins. 4 handymen and 2 mechanics, no information kiosk. 250 pieces of litter, the fee at 110%. Cash $15,000, loan $60,000 of $80,000 at 10%, rating 210.
- The designed versions (sections 7, 12 and 17) are bigger: 22 rides in 15, three coasters with set excitement, and the boardwalk on stilts in 10. The built ones are smaller so they place on these maps with the track pieces the composer knows. They can grow toward the design later.

26.9 Parks waiting for rides. The chairlift landed on 2026-12-23. It is open from the start in 12 (Frostline Lodge, where a milestone asks for one up the valley side) and 18 (Glassridge Heights, where paths must climb between terraces), and it is a research item in 9 (over the ridge), 11 (across the canyon), 16 (up the cone) and 20. Boats wait for reshaped shores in 4, 6, 12 and 14 (26.2).

26.10 Buildings in the starting parks (2026-12-24). Seven parks start with one small building made from the wall, door, window, trim and roof pieces of a theme the park has open or in research (DESIGN 18.1a, 18.1b). Old Gristmill Fair has the Medieval castle theme neither open nor in research, so its "available" list names the four pieces its mill house uses (castle_wall_timber, castle_wall_slit, castle_wall_gate, castle_roof_tile): the player may build those four, not the rest of the theme (DESIGN 15.3). Each stands beside the best building ground, never on it, with its door on a path where the park has one. It is the scenario's own scenery: it counts in park value at list cost, the player can take it down for no refund (ECONOMY 2.6), and roofs stand on the walls, so they come down first. None of these parks has a park value goal.

| Park | Building | Tiles | Levels | Pieces | Door | Around it | Park value added |
|---|---|---|---|---|---|---|---|
| 5 Old Gristmill Fair | Mill house on the east bank of the mill stream | 48..50, 28..29 | 2 | castle timber, slit, gate; tile roof | east, to the meadow (no path on that bank) | 2 flower beds, a hay cart, the farm windmill at 47,31 | $737 |
| 8 Twin Ponds Estate | Gatehouse beside the drive | 34..36, 55..57 | 2 | castle timber, slit, gate; tile roof | west, one path tile to the drive | 2 lamps on the drive, 2 flower beds, a bush | $550 |
| 10 Lantern Bay Boardwalk | Harbor tavern between the boardwalk and the bay | 45..47, 28..30 | 1 | pirate harbor, window, door; sail roof | west, on the boardwalk | 2 lamps, a chest, an anchor | $364 |
| 11 Redrock Canyon | Saloon by the gate path on the mesa | 11..13, 80..81 | 2 | western plank, window, door; false front over the door side; tin roof | east, on the gate path | 2 lamps, barrels | $348 |
| 12 Frostline Lodge | Lodge by the gate path | 15..18, 49..51 | 2 | castle timber, slit, gate; tile roof | north, on the gate path | 2 lamps, 2 flower beds by the path, 2 pines | $685 |
| 16 Cinderpeak Caldera | Old temple by the gate path | 61..63, 104..106 | 1 | jungle carved, vines, window, doors on the east, west and north sides (west and north since 2026-12-25, so paths can pass through); lintel over the door side; slab roof | east, on the gate path | 2 lamps, a pillar, a stone head | $526 |
| 17 Halfmoon Lagoon | Candy shop on the start path | 66..68, 22..23 | 1 | candy wafer, window, door; icing over the door side; gumdrop roof | south, on the start path | 2 lamps, a flower bed by the path, a lollipop | $337 |

What they change. They add no rule. Guests walking past a building get the scenery mood (DESIGN 7.6: +0.2 a second within 2 tiles of 30 scenery value), for a few seconds each pass, which moves the happiness part of the rating by less than a point. A ride built right beside one gets part of the scenery bonus (RATINGS 9.2), as the same few hundred dollars of the player's own scenery would. The flower beds in parks 11 to 20 stand next to a path, so a handyman can water them.

## 27. Soft shapes in the map recipe (2026-12-23)

Four additions to the map recipe of section 24.1 and 26.2, so maps look drawn by hand: paint and water in soft shapes, scenery scattered in an area, terraces, and a map seed for wandering edges. A map without these keys comes out exactly as before. The code is src/sim/park/map_shapes.gd (MapShapes), used by the game and by the small map pictures, so both show the same map. The loader refuses a file with a bad key, value or shape, with a line saying which.

27.1 Shapes. Every paint, water, terrace and scatter entry has exactly one shape key:
- "area": [x0, y0, x1, y1], whole tiles, both ends included, as before.
- "ellipse": [cx, cy, rx, ry]. The center is on the corner grid like a hill's, from -256 to 512, so it may lie off the map. Radii are in tiles, 1 to 128. A tile is inside when its center is.
- "line": [[x, y, width], ...], 2 to 64 points on the corner grid, -256 to 512. The width is the full width in tiles at that point, 1 to 64, and changes evenly to the next point. The ends are round. A line may start or end off the map, so a stream crosses the edge at full width.

Two optional keys on every entry with a shape:
- "wander": 0 to 4. How many tiles the edge may move in or out, in a smooth pattern about 4 tiles across. 0 gives a clean edge. 1 or 2 keeps sand and grass from meeting in a ruler line.
- "seed": the pattern of the wander. Without it the entry uses the map's "seed".

The map's own "seed" key is a whole number from 0 to 2147483647, default 0.

```json
"seed": 31
```

27.2 Ground paint. As before, entries are painted in order. Each may use any shape.

```json
"paint": [
	{"paint": "sand", "ellipse": [30, 20, 7, 4], "wander": 2},
	{"paint": "dirt", "line": [[24, 43, 2], [24, 30, 3], [40, 22, 2]], "wander": 1}
]
```

27.3 Water. As before, a tile gets the level only where the level is above its lowest corner. So a stream needs ground below its level: lay a row of hollows along the line, or lower the base. This stream comes in from the west edge, widens and leaves at the south edge.

```json
"water": [
	{"level": 11, "line": [[-4, 18, 3], [14, 22, 4], [22, 34, 5], [26, 52, 5]], "wander": 1}
]
```

27.4 Scenery in an area ("scatter", at most 256 entries). For clumps, avenues and reeds along a bank. Keys:
- "def": one scenery id, or "mix": [[id, weight], ...], 1 to 16 pairs with weights from 1 to 100. Exactly one of the two. Only items of kind "scenery" are placed.
- A shape (27.1).
- "density": the percent of free tiles in the shape that get an item, 1 to 100, default 30.
- "path_gap": tiles kept clear around the gate, the road and the start path, 0 to 8, default 1.
- "water_gap": tiles kept clear of water, 0 to 8, default 0. 0 lets an item stand on the bank, never on the water.
- "seed", "wander".
- "side": 0 north, 1 east, 2 south, 3 west. The walls, fences and hedges of the entry stand as edge pieces (DESIGN 18.1a) on that side of each tile they land on, all in one line. Other kinds in a mix land as without it. Without side they are whole tile items turned at random, so a row zigzags. A tile inside a gap is skipped, as for any scatter item, but a tree or other item on the tile does not stop an edge piece, since it takes no tile. On a free tile, a piece the edge rules refuse (another piece already on that edge, a path crossing it) is a line in the start errors. The loader refuses side on an entry with no wall, fence or hedge among its kinds. In the game's own files an entry with a wall, fence or hedge among its kinds must give its side; a player's scenario made before sides loads without it.
Items stand on owned land or off it alike. They are placed after the "trees" list, row by row, so a tile already taken is skipped. Like the trees, they count as the scenario's.

```json
"scatter": [
	{"mix": [["tree_oak", 3], ["tree_birch", 1]], "ellipse": [8, 10, 6, 4], "density": 60, "wander": 1},
	{"def": "castle_poplar", "line": [[24, 40, 1], [24, 26, 1]], "density": 100, "path_gap": 1},
	{"def": "bush_round", "line": [[-4, 18, 7], [14, 22, 8]], "density": 40, "water_gap": 0},
	{"def": "fence_picket", "area": [0, 45, 3, 45], "density": 100, "side": 2}
]
```

The fence is a row along the south side of four tiles, one tile north of a drive.

The avenue is a line one tile wide that runs beside the start path; path_gap 1 keeps it one tile off the path. For reeds along a bank, use a band a little wider than the stream and water_gap 0: the items fill the bank on both sides.

27.5 Terraces ("terraces", at most 64 entries). A level shelf at height "z" (0 to 64 m) in the shape, with the ground blended evenly back to its own height over "slope" tiles around it (0 to 32, default 0). Terraces go after the hills and before the smoothing, in order, so a later one cuts into an earlier one. The smoothing still raises any corner more than 4 m below a neighbor, so a slope narrower than the height difference divided by 4 is raised to the 4 m rule. Keep z an even number of meters away from the gate's height when paths will join it (26.2).

```json
"terraces": [
	{"z": 24, "ellipse": [40, 14, 5, 3], "slope": 4, "wander": 1},
	{"z": 18, "line": [[30, 8, 3], [46, 8, 3]], "slope": 3}
]
```

27.6 Water past the map edge. The world keeps no water off the map. How the land and water go on outside the map is drawn by the terrain view, which reads the map's edge rows. A stream that crosses the edge and a stream that runs along the edge both look like water at the edge to it. The lead has the note on what the view needs (the sim engineer's report of 2026-12-23).

## 28. The path through the campaign (2026-12-23)

One row per park, in order. "New" is what the park adds to the game: rides first offered (a star means by research), systems and the kind of land. Time is how long the bot of 26.4 took to meet the goal, or the arithmetic of 26.6 where it did not run long enough, in game months and in play time at 1x (a month is 8 minutes; at 4x it is a quarter of that). Difficulty is the file's 1 to 5. A player who builds a real park wins sooner.

| # | Park | New | Goal | Time to win | Diff |
|---|---|---|---|---|---|
| 1 | Clover Meadow | the basics: paths, queues, flat rides, stalls, staff, the park rating; the looping coaster; a flat field | 425 guests | about 6 months, 50 min | 1 |
| 2 | Brookside Commons | seasons, weather and the bank loan; junior coaster, mine train, rowing boats; a brook | ride tickets $2,500 in a month | 6 to 7 months, 55 min | 1 |
| 3 | Pinecone Hollow | entrance fee on top of tickets, buying land, a rating milestone; wooden coaster, wild mouse, car ride; a deep hollow | 3 coasters at E 4.50 or more, all of different types | about 6 months, 50 min | 2 |
| 4 | Harbor Lights Pier | research, gate fee only, guest groups, paths over water; observation tower, bumper boats*; a seafront | park value $50,000 | 14 to 18 months, 2 h | 2 |
| 5 | Old Gristmill Fair | a rescue: breakdowns, repairs, advertising, cleaning up; bumper cars*, haunted house*, miniature railway*; a crowded old fair | rescue at rating 480 | about 8 months, 1 h | 2 |
| 6 | Saltmarsh Flats | a full loan and no more credit; river rapids*; marsh, creeks and ponds | pay off the loan with 220 guests | about 17 months, 2 h 15 | 3 |
| 7 | Copperbluff Quarry | intensity, building underground; corkscrew coaster, free fall tower*, inverted*, bobsled*; a deep pit | 4 coasters at E 5.50 or more, each 600 m or more, all of different types | about 10 months, 1 h 20 | 3 |
| 8 | Twin Ponds Estate | boat hire, awards, looks that sell a gate fee; swan boats, log flume, story ride*, splash boats*; parkland | 1,000 guests at rating 650 | 6 to 7 months, 55 min | 3 |
| 9 | Windmill Ridge | two trains on one coaster, building over a ridge; looping ship, twisting arm, chairlift*, monorail*, hyper*, spinning coaster* and three flat rides*; farmland | ride tickets $3,500 in each of 2 months in a row | about 6 months, 50 min | 3 |
| 10 | Lantern Bay Boardwalk | night, lamps, vandals and guards; a second rescue; rocket tower*; a seaside boardwalk | rescue: rating 600 and 350 guests at 3 month ends in a row | about 18 months (the summer of Year 2), 2 h 25 | 4 |
| 11 | Redrock Canyon | summer heat and water rides, garden care (watering, mowing); launched coaster, go-karts, vertical drop*, hybrid*, water coaster*, motion simulator*; desert and canyon | ride tickets $4,000 in each of 3 months in a row | about 6 months, 50 min | 4 |
| 12 | Frostline Lodge | long winters, the chairlift, tunnels; 3D cinema, circus tent*, outrider coaster*; mountains | pay off the loan with 350 guests | about 18 months, 2 h 25 | 4 |
| 13 | Marigold Isles | islands and bridges, fireworks; flying coaster*; a warm sea | 750 guests at rating 650 | about 5 months, 40 min | 4 |
| 14 | Sunken Garden Works | gardens as the park's picture, a VIP visit; suspended coaster, great pendulum*; a drained reservoir | park value $60,000 | about 14 months, 1 h 50 | 4 |
| 15 | Thistledown Downs | lost guests and maps, staff training; the third rescue; an old racecourse | rescue: rating 650 and 700 guests at 3 month ends in a row | about 7 months with a mechanic per 3 rides, 1 h | 5 |
| 16 | Cinderpeak Caldera | big coasters on a mountain, tunnels through the cone; a volcano island | 5 coasters at E 6.50 or more, 350 m or longer, all of different types | about 12 months, 1 h 35 | 5 |
| 17 | Halfmoon Lagoon | big crowds, ride capacity, entertainers for long queues; a sand crescent | ride tickets $2,800 in each of 3 months in a row | about 7 months, 55 min | 5 |
| 18 | Glassridge Heights | paths that climb between levels; stand-up coaster*; terraces and ridges | 1,000 guests at rating 650 | about 6 months, 50 min | 5 |
| 19 | Driftwood Delta | very tight money, islands to buy; a river delta | pay off the loan with 270 guests | about 4 years, 6 h | 5 |
| 20 | Starlight Exposition | everything at once, the largest map; a show ground with a canal cross | park value $300,000 | about 14 months, 1 h 50 | 5 |

28.1 What the table shows.
- Every system of DESIGN has a park that names it: the rating (1), the loan (2), land (3), research and groups (4), breakdowns and marketing (5), intensity and underground (7), boats and awards (8), multiple trains (9), night and vandalism (10), weather extremes and gardens (11, 12), fireworks (13), VIPs (14), lost guests and training (15), entertainers (17). Staff hiring, prices and the track designer come with Clover Meadow and the tutorial.
- Neighbours differ in land and goal. The closest pair is 16 and 17, both warm and full of palms; one is a steep volcano with a coaster goal and the other a flat sand crescent with a ticket goal, so they play differently. The three loan parks (6, 12, 19) and the three rescues (5, 10, 15) are spread out.
- Parks 15, 16, 17, 19 and 20 bring no new ride; the last one, the stand-up coaster, comes by research in 18. These parks test what the player knows, which suits the last group. (Of the first 53 rides. Since 2026-12-24 each of these parks also brings 10 to 14 of the eighty new rides: section 29.)
- Most goals fall in the first year, so the game stays relaxed. Parks 6, 12 and 19 are the slow ones because paying a loan off takes time. Park 19 at about four years of its five is the tightest in the campaign and stays the hardest on purpose.
- Coaster goals sit well under the built-in designs that fit each park (tuning file). Research order needs no change after the calibration: every coaster a goal asks for is open from the start in its park.


## 29. The eighty new rides in the parks (2026-12-24)

Which park offers which of the rides of RIDES_80. Written by the game designer on 2026-12-24 for the lead. The numbers of the rides themselves are in docs/design/tuning-2026-12-24-rides80.md.

29.1 Rules.
- Every campaign park gets 6 to 14 of the new rides, chosen for its place: a pond park gets the frog hoppers, the canyon the rodeo bulls and the scorpion, the volcano the lava launcher, the expo and the heights the greatest ones.
- Every new ride stands in at least two parks.
- The parks of group A (1 to 5) open with at most 10 rides of every kind together, so a beginner is not flooded. The new rides they open with are cheap medium ones of research tier 1. See also 29.1a.
- Most new rides come by research, slotted between the rides already in each list, so that at Normal funding a ride (old or new) arrives about every two to three months. Three parks had no research list (Clover Meadow, Brookside Commons, Pinecone Hollow) and now have one. They start with research funding at None (DESIGN 15.1, the "research_funding" key, still to be built), so a beginner pays nothing until it turns research on.
- The greatest rides come last: Orbit Works, Sky Needle, Storm King and the Cloudbreaker Coaster are in parks 18 and 20 only, at the end of the new rides in each list. At Normal funding they arrive in the last third of the deadline, at High about 15 to 20 months sooner.
- The sandbox needs nothing: its "available" list is empty, which opens every ride.
- A ride goes into a list only once its data file exists. The rides marked "file to come" wait until then.

29.1a How a park reveals its rides (second look, 2026-12-24). The game has 133 rides, too many for a new player at once. The rules:
- A park of groups A and B (1 to 10) opens with 8 to 12 rides to build, of every kind together.
- New rides come in small bites: one at a time by research, never a batch.
- Each step mixes the kinds. Rides are counted as gentle (intensity under 3.00, or a coaster type that typically rates under 3), medium (3.00 to 5.49) or thrilling (5.50 and up). The start list has gentle and medium rides, and no more than 3 rides of one kind follow each other in the research list before the deadline at Normal funding.
- Every park has at least one new ride by the first half of its deadline at Low funding.

The first plan of 29.2 broke these rules in these places, and 29.2 is now corrected:

| Park | What broke | Correction |
|---|---|---|
| 1 Clover Meadow | 4 medium rides in a row in research | caterpillar dash moved up between the busy bees and the frog hoppers |
| 5 Old Gristmill Fair | 4 gentle rides in a row (windmill wheel, bumper cars, busy bees, haunted house) | busy bees replaced by the umbrella whirl (medium) after the haunted house; the dragon coaster moved up after the bumper cars |
| 7 Copperbluff Quarry | 4 thrilling rides in a row at the start of research | clockwork whirl moved up right after the snap jaws |
| 9 Windmill Ridge | 13 rides at the start | windmill wheel moved from the start to the first research item; propeller now before the somersault coaster |
| 11 Redrock Canyon | 16 rides at the start; 4 thrilling in a row | rolling barrels, rodeo bulls and sidecar coaster moved to research, set between the thrill rides |
| 13 Marigold Isles | 14 at the start; 5 thrilling in a row at the end | hula disc and jellyfish drift moved to research; deep dive and half pipe surf set between the thrill rides |
| 15 Thistledown Downs | 16 at the start; 8 thrilling in a row | steeple chase and rolling barrels moved to research; the medium and gentle new rides set between the thrill rides |
| 16 Cinderpeak Caldera | 15 at the start; 4 thrilling in a row | snap jaws, tumble bench and bamboo slide moved to research; the bamboo slide, chairlift, motion simulator and splash boats break the thrill runs |
| 17 Halfmoon Lagoon | 18 at the start; 4 thrilling in a row | jellyfish drift, flying carpet and half pipe surf moved to research, one between each pair of thrill rides |
| 18 Glassridge Heights | 16 at the start; 10 thrilling in a row | moon hopper, airship swing and snow sleds moved to research between the thrill rides; the black hole after the story ride |
| 19 Driftwood Delta | 15 at the start | tugboat rock and kraken tubs moved to research |
| 20 Starlight Exposition | 23 at the start | umbrella whirl, music box, moon hopper and big beat moved to research, among the thrill rides |

Parks 11, 15, 17, 18, 19 and 20 still open with 13 to 19 rides, all of them from the first 53 rides. They are the parks of the last two groups, for players who know the game. Their lists were left as they are, because qa-tester's goal runs used them.

29.2 What each park gets. "After" names the item in the park's research list that the new ride follows; "the start" means first in the list.

| Park | Open from the start | Research: new ride, after this item |
|---|---|---|
| 1 Clover Meadow | none | busy_bees after the start; caterpillar_dash after busy_bees; frog_hoppers after caterpillar_dash; dragon_family after frog_hoppers; balloon_rise after dragon_family; soapbox_derby after balloon_rise |
| 2 Brookside Commons | frog_hoppers, umbrella_whirl | soapbox_derby after the start; busy_bees after soapbox_derby; steeple_chase after busy_bees; windmill_wheel after steeple_chase; dragon_family after windmill_wheel; balloon_rise after dragon_family |
| 3 Pinecone Hollow | caterpillar_dash, soapbox_derby | toboggan_run after the start; dragon_family after toboggan_run; dragon_chase after dragon_family; snap_jaws after dragon_chase; beetle_bowl after snap_jaws; treetop_cycles after beetle_bowl |
| 4 Harbor Lights Pier | tugboat_rock, jellyfish_drift | kraken_tubs after spinning_cups; whale_tail after wild_mouse; swing_boats after bumper_boats; dock_crane after pizza_stall |
| 5 Old Gristmill Fair | rolling_barrels, music_box | windmill_wheel after mine_train; dragon_family after bumper_cars; umbrella_whirl after haunted_house; grand_carousel after balloon_shop |
| 6 Saltmarsh Flats | frog_hoppers, kraken_tubs | sidecar_coaster after river_rapids; dock_crane after bumper_boats; umbrella_whirl after pizza_stall; balloon_rise after first_aid; superbike_coaster after block_brakes; propeller after cash_machine |
| 7 Copperbluff Quarry | toboggan_run, twin_hammers | snap_jaws after block_brakes; clockwork_whirl after snap_jaws; blade_coaster after vertical_loop; sky_hook after inverted_coaster; pipeline_coaster after wild_mouse; canyon_swing after half_loop |
| 8 Twin Ponds Estate | busy_bees, frog_hoppers | music_box after river_rapids; steeple_chase after bumper_boats; treetop_cycles after story_ride; dragon_chase after car_ride; flower_power after splash_boats; grand_carousel after haunted_house; gravity_garden after plush_shop; lantern_wheel after car_ride |
| 9 Windmill Ridge | none | windmill_wheel after the start; balloon_rise after chairlift; airship_swing after monorail; soapbox_derby after rising_ring; comet_swings after hyper_coaster; cyclone_disc after flip_gondola; whirlwind_tower after spin_drum; storm_chasers after spinning_coaster; somersault_coaster after pretzel_stall; propeller after noodle_stall |
| 10 Lantern Bay Boardwalk | umbrella_whirl, tugboat_rock | big_beat after spinning_coaster; lantern_wheel after bumper_boats; swing_boats after log_flume; hula_disc after rocket_tower; flying_carpet after hotdog_stall; double_blast after balloon_shop; crossfire after tshirt_shop; dock_crane after cash_machine; twin_spike after helix |
| 11 Redrock Canyon | none | rolling_barrels after the start; sidecar_coaster after chairlift; scorpion_sting after sidecar_coaster; rodeo_bulls after hyper_coaster; red_planet after rodeo_bulls; storm_chasers after vertical_drop_coaster; twin_hammers after hybrid_coaster; superbike_coaster after motion_simulator; viper_pit after water_coaster; canyon_swing after spin_drum; meteor_strike after pretzel_stall |
| 12 Frostline Lodge | snow_sleds, toboggan_run | thunder_claw after hybrid_coaster; clockwork_whirl after story_ride; comet_swings after circus_tent; ice_breaker after outrider_coaster; super_hybrid after spin_drum; trapdoor_coaster after bumper_cars |
| 13 Marigold Isles | none | jellyfish_drift after the start; whale_tail after flying_coaster; bamboo_rapids after inverted_coaster; deep_dive after splash_boats; treetop_cycles after river_rapids; hula_disc after looping_ship; tumble_bench after rising_ring; half_pipe_surf after tumble_bench; lava_launcher after half_pipe_surf; mantis_strike after candy_apple_stall; sea_serpent_spin after plush_shop |
| 14 Sunken Garden Works | busy_bees, caterpillar_dash, clockwork_whirl | flower_power after flying_coaster; beetle_bowl after hybrid_coaster; gyro_rings after great_pendulum; gravity_garden after observation_tower; wishing_well after river_rapids; pipeline_coaster after circus_tent; clockwork_titan after donut_stall; blade_coaster after candy_apple_stall; tesla_coils after tshirt_shop |
| 15 Thistledown Downs | none | steeple_chase after the start; dragon_chase after inverted_coaster; rodeo_bulls after story_ride; gyro_rings after rodeo_bulls; rolling_barrels after twisting_arm; cyclone_disc after rolling_barrels; somersault_coaster after chicken_stall; big_beat after somersault_coaster; crossfire after coffee_stall; floorless_coaster after tshirt_shop; grand_carousel after floorless_coaster; storm_launch after helix; double_blast after storm_launch; wishing_well after block_brakes |
| 16 Cinderpeak Caldera | none | scorpion_sting after block_brakes; snap_jaws after scorpion_sting; bamboo_rapids after snap_jaws; mantis_strike after vertical_loop; viper_pit after corkscrew; tumble_bench after viper_pit; storm_launch after chairlift; lava_launcher after storm_launch; trapdoor_coaster after motion_simulator; floorless_coaster after motion_simulator (2026-12-25); superbike_coaster after tshirt_shop (2026-12-25); firebird after splash_boats; meteor_strike after flip_gondola; moon_hopper after tumble_bench; nova_wheel after photo_booth |
| 17 Halfmoon Lagoon | none | jellyfish_drift after the start; hula_disc after hyper_coaster; deep_dive after launched_coaster; backwards_coaster after outrider_coaster; lantern_wheel after backwards_coaster; twin_spike after looping_ship; flying_carpet after twin_spike; whirlwind_tower after flip_gondola; half_pipe_surf after whirlwind_tower; nova_wheel after motion_simulator; bamboo_rapids after noodle_stall; sea_serpent_spin after cash_machine; firebird after photo_booth |
| 18 Glassridge Heights | none | snow_sleds after the start; thunder_claw after hyper_coaster; moon_hopper after inverted_coaster; floorless_coaster after moon_hopper; sky_hook after flying_coaster; airship_swing after sky_hook; ice_breaker after standup_coaster; black_hole after story_ride; orbit_works after black_hole; giga_coaster after cinema_3d; sky_needle after motion_simulator; cloud_coaster after plush_shop; storm_king after tshirt_shop |
| 19 Driftwood Delta | none | tugboat_rock after the start; whale_tail after river_rapids; dock_crane after looping_coaster; kraken_tubs after go_karts; deep_dive after kraken_tubs; beetle_bowl after big_wheel; swing_boats after beetle_bowl; backwards_coaster after pizza_stall; sea_serpent_spin after balloon_shop; super_hybrid after cash_machine; moon_hopper after coffee_stall; nova_wheel after theme_pirate |
| 20 Starlight Exposition | none | music_box after the start; red_planet after fountain_jets; umbrella_whirl after red_planet; clockwork_titan after spinning_coaster; nova_wheel after water_coaster; tesla_coils after go_karts; moon_hopper after tesla_coils; black_hole after motion_simulator; big_beat after black_hole; orbit_works after rising_ring; storm_king after spin_drum; giga_coaster after cinema_3d; sky_needle after circus_tent; cloud_coaster after haunted_house |

29.3 Goals. No goal gets harder: a new ride only adds a choice. Research items already in a list keep their order; new rides go between them, so an old item can arrive a few months later at the same funding. The coaster goals (3, 7, 16) may use the new tracked rides once they are researched; none needs one. Park value goals (4, 14, 20) do not get easier per dollar, because a ride adds its build cost to the park value whatever it is. Ticket goals (2, 9, 11, 17) get a little easier where a cheap medium ride opens from the start. qa-tester's campaign runs check each park after the lists go in. Section 28.1 says parks 15, 16, 17, 19 and 20 bring no new ride; that was about the first 53 rides. With this plan each of parks 15 to 20 brings 10 to 14 of the eighty.

29.5 Check of the whole plan (2026-12-24, after the rides landed). 76 of the 80 rides had files then; storm_launch, giga_coaster, super_hybrid and cloud_coaster landed on 2026-12-25 and went into the research lines planned for them in 29.2. The rules, checked with the scenario files as they are:
- Gentle early, wild late: groups A and B get the cheap medium rides and the gentle tracked rides; the very thrilling flat rides start in park 3 (snap jaws, by research) and grow from park 7 on; the four greatest come only in 18 and 20.
- No park shows them all at once: every park opens with 0 to 3 of the new rides; the rest come one at a time by research, no more than 3 of one band in a row (29.1a).
- Every park has at least three rides that feel new there, counted as rides that no park of an earlier group has (a player may take the parks of a group in any order). Three parks had fewer, and got these, all by research:

| Park | New there before | Added | Why these |
|---|---|---|---|
| 8 Twin Ponds Estate | 2 (flower power, gravity garden) | lantern wheel, after the car ride | a slow lit wheel by the ponds, gentle among gentle rides |
| 16 Cinderpeak Caldera | 1 (firebird) | moon hopper, after the tumble bench; nova wheel, after the photo booth | buggies over a crater field fit the volcano, and a medium ride breaks the thrill runs; the nova wheel is a late prize |
| 19 Driftwood Delta | 1 (moonwalk coaster) | moon hopper, after the coffee stall; nova wheel, after the pirate theme | a cheap medium ride for a tight purse, and a late prize |

The moonwalk coaster, somersault, twin spike and trapdoor coasters landed and are now in their parks: somersault in 9 and 15, twin spike in 10 and 17, trapdoor in 12 and 16, moonwalk in 17 and 19. Each new ride stands in 2 to 5 parks.

29.4 For the script. The block below is the plan of the table, for a small script (the game designer's apply_parks.js). For each park it appends the "start" ids to "available" and puts each research id right after its anchor ("^" is the first place; an anchor that is not in the list puts it before the first landmark, bridge_ruin, or at the end). It skips an id whose data file is missing or which the park already lists, and it changes only those two list lines.

<!-- rides80-plan -->
```json
{
"clover_meadow_slice":{"start":[],
"research":[["busy_bees","^"],["caterpillar_dash","busy_bees"],["frog_hoppers","caterpillar_dash"],["dragon_family","frog_hoppers"],["balloon_rise","dragon_family"],["soapbox_derby","balloon_rise"]]},"s02_brookside_commons":{"start":["frog_hoppers","umbrella_whirl"],
"research":[["soapbox_derby","^"],["busy_bees","soapbox_derby"],["steeple_chase","busy_bees"],["windmill_wheel","steeple_chase"],["dragon_family","windmill_wheel"],["balloon_rise","dragon_family"]]},"s03_pinecone_hollow":{"start":["caterpillar_dash","soapbox_derby"],
"research":[["toboggan_run","^"],["dragon_family","toboggan_run"],["dragon_chase","dragon_family"],["snap_jaws","dragon_chase"],["beetle_bowl","snap_jaws"],["treetop_cycles","beetle_bowl"]]},"s04_harbor_lights_pier":{"start":["tugboat_rock","jellyfish_drift"],
"research":[["kraken_tubs","spinning_cups"],["whale_tail","wild_mouse"],["swing_boats","bumper_boats"],["dock_crane","pizza_stall"]]},"s05_old_gristmill_fair":{"start":["rolling_barrels","music_box"],
"research":[["windmill_wheel","mine_train"],["dragon_family","bumper_cars"],["umbrella_whirl","haunted_house"],["grand_carousel","balloon_shop"]]},"s06_saltmarsh_flats":{"start":["frog_hoppers","kraken_tubs"],
"research":[["sidecar_coaster","river_rapids"],["dock_crane","bumper_boats"],["umbrella_whirl","pizza_stall"],["balloon_rise","first_aid"],["superbike_coaster","block_brakes"],["propeller","cash_machine"]]},"s07_copperbluff_quarry":{"start":["toboggan_run","twin_hammers"],
"research":[["snap_jaws","block_brakes"],["clockwork_whirl","snap_jaws"],["blade_coaster","vertical_loop"],["sky_hook","inverted_coaster"],["pipeline_coaster","wild_mouse"],["canyon_swing","half_loop"]]},"s08_twin_ponds_estate":{"start":["busy_bees","frog_hoppers"],
"research":[["music_box","river_rapids"],["steeple_chase","bumper_boats"],["treetop_cycles","story_ride"],["dragon_chase","car_ride"],["flower_power","splash_boats"],["grand_carousel","haunted_house"],["gravity_garden","plush_shop"],["lantern_wheel","car_ride"]]},"s09_windmill_ridge":{"start":[],
"research":[["windmill_wheel","^"],["balloon_rise","chairlift"],["airship_swing","monorail"],["soapbox_derby","rising_ring"],["comet_swings","hyper_coaster"],["cyclone_disc","flip_gondola"],["whirlwind_tower","spin_drum"],["storm_chasers","spinning_coaster"],["somersault_coaster","pretzel_stall"],["propeller","noodle_stall"]]},"s10_lantern_bay_boardwalk":{"start":["umbrella_whirl","tugboat_rock"],
"research":[["big_beat","spinning_coaster"],["lantern_wheel","bumper_boats"],["swing_boats","log_flume"],["hula_disc","rocket_tower"],["flying_carpet","hotdog_stall"],["double_blast","balloon_shop"],["crossfire","tshirt_shop"],["dock_crane","cash_machine"],["twin_spike","helix"]]},"s11_redrock_canyon":{"start":[],
"research":[["rolling_barrels","^"],["sidecar_coaster","chairlift"],["scorpion_sting","sidecar_coaster"],["rodeo_bulls","hyper_coaster"],["red_planet","rodeo_bulls"],["storm_chasers","vertical_drop_coaster"],["twin_hammers","hybrid_coaster"],["superbike_coaster","motion_simulator"],["viper_pit","water_coaster"],["canyon_swing","spin_drum"],["meteor_strike","pretzel_stall"]]},"s12_frostline_lodge":{"start":["snow_sleds","toboggan_run"],
"research":[["thunder_claw","hybrid_coaster"],["clockwork_whirl","story_ride"],["comet_swings","circus_tent"],["ice_breaker","outrider_coaster"],["super_hybrid","spin_drum"],["trapdoor_coaster","bumper_cars"]]},"s13_marigold_isles":{"start":[],
"research":[["jellyfish_drift","^"],["whale_tail","flying_coaster"],["bamboo_rapids","inverted_coaster"],["deep_dive","splash_boats"],["treetop_cycles","river_rapids"],["hula_disc","looping_ship"],["tumble_bench","rising_ring"],["half_pipe_surf","tumble_bench"],["lava_launcher","half_pipe_surf"],["mantis_strike","candy_apple_stall"],["sea_serpent_spin","plush_shop"]]},"s14_sunken_garden_works":{"start":["busy_bees","caterpillar_dash","clockwork_whirl"],
"research":[["flower_power","flying_coaster"],["beetle_bowl","hybrid_coaster"],["gyro_rings","great_pendulum"],["gravity_garden","observation_tower"],["wishing_well","river_rapids"],["pipeline_coaster","circus_tent"],["clockwork_titan","donut_stall"],["blade_coaster","candy_apple_stall"],["tesla_coils","tshirt_shop"]]},"s15_thistledown_downs":{"start":[],
"research":[["steeple_chase","^"],["dragon_chase","inverted_coaster"],["rodeo_bulls","story_ride"],["gyro_rings","rodeo_bulls"],["rolling_barrels","twisting_arm"],["cyclone_disc","rolling_barrels"],["somersault_coaster","chicken_stall"],["big_beat","somersault_coaster"],["crossfire","coffee_stall"],["floorless_coaster","tshirt_shop"],["grand_carousel","floorless_coaster"],["storm_launch","helix"],["double_blast","storm_launch"],["wishing_well","block_brakes"]]},"s16_cinderpeak_caldera":{"start":[],
"research":[["scorpion_sting","block_brakes"],["snap_jaws","scorpion_sting"],["bamboo_rapids","snap_jaws"],["mantis_strike","vertical_loop"],["viper_pit","corkscrew"],["tumble_bench","viper_pit"],["storm_launch","chairlift"],["lava_launcher","storm_launch"],["trapdoor_coaster","motion_simulator"],["firebird","splash_boats"],["meteor_strike","flip_gondola"],["moon_hopper","tumble_bench"],["nova_wheel","photo_booth"],["floorless_coaster","motion_simulator"],["superbike_coaster","tshirt_shop"]]},"s17_halfmoon_lagoon":{"start":[],
"research":[["jellyfish_drift","^"],["hula_disc","hyper_coaster"],["deep_dive","launched_coaster"],["backwards_coaster","outrider_coaster"],["lantern_wheel","backwards_coaster"],["twin_spike","looping_ship"],["flying_carpet","twin_spike"],["whirlwind_tower","flip_gondola"],["half_pipe_surf","whirlwind_tower"],["nova_wheel","motion_simulator"],["bamboo_rapids","noodle_stall"],["sea_serpent_spin","cash_machine"],["firebird","photo_booth"]]},"s18_glassridge_heights":{"start":[],
"research":[["snow_sleds","^"],["thunder_claw","hyper_coaster"],["moon_hopper","inverted_coaster"],["floorless_coaster","moon_hopper"],["sky_hook","flying_coaster"],["airship_swing","sky_hook"],["ice_breaker","standup_coaster"],["black_hole","story_ride"],["orbit_works","black_hole"],["giga_coaster","cinema_3d"],["sky_needle","motion_simulator"],["cloud_coaster","plush_shop"],["storm_king","tshirt_shop"]]},"s19_driftwood_delta":{"start":[],
"research":[["tugboat_rock","^"],["whale_tail","river_rapids"],["dock_crane","looping_coaster"],["kraken_tubs","go_karts"],["deep_dive","kraken_tubs"],["beetle_bowl","big_wheel"],["swing_boats","beetle_bowl"],["backwards_coaster","pizza_stall"],["sea_serpent_spin","balloon_shop"],["super_hybrid","cash_machine"],["moon_hopper","coffee_stall"],["nova_wheel","theme_pirate"]]},"s20_starlight_exposition":{"start":[],
"research":[["music_box","^"],["red_planet","fountain_jets"],["umbrella_whirl","red_planet"],["clockwork_titan","spinning_coaster"],["nova_wheel","water_coaster"],["tesla_coils","go_karts"],["moon_hopper","tesla_coils"],["black_hole","motion_simulator"],["big_beat","black_hole"],["orbit_works","rising_ring"],["storm_king","spin_drum"],["giga_coaster","cinema_3d"],["sky_needle","circus_tent"],["cloud_coaster","haunted_house"]]}
}
```

## 30. Goals, third pass (2026-12-24)

qa-tester played every park once with a goal bot (docs/reviews/qa-campaign-2026-12-24.md, seed 1, the 35 old rides, the breakdown rules before the rebalance). The aim, until a difficulty is chosen, is "relaxed": a careful player wins every park with at least a quarter of the time left, and no park on the first day. Five parks were won far too soon, five were lost. The changes:

| Park | Was | Now | Why |
|---|---|---|---|
| 1 Clover Meadow | 250 guests by Dec Y1; milestones 100 and 200 guests | 350 guests by Dec Y1, since then 425 (section 31); milestones 80 and 200 guests | won in month 2 of 10. The park held 214 guests in month 2 with 7 rides; 350 need about half as many rides again and a little earned money, so about month 4 to 6. The guest steps now climb from First Gates: 40 there, then 80 (about the first month here), 200 (about month 2) and 350 |
| 4 Harbor Lights Pier | park value $45,000 | park value $70,000; milestones $25,000 and $45,000 | won in month 2: $30,000 cash and $20,000 of loan room buy $45,000 of rides on the first days. $70,000 is $19,000 above everything the park can buy at the start, so it has to earn it |
| 6 Saltmarsh Flats | cash $60,000; loan $18,000, at most $30,000; pay off the loan with park value $25,000 | cash $30,000; loan $18,000, at most $22,000; pay off the loan with 300 guests in the park | won on day one: the cash paid the loan and the rides bought the value. In summer the qa runs held one guest for every $110 to $220 of park value, about $160 in the middle, so 300 guests need a park of about $48,000. The start buys $34,000 of it; the rest, the loan and its interest, about $35,000 in all, must be earned |
| 8 Twin Ponds Estate | 400 guests at rating 600; milestones 200 and 300 guests | 700 guests at rating 650; milestones 250 and 450 guests | won in month 3 of 31. 700 guests need a park of about $110,000; cash and loan room at the start come to $90,000, so the rest comes from the first summer's profit |
| 14 Sunken Garden Works | cash $60,000; park value $100,000 | cash $35,000; park value $95,000 | lost by a careful bot, yet a rushing player could buy $112,000 of rides on day one. Now the start buys about $87,000, so the last part must be earned, and the bar is a little lower for the careful player |
| 15 Thistledown Downs | rescue, 4 month ends in a row | rescue, 3 month ends in a row | 350 guests are reached only from July to October, so 4 in a row took until year 3. 3 in a row fits the first or second summer |
| 17 Halfmoon Lagoon | tickets $4,200 in each of 3 months | tickets $3,500 in each of 3 months; milestone $2,500 | lost: at 800 to 1,100 guests the park took about $3 to $4 a guest in tickets. $3,500 needs about 1,000 guests for three summer months, so a growing park reaches it in its second summer |
| 19 Driftwood Delta | cash $75,000; loan $30,000, at most $40,000; pay off the loan with park value $20,000 | cash $35,000; loan $30,000, at most $35,000; pay off the loan with 450 guests in the park; milestone 300 guests in place of a park value of $15,000 | won on day one, though it is meant to be the hardest park. 450 guests need a park of about $72,000; the start buys $40,000, so about $32,000 of building, the $30,000 loan and its interest must be earned, about $1,300 a month over the five years |
| 20 Starlight Exposition | cash $200,000; park value $280,000; milestones $220,000 and $250,000 | cash $100,000; park value $300,000; milestones $120,000 and $220,000 | not flagged by the run, but the same as 4 and 14: cash, loan room and the starting park came to $324,000, so a rushing player won on day one. Now they come to about $224,000 |

How the numbers were found: from the month lines of the qa run (guests and park value side by side), the money each park has at the start (cash plus loan room plus the starting park), and the rule that park value counts rides at the price paid. Every target is now at least about $20,000 above what a player can buy on the first day, so no park can be won on day one. The deadlines are unchanged. Nothing here is proven yet: qa-tester plays round two on two seeds with these files.

The three coaster parks. The bot lost them because it could not place a second or third ready-made design. The fit check shows that land and money are not the cause, so no coaster goal was lowered. tools/soak/design_fit.gd tried every design each park offers at 61 spots in 4 turns on the land as the player gets it (2026-12-24):

| Park | Designs that fit | Change |
|---|---|---|
| 3 Pinecone Hollow | the owned land is a strip 52 by 21 on the rim. Fits: meadow hopper 25 placements ($3,349, E 3.26), clover hop 18 ($4,208, E 3.24), cheese chase 31 ($5,931, E 4.79), whisker dash 7 ($4,163, E 4.53); the mine trains and the bumblebee 1 to 3; the wooden coasters none. Buying the hollow ($24,180 for all of it) opens room for the bigger ones | the soapbox derby (box 8 by 23, $2,982, E 4.14) is open from the start, so a second coaster still fits once flat rides fill the strip. 11 rides at the start. Goal unchanged |
| 7 Copperbluff Quarry | all 9 designs of the 5 open types fit, 35 to 90 placements each: corkscrew 2, junior 3, looping 2, toboggan 1, wooden 1 | none. The bot failed on linking its paths to the entrance ("no entrance spot with a way to the paths"), not on land or money |
| 16 Cinderpeak Caldera | all 5 open designs fit, 53 to 68 placements each at 41 spots: flying herons flight, hybrid ironbark, hyper cloud nine, outrider swallowtail and wingtip, each $20,231 to $22,836, E 7.20 to 7.62, 591 to 792 m, so each met the old goal (E 4.50, 350 m) and each meets the new E 6.50. The other designs of its types wait on track features in research | harder, as qa-tester advised: 4 coasters at E 6.50 or more, 350 m, each of a different type (was 3 at E 4.50). Every design passed the old bar without a choice. Now the player must pick one design of each of 4 types (flying, hybrid, hyper, outrider), since the two outrider designs count once, or build one of its own; the launched, vertical drop and inverted designs join when their track features are researched. Four designs cost about $89,000 of the $200,000 of cash and loan room. Milestones: 1 and 2 coasters at E 6.50. The bot was limited by linking paths to the entrances, and by the old rule that a broken coaster left the count |

Coaster goals and breakdowns. A coaster that has broken down still counts toward a coaster goal while it waits for its repair (DESIGN 20.1, since 2026-12-24). Before that, a breakdown on the wrong day could undo a win the player had built.

## 31. Goals, fourth pass: the cheapest early win (2026-12-24)

Round two of qa-tester's goal bot (docs/soak/campaign-2026-12-24/round2/) won s03 in month 2 and s07 in month 1 with two ready-made junior coasters, lost s04, and won Clover Meadow in month 2. The aim now: the simple bot wins after 40 to 75% of the time, and a relaxed player is never rushed. So for each park the question is: what is the cheapest, quickest way to win with the starting money and the loan? Where that falls in the first quarter of the time, the goal changed. This replaces the "Now" column of section 30 where the two differ.

Facts used. Park value counts what was built at its price and loses 1% a month, so it can be bought but not kept for free. Guests cannot be bought; they come with the season, and the first summer is months 3 to 6. Research gives 96 points a month at Low, 192 at Normal and 320 at High (tiers 200, 320, 480 and 720 points); parks 1 to 3 start at None. A ready-made design opens when its type and every track feature it uses that the park lists as research are done (tools: the design check of 30, and the research lists). A coaster goal can ask only for a count, an excitement, a length and different types, so the coaster parks are held back by research.

| Park | Deadline (quarter) | Cheapest early win before | Now |
|---|---|---|---|
| 1 Clover Meadow | 10 (2.5) | 350 guests: the bot had them early in month 3 | 425 guests. The plain bot of the tests (a careful beginner, seed 1) reached 400 on day 26, 425 on day 27 (month 3.4), 450 on day 30 and peaked at 460 in month 4, then fell to about 385 with $25,000 unspent; the goal bot reached 350 early in month 3. 425 leaves the careful player 35 guests of room at the peak. 550 (tried first) was out of the plain bot's reach |
| 2 Brookside Commons | 19 (4.8) | $1,500 of tickets: month 4 | $2,500 in a month. The first summer peaked near $1,900 with 7 rides; it takes a bigger park, the second summer, unless the player builds hard |
| 3 Pinecone Hollow | 21 (5.3) | 2 coasters at E 3.00: two juniors for $7,600 on day one | 3 coasters at E 4.50, each a different type. Day one gives only the wild mouse; a wooden coaster needs land bought in the hollow (there the old oak fits at 25 of 328 spots tried, design check of 2026-12-24); the third type is the treetop cycles (1,960 points) or the bobsled (2,280), both moved to the end of the research list (bobsled added). With research on: High month 6 (29%), Normal 10 (49%), Low 20 |
| 4 Harbor Lights Pier | 18 (4.5) | $70,000 of value was out of reach for a plain player; $45,000 could be bought | unchanged at $70,000 for now (proposed: $56,000; waiting for qa-tester's thriftier bot). Cash, loan room and the start buy $50,800 on day one; the rest has to be earned and built while the whole park loses 1% a month: about month 5 to 7 for a player who reinvests the first summer's profit |
| 5 Old Gristmill Fair | 21 | rescue: 3 month ends, won in month 6 (29%) | unchanged |
| 6 Saltmarsh Flats | 33 (8.3) | the loan can be repaid from cash on day one, but 300 guests need a park of about $48,000, and only $16,000 is left; round two had the loan still full in month 7 | unchanged |
| 7 Copperbluff Quarry | 33 (8.3) | 2 different coasters at E 3.00: two juniors on day one | 3 coasters at E 6.00, each a different type. Day one has one type that reaches it (the Hoop Parade looping coaster, 6.01; the splinter wooden is 5.99); the blade (2,400 points), inverted (2,880) and pipeline (4,240) come by research: High month 9 (27%), Normal 15 (45%), Low 30 |
| 8 Twin Ponds Estate | 31 (7.8) | 700 guests need a park of about $110,000; day one money is $90,000; the first summer held about 400 to 500 | unchanged |
| 9 Windmill Ridge | 33 (8.3) | $1,500 in 2 months: month 4 | $3,500 in each of 2 months in a row. The first summer peaked at $2,871 with 10 rides; second summer |
| 10 Lantern Bay Boardwalk | 34 (8.5) | rescue at 560 and 270 guests: month 7 (21%) | rating 600 and 350 guests at 3 month ends in a row. The first summer had 330, 319 and 379 guests from August to October; second summer |
| 11 Redrock Canyon | 46 (11.5) | $2,000 in 3 months: month 6 | $4,000 in each of 3 months in a row. The first summer held $2,500 to $2,600 a month with 15 rides; second or third summer |
| 12 Frostline Lodge | 46 (11.5) | cash $80,000 paid the $12,000 loan on day one; 150 guests in month 4 | cash $30,000, loan $20,000 of at most $24,000, pay it off with 350 guests in the park. Repaying on day one leaves about $14,000 for a park; 350 guests in a Highland summer need about $56,000 of park, so about $42,000 must be earned first: the third summer, about month 28 (61%) |
| 13 Marigold Isles | 45 (11.3) | 650 guests at 600: the first summer reached 633 in month 5 | 750 guests at rating 650 |
| 14 Sunken Garden Works | 46 (11.5) | $95,000 of value: the start buys about $87,000 | unchanged. The 1% monthly loss on $87,000 eats most of a first summer's profit, so $95,000 waits for the second year |
| 15 Thistledown Downs | 46 (11.5) | rescue, 3 month ends at 600 and 350 guests: the first summer had 426 and 548 guests with a rating near 685, a win in month 6 | rating 650 and 500 guests at 3 month ends in a row. The first summer had 500 or more for one month; second summer |
| 16 Cinderpeak Caldera | 58 (14.5) | 4 different coasters at E 6.50: flying, hybrid, hyper and outrider designs, $86,500 of $140,000, on day one | 5 coasters at E 6.50, 350 m, each a different type. The fifth type (launched or vertical drop) needs the inline roll, moved to after the chairlift in research (5,440 points), or the trapdoor coaster (7,640): High month 17 (29%), Normal 28 (49%), Low 57 |
| 17 Halfmoon Lagoon | 58 (14.5) | not known: the round one log shows $0 of tickets every month with 500 to 1,000 guests, which looks like a fault in the run (asked of qa-tester) | $4,500 in each of 3 months in a row. At about $4 a guest this needs about 1,100 guests over a summer; the first summer peaked at 816 |
| 18 Glassridge Heights | 58 (14.5) | 750 guests at 600: the first summer reached 717 in month 5 | 1,000 guests at rating 650 |
| 19 Driftwood Delta | 58 (14.5) | the loan can be repaid from cash on day one, leaving $10,000; 450 guests need about $72,000 of park | unchanged: about $62,000 must be earned first, the third summer |
| 20 Starlight Exposition | 58 (14.5) | cash, loan room and the start buy about $224,000 | unchanged. $300,000 needs $76,000 more while about $2,500 a month is lost to age; the second year at the soonest |

Not proven: the months above come from round one and two curves and the research sums, not from a run with these goals. The bot does not build its own coasters, so in 3, 7 and 16 it must research (it does) and place the designs named. In 4 and 14 the bot kept its loan at the limit and its cash idle and its park value fell after the first summer; a value goal that cannot be bought in the first quarter is above what that bot reaches, so 4 and 14 may still lose until the bot spends its profit.

## 32. Goals, fifth pass: two bots and the time they take (2026-12-25)

Aim, from the lead: the goal bot wins after 40 to 75 percent of the time allowed, and the thrifty bot (a careful player who spends only what the park earns, never borrows and buys no scenery) after 60 to 85 percent. The data come from the goal bot's round two and the thrifty bot's round three (docs/reviews/qa-campaign-2026-12-24.md). The win months below are estimates from those logs until the bots play these numbers. Where this section and section 31 disagree, this one holds.

What the runs taught:

- A guest brings the park $11 to $13 a month. Fixed costs are $1,100 to $1,500 a month, so a park breaks even at 100 to 120 guests and loses $100 to $400 a month in winter.
- A park of 6 or 7 rides peaks at 250 to 280 guests in summer, and the peaks differ a lot between seeds (s19: 366 on seed 1, 245 on seed 2).
- A park that spends only what it earns barely grows its park value: rides lose 1% of their price a month, so the value levels off near what was spent at the start (s14: $37,000 to $38,000 from month 9 to month 46). Only start money or a loan lifts a value goal. So a value goal is set just above what the start money can buy, with little or no loan room.
- Scenery adds up to 1.50 to a coaster's excitement (RATINGS 9.6). A player who decorates meets an excitement goal earlier than the bots, which do not decorate. That is a reward for skill.

| Park | Goal now | Start money | Why, and the expected win |
|---|---|---|---|
| 3 Pinecone Hollow | unchanged: 3 coasters at E 4.50, each a different type | unchanged | Round two played the old goal. By design only the wild mouse and, after buying land, the wooden coaster qualify on day one; the third type needs research that starts at None (treetop 1,960 points, bobsled 2,280). Bot about month 8 to 13 of 21 |
| 4 Harbor Lights Pier | park value $50,000 | cash $43,000, loan $10,000 of $10,000 | No loan room, so day one buys at most about $43,800. The thrifty bot's value rose about $1,100 a month: $50,000 near month 14 of 18 |
| 6 Saltmarsh Flats | pay off the loan with 220 guests | cash $22,000, loan $5,000 of $12,000 | Summer peaks were 220 to 268. The thrifty bot saves only $3,000 to $4,000 a year, so the loan is small. Repaying on day one leaves about 3 rides, under 220. Thrifty month 20 to 28 of 33; a sharp player can win in the first summer, which is fine |
| 7 Copperbluff Quarry | 4 coasters at E 5.50, each 600 m or more, each a different type | unchanged | At E 6.00 only Hoop Parade and the inverted coaster qualified by design, so the bot could not win. Now: looping Hoop Parade and corkscrew Spindle Top on day one, wooden splinter at 1,040 points, inverted at 2,880. The 600 m keeps spikes and junior coasters out. Bot month 15 to 22 of 33 |
| 8 Twin Ponds Estate | 1,000 guests at rating 650 | unchanged | 700 came in one season. About 1,000 took the bot parks of s17 and s18 a second summer and 18 or more rides. Bot month 16 to 19 of 31 |
| 14 Sunken Garden Works | park value $60,000 | cash $52,000, loan $30,000 of $30,000 | Day one buys at most $52,000. The thrifty park then adds about $300 of value a month, so every $1,000 of start cash moves its win by about 3 months: about month 32 of 46. The bot run decides the exact cash |
| 15 Thistledown Downs | rescue: rating 650, 700 guests, 3 month ends in a row | unchanged | The 12 old rides carry about 500 guests in summer, so 500 was a first summer win with almost no action. 700 at three month ends needs a summer peak near 800: new rides from the first year's profit and old rides renewed. Month 17 to 30 of 46 |
| 16 Cinderpeak Caldera | unchanged: 5 coasters at E 6.50, 350 m, each a different type | unchanged | Floorless and superbike coasters join research, so 8 or more types can reach the goal against 5 needed. The old temple by the gate gets doors on its west and north sides, so paths can pass through it. Bot month 30 to 35 of 58 |
| 17 Halfmoon Lagoon | ride tickets $3,000 in each of 3 months in a row | unchanged | Round two measured $2,000 to $3,600 of tickets a month at about 1,000 guests; $3,500 stood at 2 of 3 months in month 50. Month 28 to 40 of 58 |
| 19 Driftwood Delta | pay off the loan with 270 guests | cash $30,000, loan $10,000 of $20,000 | Seed 2 never passed 232 to 245 after year 1, so the guest number stays near what both seeds reach. Repaying on day one leaves about 4 rides. Thrifty about month 41 of 58, bot in year 3 |

Milestones moved with the goals: s04 keeps $25,000 and $45,000; s06 repay $2,500, 150 and 200 guests; s07 one coaster at E 5.50; s08 400 and 700 guests; s14 $45,000 and $55,000; s19 repay $5,000, 150 and 220 guests. A loan milestone never asks for more than the start loan.

The busy park hint (DESIGN 17.2a) is new with this pass: the thrifty parks lost a quarter of their rating at every summer peak with one handyman per 250 guests.

Not proven: every win month in this table. The goal bot and the thrifty bot play s04, s06, s14 and s19 first.

### 32.1 Easier goals after round four (lead, 2026-12-25)

The bots played the goals above (docs/reviews/qa-campaign-2026-12-24.md, round four). Difficulty is relaxed: every park must be winnable with ready made designs and care. Where this table and the one above disagree, this one holds.

| Park | Goal now | Why |
|---|---|---|
| 3 Pinecone Hollow | 3 coasters at E 4.00, each a different type | At 4.50 the designs reach it in two types only. At 4.00 wild mouse, mine train, junior and soapbox count |
| 4 Harbor Lights Pier | park value $55,000 | The careful bot won in month 7 and 8 of 18 |
| 6 Saltmarsh Flats | pay off the loan with 200 guests | Lost on three of four runs, best 200 to 220 guests |
| 7 Copperbluff Quarry | 3 coasters at E 5.00, 500 m, each a different type | At 5.50 and 600 m only corkscrew and looping designs count |
| 16 Cinderpeak Caldera | 4 coasters at E 6.50, 350 m, each a different type | The start designs are four types |
| 19 Driftwood Delta | pay off the loan with 240 guests | Won in month 54 of 58 on one seed, lost on the other two runs |

The milestones follow: s03 one coaster at E 4.00, s06 180 guests, s07 one coaster at E 5.00.

### 32.2 Goals and land after round five (lead, 2026-12-25)

The bots played every park once more (docs/reviews/qa-campaign-2026-12-24.md, round five). Where this table and those above disagree, this one holds.

| Park | Now | Why |
|---|---|---|
| 2 Brookside Commons | sell $2,200 of ride tickets in a month | The bot's best month was $2,400 against $2,500 |
| 3 Pinecone Hollow | the park owns 52 by 31 tiles at the start, ten rows more to the south | In 52 by 21 tiles only two ready made coaster types fit. The goal stays |
| 6 Saltmarsh Flats | pay off the loan with 180 guests | At 200 one seed won, the other stopped at 180 guests |
| 9 Windmill Ridge | sell $3,200 of ride tickets in 2 months in a row | The bot's best was $3,445 against $3,500 |
| 12 Frostline Lodge | loan $15,000, pay it off with 180 guests | At $20,000 and 350 guests no run came near: best 164, 193 and 216 guests, one bankrupt |
| 19 Driftwood Delta | pay off the loan with 220 guests | At 240 one seed won in month 53 of 58, the other stopped at 233 |

The milestones follow: s06 120 and 150 guests, s12 repay $5,000 and $10,000 and 120 guests, s19 190 guests.

### 32.3 Numbers after round six (lead, 2026-12-25)

The bots replayed the parks of 32.2 with two seeds each (docs/reviews/qa-campaign-2026-12-24.md, round six). Where this table and those above disagree, this one holds.

| Park | Now | Why |
|---|---|---|
| 2 Brookside Commons | sell $2,000 of ride tickets in a month, milestone $1,200 | Won in month 5 of 19 on both seeds. $2,200 was lost on both |
| 3 Pinecone Hollow | cash $33,000 at the start (was $45,000) | At $45,000 won on day one on both seeds: three small designs cost $12,300 to $19,000. At $33,000 won in month 3 and 1. At $24,000 and less one seed gets stuck at two coasters (round eight) |
| 9 Windmill Ridge | sell $2,600 of ride tickets in 2 months in a row | Won in month 5 of 33 on both seeds. The first summer decides it, so no number wins later and still on both |
| 12 Frostline Lodge | loan $8,000, pay it off with 160 guests, milestones $3,000 and $6,000 | At $8,000 and 180 guests won in month 18 and 42 of 46. $15,000 was lost on both |
| 19 Driftwood Delta | loan $6,000, pay it off with 220 guests, milestone $3,000 | Won in month 40 and 41 of 58 |

Saltmarsh Flats stays at 180 guests: an early win (month 4) is fine, and 200 loses one seed. The most a park can borrow stays as it was.

### 32.4 Two goals after round nine (lead, 2026-12-25)

From docs/reviews/qa-campaign-2026-12-24.md, round nine, with the 80 new rides in the game. The other parks keep their numbers.

| Scenario | Now | Why |
|---|---|---|
| 16 Cinderpeak Caldera | 5 coasters at E 6.50 or more, 350 m, each of a different type (4 since 32.1, 5 before that) | In round four 5 was lost at 3, when the old walls cut off part of the island. The temple has doors since. With 4 the goal bot won in month 2 and month 1, since four types can be bought on day one. With 5 it wins in month 22 and month 25 of 58 (round ten), so 5 stays. All seven coaster types are open from the start; the fifth waits for cash |
| 17 Halfmoon Lagoon | ride tickets $2,800 in each of 3 months in a row (was $3,000) | At $3,000 one seed won in month 17 and the other never had three months in a row before the deadline. At $2,800 it is won in month 17 and month 20 (round ten) |
