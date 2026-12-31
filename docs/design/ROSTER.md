# Content roster: stats

Design document. Owner: game-designer. Cited as ROSTER n.

Every number here is a starting value for balance. It will change after soak and bot data and playtests. Money is in dollars here for reading; data files store cents.

## 1. Conventions

1.1 One row per item. The id column is the data definition id (DESIGN 1.6).

1.2 Columns used in the ride tables.

| Column | Meaning |
|---|---|
| Footprint | tiles, x by y before rotation. "Tracked" means built with the track builder. |
| Build | build cost (ECONOMY 2) |
| Run/mo | running cost per month (ECONOMY 6) |
| E / I / N | base ratings E_def, I_def, N_def (RATINGS 12). For tracked rides: the type constants instead, and a typical range. |
| Seats | riders per cycle (flat rides), or the train layout (tracked rides) |
| Cycle | typical cycle in seconds, loading and unloading included (DESIGN 9.6) |
| Cap/mo | capacity per month: 480 × seats / cycle, rounded down (DESIGN 9.6). 480 s is the motion in one month. Walk-throughs: 480 × max inside / visit. |
| Price | reference only: the suggested price (ECONOMY 4.5) of a new ride in a "Rides only" park at its base E (tracked rides: the middle of the typical E range). A real ride starts at its own suggested price (DESIGN 9.7), which is about half this in a "Both" park. |
| R0 | base reliability percent (DESIGN 9.9) |
| Wear | condition lost per cycle (DESIGN 9.9) |
| Cov | covered for rain (DESIGN 16.4): Y or N |
| Small | small riders (children, Phase 5) allowed: Y or N |
| Modes | operating modes (DESIGN 9.5) with the duration range and default where it applies |
| Brk | breakdown types allowed (DESIGN 9.10) |
| Res | research category word and tier number, for example "Coaster 2" is the Roller coasters category at tier 2. Category words: Coaster (roller coasters), Thrill, Gentle, Transport, Water, Shops (shops and stalls), Scenery (scenery and theming). "always" means always available and never a research item. |
| Ph | phase the item is built in (DESIGN 23) |

1.3 Names. Ride names are generic. Where the common name of a ride is a maker's trademark or model name, the game uses an invented name and the table says in plain words what kind of ride it is. No name here belongs to a maker or another game.

1.4 Ride categories for guest slots, awards and research: Coaster, Thrill, Gentle, Transport, Water. Go-karts are Thrill. The water coaster is a Coaster.

## 2. Coaster types

2.1 Prices and limits. Track price is per length unit of 4 m of center line (ECONOMY 2.5). Support price is per meter of height per length unit. Run/mo is a base plus an amount per car in service.

| id | Name and kind | Track $/unit | Support $/m | Car $ | Max height m | Top speed m/s | Lift m/s | Launch m/s | Run/mo | Price | R0 | Wear | Res | Ph |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| junior_coaster | Junior Coaster: small family coaster | 22 | 0.8 | 250 | 16 | 19 | 2 to 4 | none | 30 + 5/car | $5.70 | 95 | 2 | Coaster 1 | 4 |
| wooden_coaster | Wooden Coaster: timber structure, out-and-back hills | 45 | 1.5 | 500 | 60 | 37 | 3 to 5 | none | 80 + 10/car | $9.00 | 88 | 3 | Coaster 1 | 4 |
| mine_train | Mine Train Coaster: themed train through rocky terrain | 35 | 1.0 | 400 | 32 | 27 | 2 to 5 | none | 50 + 8/car | $7.30 | 92 | 2 | Coaster 1 | 4 |
| looping_coaster | Looping Coaster: steel sit-down coaster with vertical loops | 42 | 1.0 | 500 | 48 | 33 | 3 to 6 | none | 70 + 10/car | $8.60 | 90 | 3 | Coaster 1 | 2 |
| corkscrew_coaster | Corkscrew Coaster: steel sit-down coaster built around corkscrews | 42 | 1.0 | 500 | 40 | 30 | 3 to 6 | none | 70 + 10/car | $8.60 | 90 | 3 | Coaster 2 | 4 |
| inverted_coaster | Inverted Coaster: cars hang below the rail, feet free | 55 | 1.3 | 650 | 50 | 33 | 3 to 6 | none | 90 + 12/car | $10.00 | 88 | 3 | Coaster 3 | 4 |
| suspended_coaster | Swinging Suspended Coaster: cars hang below the rail and swing out in turns | 50 | 1.3 | 550 | 36 | 28 | 3 to 5 | none | 80 + 10/car | $8.60 | 89 | 3 | Coaster 2 | 4 |
| flying_coaster | Flying Coaster: riders lie face down under the rail | 65 | 1.3 | 800 | 48 | 33 | 3 to 6 | none | 110 + 15/car | $10.70 | 85 | 4 | Coaster 4 | 4 |
| standup_coaster | Stand-up Coaster: riders stand in the cars | 52 | 1.0 | 600 | 44 | 31 | 3 to 6 | none | 90 + 12/car | $9.30 | 87 | 3 | Coaster 3 | 4 |
| hyper_coaster | Hyper Coaster: tall, built for airtime, no inversions | 55 | 1.2 | 700 | 100 | 47 | 4 to 8 | none | 110 + 12/car | $11.40 | 88 | 3 | Coaster 3 | 4 |
| launched_coaster | Launched Coaster: fired from a launch section, may climb a vertical top hat | 70 | 1.2 | 800 | 120 | 51 | 3 to 6 | 10 to 45 | 140 + 15/car | $11.40 | 84 | 4 | Coaster 3 | 4 |
| vertical_drop_coaster | Vertical Drop Coaster: wide floorless cars held over a vertical drop | 62 | 1.2 | 1,200 | 80 | 42 | 3 to 6 | none | 120 + 20/car | $10.70 | 86 | 3 | Coaster 4 | 4 |
| wild_mouse | Wild Mouse: single cars, tight flat hairpin turns | 30 | 0.8 | 450 | 20 | 21 | 2 to 4 | none | 50 + 8/car | $7.60 | 90 | 3 | Coaster 2 | 4 |
| spinning_coaster | Spinning Coaster: single round cars that spin freely | 36 | 0.8 | 600 | 20 | 21 | 2 to 4 | none | 60 + 10/car | $7.80 | 89 | 3 | Coaster 2 | 4 |
| bobsled_coaster | Bobsled Coaster: cars run free in a half pipe trough | 40 | 1.0 | 300 | 32 | 27 | 3 to 5 | none | 60 + 8/car | $7.30 | 91 | 3 | Coaster 2 | 4 |
| outrider_coaster | Outrider Coaster: seats hang on both sides of the rail with nothing above or below; common name is a maker's model name | 65 | 1.2 | 800 | 70 | 39 | 3 to 6 | none | 120 + 15/car | $10.70 | 86 | 3 | Coaster 4 | 4 |
| hybrid_coaster | Hybrid Coaster: steel rail on a timber structure, steep and twisting | 60 | 1.5 | 700 | 70 | 39 | 3 to 6 | none | 110 + 12/car | $11.40 | 87 | 3 | Coaster 3 | 4 |
| water_coaster | Water Coaster: boats that run as a coaster and float through water sections | 42 | 1.0 | 900 | 30 | 26 | 2 to 5 | none | 80 + 12/car | $7.80 | 89 | 3 | Coaster 2 | 4 |

Top speed is the speed at which the test fails. Each is the speed of a free drop from the type's height limit plus 5 percent, rounded, so any layout within the height limit passes; launches are limited by the launch speed column.

Clearance (DESIGN 5.8): sit-down and water types need 3 m above the rail and 1 m below; stand-up 3.5 m above; inverted, suspended and flying need 1 m above and 4 m below; the outrider needs 3 m above and 1 m below plus 1 m to each side inside the tile.

2.2 Rating constants (RATINGS 7) and typical results for a reasonable layout. The constants match data/coasters/ since the December 2026 calibration (2026-12-23), which raised the add terms of ten types so that a tall coaster that fits a normal park does not rate below a corkscrew coaster (RATINGS 7 gives each reason). The typical columns are the design's aims and are checked against the designs in data/designs/.

| id | a_E | b_E | a_I | b_I | a_N | b_N | Typical E | Typical I | Typical N |
|---|---|---|---|---|---|---|---|---|---|
| junior_coaster | 1.00 | 0.2 | 0.90 | 0.0 | 0.80 | 0.0 | 3.0 to 4.2 | 2.5 to 3.8 | 1.0 to 1.8 |
| wooden_coaster | 1.05 | 0.3 | 1.00 | 0.4 | 1.00 | 0.2 | 5.0 to 7.0 | 5.0 to 7.0 | 2.5 to 3.5 |
| mine_train | 1.00 | 0.3 | 0.90 | 0.0 | 0.90 | 0.0 | 4.0 to 5.5 | 3.5 to 5.0 | 1.8 to 2.8 |
| looping_coaster | 1.00 | 0.0 | 1.00 | 0.0 | 1.00 | 0.0 | 5.0 to 6.5 | 5.5 to 7.0 | 3.0 to 4.5 |
| corkscrew_coaster | 1.00 | 0.1 | 1.00 | 0.1 | 1.05 | 0.0 | 5.0 to 6.5 | 5.5 to 7.0 | 3.2 to 4.8 |
| inverted_coaster | 1.05 | 0.3 | 1.00 | 0.3 | 1.00 | 0.2 | 6.0 to 7.5 | 6.0 to 7.5 | 3.5 to 5.0 |
| suspended_coaster | 1.00 | 1.2 | 0.85 | 0.0 | 1.00 | 0.1 | 5.0 to 6.5 | 4.5 to 6.0 | 3.0 to 4.0 |
| flying_coaster | 1.05 | 1.2 | 1.00 | 1.1 | 1.00 | 0.5 | 6.5 to 8.0 | 6.5 to 8.0 | 4.0 to 5.5 |
| standup_coaster | 1.00 | 0.2 | 1.00 | 0.5 | 1.05 | 0.4 | 5.5 to 7.0 | 6.5 to 8.0 | 4.0 to 5.5 |
| hyper_coaster | 1.00 | 2.4 | 1.00 | 0.6 | 0.90 | 0.0 | 7.0 to 8.5 | 6.0 to 7.5 | 3.0 to 4.0 |
| launched_coaster | 1.00 | 2.0 | 1.00 | 1.0 | 1.00 | 0.2 | 7.0 to 8.5 | 7.0 to 8.5 | 3.5 to 5.0 |
| vertical_drop_coaster | 1.00 | 1.5 | 1.00 | 0.8 | 0.95 | 0.0 | 6.5 to 8.0 | 6.5 to 8.0 | 3.0 to 4.5 |
| wild_mouse | 1.10 | 1.0 | 1.00 | 0.6 | 1.00 | 0.5 | 4.5 to 5.5 | 4.5 to 6.0 | 3.0 to 4.0 |
| spinning_coaster | 1.00 | 1.5 | 0.95 | 0.9 | 1.00 | 2.4 | 4.5 to 5.8 | 4.0 to 5.5 | 4.5 to 6.0 |
| bobsled_coaster | 1.05 | 0.4 | 1.00 | 0.2 | 1.00 | 0.3 | 4.0 to 5.5 | 4.0 to 5.5 | 2.5 to 3.5 |
| outrider_coaster | 1.05 | 1.6 | 1.00 | 0.8 | 1.00 | 0.3 | 6.5 to 8.0 | 6.0 to 7.5 | 3.5 to 5.0 |
| hybrid_coaster | 1.10 | 1.7 | 1.00 | 1.1 | 1.00 | 0.1 | 7.0 to 8.5 | 6.5 to 8.0 | 3.5 to 4.5 |
| water_coaster | 1.00 | 0.7 | 0.85 | 0.0 | 0.85 | 0.0 | 4.5 to 5.8 | 3.5 to 5.0 | 2.0 to 3.0 |

The swinging suspended coaster measures lateral g in the rider's frame with the swinging cars, so its g_lat stays low in turns. The swing itself counts as g_lat (RATINGS 2).

2.3 Allowed pieces. Y: allowed and comes with the type. C: the type's signature family, comes with the type. R: allowed once that track feature is researched (DESIGN 15.3). A dash: not allowed. Bank column lists the allowed bank levels (DESIGN 10.1). Columns: Str straight, Gen gentle, Stp steep, Ver vertical, Ti tight curve, Sm small curve, Me medium curve, La large curve, SB S-bend, Hx helix, Lp vertical loop, Ck corkscrew, IR inline roll, HL half loop, Ch chain lift, Ln launch, Br brakes, BB block brakes, St station, Ph on-ride photo, Wa water section.

| id | Str | Gen | Stp | Ver | Ti | Sm | Me | La | Bank | SB | Hx | Lp | Ck | IR | HL | Ch | Ln | Br | BB | St | Ph | Wa |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| junior_coaster | Y | Y | - | - | - | Y | Y | - | 0, 1 | Y | R | - | - | - | - | Y | - | Y | R | Y | R | - |
| wooden_coaster | Y | Y | Y | - | - | Y | Y | Y | 0, 1, 2 | Y | R | - | - | - | - | Y | - | Y | R | Y | R | - |
| mine_train | Y | Y | Y | - | - | Y | Y | Y | 0, 1 | Y | R | - | - | - | - | Y | - | Y | R | Y | R | - |
| looping_coaster | Y | Y | Y | - | - | Y | Y | Y | 0, 1, 2 | Y | R | C | - | R | R | Y | - | Y | R | Y | R | - |
| corkscrew_coaster | Y | Y | Y | - | - | Y | Y | Y | 0, 1, 2 | Y | R | R | C | - | - | Y | - | Y | R | Y | R | - |
| inverted_coaster | Y | Y | Y | - | - | Y | Y | Y | 0, 1, 2 | Y | R | R | R | R | R | Y | - | Y | R | Y | R | - |
| suspended_coaster | Y | Y | Y | - | - | Y | Y | Y | 0 | Y | R | - | - | - | - | Y | - | Y | R | Y | R | - |
| flying_coaster | Y | Y | Y | - | - | - | Y | Y | 0, 1, 2 | Y | R | - | R | C | R | Y | - | Y | R | Y | R | - |
| standup_coaster | Y | Y | Y | - | - | Y | Y | Y | 0, 1, 2 | Y | R | C | R | R | R | Y | - | Y | R | Y | R | - |
| hyper_coaster | Y | Y | Y | - | - | - | Y | Y | 0, 1, 2 | Y | R | - | - | - | - | Y | - | Y | R | Y | R | - |
| launched_coaster | Y | Y | Y | R | - | Y | Y | Y | 0, 1, 2 | Y | R | R | - | R | R | Y | C | Y | R | Y | R | - |
| vertical_drop_coaster | Y | Y | Y | C | - | - | Y | Y | 0, 1, 2 | Y | R | - | - | R | R | Y | - | Y | C | Y | R | - |
| wild_mouse | Y | Y | Y | - | C | Y | - | - | 0 | - | - | - | - | - | - | Y | - | Y | C | Y | R | - |
| spinning_coaster | Y | Y | Y | - | C | Y | Y | - | 0, 1 | Y | R | - | - | - | - | Y | - | Y | C | Y | R | - |
| bobsled_coaster | Y | Y | - | - | - | Y | Y | Y | 1, 2 (set by the trough) | Y | R | - | - | - | - | Y | - | Y | R | Y | R | - |
| outrider_coaster | Y | Y | Y | - | - | - | Y | Y | 0, 1, 2 | Y | R | R | R | C | R | Y | - | Y | R | Y | R | - |
| hybrid_coaster | Y | Y | Y | R | - | Y | Y | Y | 0, 1, 2 | Y | R | - | - | C | R | Y | - | Y | R | Y | R | - |
| water_coaster | Y | Y | Y | - | - | Y | Y | Y | 0, 1 | Y | R | - | - | - | - | Y | - | Y | R | Y | R | C |

Long slopes. Every slope change also comes long: twice the tiles and twice the rise, so its bend is half as sharp ("long_slope"). The tallest types also get extra long slope changes into a climb and out of a drop at four times the tiles and rise ("xlong_slope"). Long slopes come with every type that has steep slopes: wooden, looping, corkscrew, inverted, suspended, flying, stand-up, hyper, launched, vertical drop, outrider and hybrid. Extra long slopes come with the hyper, launched, vertical drop, outrider and hybrid coasters. Neither needs research.

2.4 Trains.

| id | Cars per train | Riders per car (layout) | Max trains | Default cars x trains |
|---|---|---|---|---|
| junior_coaster | 2 to 6 | 2 (1 row of 2) | 3 | 4 x 1 |
| wooden_coaster | 3 to 7 | 4 (2 rows of 2) | 3 | 6 x 1 |
| mine_train | 3 to 8 | 4 (2 rows of 2) | 4 | 6 x 1 |
| looping_coaster | 3 to 8 | 4 (2 rows of 2) | 3 | 6 x 1 |
| corkscrew_coaster | 3 to 7 | 4 (2 rows of 2) | 3 | 6 x 1 |
| inverted_coaster | 4 to 8 | 4 (1 row of 4) | 3 | 7 x 1 |
| suspended_coaster | 3 to 8 | 4 (2 rows of 2) | 3 | 6 x 1 |
| flying_coaster | 4 to 8 | 4 (1 row of 4) | 3 | 6 x 1 |
| standup_coaster | 4 to 8 | 4 (1 row of 4) | 3 | 6 x 1 |
| hyper_coaster | 4 to 9 | 4 (2 rows of 2) | 3 | 7 x 1 |
| launched_coaster | 3 to 7 | 4 (2 rows of 2) | 2 | 5 x 1 |
| vertical_drop_coaster | 2 to 4 | 8 (1 row of 8) | 3 | 3 x 1 |
| wild_mouse | 1 | 4 (2 rows of 2) | 10 | 1 x 4 |
| spinning_coaster | 1 | 4 (ring of 4) | 10 | 1 x 4 |
| bobsled_coaster | 2 to 6 | 2 (2 in a row) | 4 | 5 x 1 |
| outrider_coaster | 4 to 8 | 4 (2 on each side) | 3 | 7 x 1 |
| hybrid_coaster | 3 to 8 | 4 (2 rows of 2) | 3 | 6 x 1 |
| water_coaster | 1 to 3 | 6 (3 rows of 2) | 6 | 2 x 1 |

Max trains is also limited by blocks (DESIGN 10.6). Every default runs 1 train except the wild mouse and the spinning coaster, whose block brakes come with the type (2.3).

A coaster's capacity per month depends on its layout and trains. Rough guide for the slot rule (DESIGN 7.4): one train of 24 seats with a 100 s cycle carries 115 riders a month (57 slots); three such trains, dispatched every 35 s, carry about 329 (164 slots).

2.5 Other coaster definition fields. Every coaster type: category Coaster; covered N (unless built 80% underground or under roofs); small riders Y only for the junior coaster, mine train, wild mouse, spinning coaster, bobsled and water coaster; modes Circuit (laps 1 to 3), plus Shuttle for the launched coaster and Launch circuit for the launched coaster; breakdowns B1, B2, B3, B4 (if a chain lift is built), B7, plus B5 for the launched coaster and B8 for the water coaster.

2.6 Other tracked rides: limits. The nine tracked rides that are not coasters use the coaster cost rule (DESIGN 10.7) and builder rules (DESIGN 10.2) with these fields. Track price and vehicle prices are in each ride's own row (sections 3 to 6). Bank levels: 0 only for all nine. They use spacing, not blocks (DESIGN 10.6), and never crash.

| id | Support $/m | Max height m | Top speed m/s (test fails above) | Lift or drive | Clearance | Vehicles | Families (DESIGN 10.1) |
|---|---|---|---|---|---|---|---|
| go_karts | 0.5 | 6 | 9 | karts drive at up to 8 m/s, slower in curves | 2.5 m above, 0.5 m below | 4 to 12 karts of 1 | straight, gentle, tight, small and medium curves, station with start line |
| car_ride | 0.5 | 6 | 5 | powered, set 2 to 4 m/s | 2.5 m above, 0.5 m below | 2 to 12 cars of 2 | straight, gentle, tight and small curves, station |
| story_ride | 0.6 | 8 | 5 | powered, set 2 to 4 m/s | 4 m above (show building), 0.5 m below | 2 to 12 cars of 4 | straight, gentle, tight and small curves, station |
| mini_railway | 0.6 | 12 | 7 | powered, set 2 to 6 m/s | 3 m above, 0.5 m below | 1 or 2 trains, each a locomotive and 2 to 6 carriages of 6 | straight, gentle, small, medium and large curves, 1 to 4 stations |
| monorail | 1.0 | 24 | 11 | powered, set 3 to 10 m/s | 1 m above, 3 m below the beam | 1 to 3 trains of 2 to 6 cars of 8 | straight, gentle, small, medium and large curves, 1 to 4 stations |
| chairlift | 1.2 | 40 | 4 | cable, set 2 to 3 m/s on the line, 1 m/s through stations; it never stops and has no dwell | 1 m above, 4 m below the cable | chairs of 2 every 12 m of the loop (the data's spacing of 9.5 m is the gap from chair to chair, and the chair's own 2.5 m comes on top) | straight, gentle and steep slopes, exactly 2 end stations |
| log_flume | 0.8 | 16 | 19 | current 2.5 to 3.5 m/s; lift 2 to 3 m/s | 2 m above, 0.5 m below | 2 to 8 boats of 4 | channel straight, gentle, steep drop (down only), small and medium curves, lift, station |
| river_rapids | 0.8 | 10 | 15 | current 2.5 to 3.5 m/s; lift 2 to 3 m/s | 2 m above, 0.5 m below | 2 to 10 rafts of 8 | channel straight, gentle, small and medium curves, lift, station |
| splash_boats | 1.0 | 24 | 23 | current 2.5 to 3.5 m/s; lift 2 to 4 m/s | 3 m above, 0.5 m below | 1 to 4 boats of 16 | channel straight, gentle, steep drop (down only), small and medium curves, lift, splash pool, station |

Capacity per month for these rides (rough, at default settings): go-karts about 53, car ride about 67, story ride about 93, miniature railway about 120, monorail about 150, chairlift about 200, log flume about 93, river rapids about 160, splash boats about 120. Covered: the story ride only. Small riders: all except go-karts. The top speeds are set so a layout within the height limit passes: each is the speed of a free drop from the height limit plus 5 percent, rounded (a drop from 16 m reaches 17.7 m/s, so 19; from 24 m, 21.7 m/s, so 23).

## 3. Thrill rides

| id | Name and kind | Footprint | Build | Run/mo | E / I / N | Seats | Cycle | Cap/mo | Price | R0 | Wear | Cov | Small | Modes | Brk | Res | Ph |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| rocket_tower | Rocket Tower: drop tower that fires riders up a 60 m tower, then drops and bounces | 3x3 | $14,000 | $120 | 5.20 / 7.60 / 3.20 | 12 | 75 | 76 | $7.90 | 86 | 3 | N | N | Timed 20 to 40 s, 30 | B1 B2 B6 | Thrill 3 | 4 |
| freefall_tower | Free Fall Tower: drop tower that climbs slowly to 60 m, waits, then falls | 3x3 | $16,000 | $130 | 5.60 / 7.20 / 2.80 | 16 | 110 | 69 | $8.40 | 87 | 3 | N | N | Timed 60 to 120 s, 80 | B1 B2 B6 | Thrill 3 | 4 |
| swinging_ship | Swinging Ship: a boat that swings like a pendulum | 7x3 | $6,500 | $50 | 4.00 / 4.60 / 3.60 | 32 | 120 | 128 | $6.20 | 93 | 2 | N | Y | Power, 60 to 150 s, 90 | B1 B2 B6 | Thrill 1 | 2 |
| looping_ship | Looping Ship: a boat that swings all the way over the top | 5x3 | $9,500 | $80 | 4.80 / 6.80 / 5.60 | 20 | 110 | 87 | $7.30 | 89 | 3 | N | N | Power, 60 to 120 s, 80 | B1 B2 B6 | Thrill 2 | 4 |
| great_pendulum | Great Pendulum: giant swinging arm with a round spinning gondola at its end; common name is a maker's model name | 6x6 | $22,000 | $160 | 6.00 / 7.40 / 6.20 | 40 | 150 | 128 | $9.00 | 85 | 4 | N | N | Power, 90 to 180 s, 120 | B1 B2 B6 | Thrill 4 | 4 |
| flip_gondola | Flip Gondola: a row of seats held between two arms that flips riders head over heels; common name is a maker's model name | 4x4 | $15,000 | $120 | 5.40 / 7.00 / 6.80 | 30 | 140 | 102 | $8.10 | 86 | 4 | N | N | Power, 60 to 120 s, 90 | B1 B2 B6 | Thrill 3 | 4 |
| rising_ring | Rising Ring: a wheel of gondolas that spins and tilts up toward vertical; common name is a maker's model name | 5x5 | $11,000 | $90 | 4.60 / 5.80 / 5.40 | 40 | 130 | 147 | $7.00 | 90 | 3 | N | N | Power, 60 to 150 s, 90 | B1 B2 B6 | Thrill 2 | 4 |
| twisting_arm | Twisting Arm: a long arm with a seat pod at each end, turning over and over | 5x3 | $12,000 | $100 | 5.00 / 6.60 / 6.50 | 16 | 120 | 64 | $7.60 | 88 | 3 | N | N | Power, 60 to 120 s, 80 | B1 B2 B6 | Thrill 3 | 4 |
| swing_tower | Swing Tower: chair swings on chains around a central tower | 4x4 | $8,000 | $60 | 3.80 / 3.60 / 2.60 | 32 | 110 | 139 | $5.90 | 92 | 2 | N | Y | Power, 60 to 150 s, 90 | B1 B2 B6 | Thrill 1 | 4 |
| spin_drum | Spin Drum: a drum spins, riders are held to the wall and the floor drops away; common name is a maker's model name | 3x3 | $7,000 | $55 | 3.60 / 5.20 / 6.00 | 24 | 120 | 96 | $5.70 | 91 | 2 | Y | N | Timed 60 to 120 s, 80 | B2 B6 | Thrill 2 | 4 |
| go_karts | Go-Karts: small powered karts race on a track | Tracked | $18 per unit; kart $350 | 40 + 4/kart | a_E 1.00, b_E 1.4; a_I 1.00, b_I 0.8; a_N 1.00, b_N 0.2; no dull check; typical 2.5 to 3.5 / 2.0 to 3.0 / 0.5 to 1.5 (measured 2.89 / 2.47 / 1.19 on the test layout, 2026-12-23) | 4 to 12 karts of 1 | race | about 53 | $5.50 | 92 | 2 | N | N | Race, laps 1 to 8, 3 | B2 B3 | Thrill 2 | 4 |
| motion_simulator | Motion Simulator: a closed cabin on moving legs that plays a film | 2x2 | $5,500 | $70 | 3.40 / 3.80 / 3.00 | 8 | 90 | 42 | $5.40 | 88 | 3 | Y | N | Timed 60 s fixed | B1 B2 B6 | Thrill 2 | 4 |

Go-karts use the families straight, gentle, tight, small and medium curves, station (DESIGN 10.9). Kart speed 8 m/s on straights.

Small riders on thrill rides (written down 2026-12-24). The swinging ship and the swing tower take small riders: they are the two mild thrill rides (intensity 4.60 and 3.60), the kind a family rides together, and a child still rides only when the ride is within its own limits (DESIGN 7.18). Every other thrill ride is N. Their files say "small_riders": true outright, as the others say false.

## 4. Gentle rides and attractions

| id | Name and kind | Footprint | Build | Run/mo | E / I / N | Seats | Cycle | Cap/mo | Price | R0 | Wear | Cov | Small | Modes | Brk | Res | Ph |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| carousel | Carousel | 3x3 | $4,500 | $30 | 1.60 / 0.40 / 0.20 | 30 | 100 | 144 | $2.90 | 97 | 2 | N | Y | Timed 40 to 120 s, 60 | B2 B6 | Gentle 1 | 2 |
| big_wheel | Big Wheel: a tall Ferris wheel with gondolas | 5x2 | $6,000 | $40 | 2.20 / 0.60 / 0.30 | 48 | 180 | 128 | $3.70 | 96 | 2 | N | Y | Timed 120 to 300 s, 150 | B2 B6 | Gentle 1 | 4 |
| observation_tower | Observation Tower: a ring cabin rises around a tall tower and turns slowly | 3x3 | $9,000 | $60 | 2.60 / 0.80 / 0.40 | 30 | 150 | 96 | $4.30 | 94 | 2 | N | Y | Timed 90 to 180 s, 120 | B2 B6 | Gentle 2 | 4 |
| spinning_cups | Spinning Cups: riders spin their own cup on a turning floor | 3x3 | $4,000 | $30 | 2.00 / 2.40 / 3.20 | 24 | 100 | 115 | $3.40 | 95 | 2 | N | Y | Power, 40 to 120 s, 60 | B2 B6 | Gentle 1 | 2 |
| bumper_cars | Bumper Cars: electric cars that bump on a floor under a roof | 4x4 | $5,000 | $40 | 2.40 / 1.80 / 0.80 | 20 | 120 | 80 | $4.00 | 93 | 2 | Y | Y | Timed 60 to 180 s, 90 | B2 B6 | Gentle 1 | 4 |
| car_ride | Vintage Car Ride: small old-style cars on a guide track | Tracked | $20 per unit; car $300 | 30 + 4/car | a_E 1.00, b_E 0.8; a_I 0.60, b_I 0.0; a_N 0.50, b_N 0.0; no dull check; typical 1.8 to 2.6 / 0.6 to 1.0 / 0.2 to 0.5 | cars of 2, up to 12 | circuit | about 67 | $3.70 | 95 | 2 | N | Y | Circuit | B2 B3 | Gentle 1 | 4 |
| story_ride | Story Ride: a tracked dark ride through scenes inside a show building | Tracked | $40 per unit (building included); car $500 | 40 + 5/car | a_E 1.00, b_E 1.4; a_I 0.60, b_I 0.0; a_N 0.50, b_N 0.0; no dull check; B_cap 2.0; scenery inside counts double; typical 3.0 to 4.5 / 0.8 to 1.5 / 0.3 to 0.8 | cars of 4, up to 12 | circuit | about 93 | $5.90 | 93 | 2 | Y | Y | Circuit | B2 B3 | Gentle 2 | 4 |
| haunted_house | Haunted House: a walk-through house with friendly spooks and surprises, nothing gory | 3x3 | $6,000 | $45 | 2.80 / 2.00 / 0.60 | 20 inside | 90 visit | 106 | $4.50 | 96 | 1 | Y | Y | Walk-through | B2 | Gentle 2 | 4 |
| fun_house | Fun House: walk-through with moving floors, mirrors and a slide | 3x3 | $4,500 | $35 | 2.20 / 1.40 / 1.00 | 20 inside | 90 visit | 106 | $3.70 | 95 | 2 | Y | Y | Walk-through | B2 | Gentle 1 | 4 |
| hedge_maze | Hedge Maze, three sizes; the layout is generated from the park seed and the ride id | 5x5 / 7x7 / 9x9 | $2,500 / $4,500 / $7,000 | $10 / $15 / $20 | 1.80 / 0.40 / 0.10; 2.20 / 0.40 / 0.10; 2.60 / 0.40 / 0.10 | 20 / 40 / 60 inside | 60 / 120 / 180 visit | 160 | $3.20 / $3.70 / $4.30 | 99 | 1 | N | Y | Walk-through | B2 | Gentle 1 | 4 |
| mini_golf | Mini Golf, two sizes | 4x4 / 6x6 | $3,000 / $5,000 | $20 / $30 | 1.90 / 0.30 / 0.10; 2.40 / 0.30 / 0.10 | 12 / 24 inside | 180 / 300 visit | 32 / 38 | $3.30 / $4.00 | 98 | 1 | N | Y | Walk-through | B2 | Gentle 1 | 4 |
| spiral_slide | Spiral Slide: a tower with a slide wrapped around it, riders sit on mats | 2x2 | $2,500 | $20 | 1.50 / 1.20 / 0.60 | 8 inside | 60 visit | 64 | $2.70 | 98 | 1 | N | Y | Walk-through | B2 | Gentle 1 | 4 |
| cinema_3d | 3D Cinema | 3x3 | $7,000 | $50 | 2.40 / 1.00 / 1.20 | 40 | 150 | 128 | $4.00 | 96 | 1 | Y | Y | Show, interval 150 to 300 s, 150 | B2 B6 | Gentle 2 | 4 |
| circus_tent | Circus Show Tent: acrobats and clowns under a big top | 4x4 | $6,500 | $55 | 2.00 / 0.50 / 0.10 | 60 | 240 | 120 | $3.40 | 97 | 1 | Y | Y | Show, interval 240 to 480 s, 240 | B2 | Gentle 2 | 4 |

Car ride and story ride families: straight, gentle, tight and small curves, station. Speed 2 to 4 m/s set per ride.

## 5. Transport rides

All three are tracked, category Transport, no dull check, small riders Y, breakdowns B2 B3 (and B4 for the chairlift), mode Transport.

| id | Name and kind | Track $/unit | Vehicles | Run/mo | Rating constants (a_E, b_E; a_I, b_I; a_N, b_N) | Typical E / I / N | Stations | Speed | Price | R0 | Wear | Res | Ph |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| mini_railway | Miniature Railway: small steam-style train | 20 | locomotive $1,200 plus 2 to 6 carriages of 6 riders at $500 | 40 + 10/carriage | 1.00, 0.6; 0.50, 0.0; 0.40, 0.0 | 2.0 to 3.0 / 0.5 to 1.0 / 0.2 to 0.5 | 1 to 4 | up to 6 m/s | $4.10 | 95 | 2 | Transport 1 | 3 |
| monorail | Monorail: cars on a single raised beam | 35 | 2 to 6 cars of 8 riders at $900 | 60 + 10/car | 1.00, 0.5; 0.50, 0.0; 0.40, 0.0 | 2.0 to 3.0 / 0.5 to 1.0 / 0.2 to 0.5 | 1 to 4 | up to 10 m/s | $4.10 | 94 | 2 | Transport 2 | 3 |
| chairlift | Chairlift: two-seat chairs on a moving cable between two stations | 30 (towers and cable) | chairs of 2 every 12 m at $150 | 40 + 1/chair | 1.00, 0.7; 0.50, 0.1; 0.30, 0.0 | 2.2 to 3.2 / 0.4 to 0.8 / 0.1 to 0.4 | exactly 2 | 2 to 3 m/s | $4.40 | 94 | 2 | Transport 2 | 3 |

Families: railway and monorail use straight, gentle, small, medium and large curves, station; the chairlift uses straight, gentle, steep and two end stations (DESIGN 10.9). Monorail clearance: 3 m free below the beam.

## 6. Water rides

| id | Name and kind | Footprint | Build | Run/mo | E / I / N | Seats | Cycle | Cap/mo | Price | R0 | Wear | Cov | Small | Modes | Brk | Res | Ph |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| log_flume | Log Flume: log boats float along a channel, climb a lift and slide down drops | Tracked | $35 per unit; boat $600 | 50 + 6/boat | a_E 1.00, b_E 0.8; a_I 0.90, b_I 0.0; a_N 0.80, b_N 0.0; typical 3.5 to 5.0 / 2.5 to 4.0 / 1.0 to 2.0 | boats of 4, up to 8 | circuit | about 93 | $6.60 | 92 | 2 | N | Y | Circuit | B2 B4 B8 | Water 1 | 4 |
| river_rapids | River Rapids: round rafts float down a wide, rough channel | Tracked | $40 per unit; raft $700 | 60 + 6/raft | a_E 1.00, b_E 1.0; a_I 0.80, b_I 1.0; a_N 0.90, b_N 1.1 (the rough water is in the add terms, RATINGS 12); typical 3.0 to 4.0 / 2.5 to 3.5 / 2.0 to 3.0 (the 10 m height limit holds it under 4.0: 3.68 on the test layout, 2026-12-23) | rafts of 8, up to 10 | circuit | about 160 | $6.90 | 91 | 2 | N | Y | Circuit | B2 B4 B8 | Water 2 | 4 |
| splash_boats | Splash Boats: big boats climb a lift and plunge into a splash pool | Tracked | $45 per unit; boat $1,500 | 70 + 10/boat | a_E 1.00, b_E 0.9; a_I 0.90, b_I 0.0; a_N 0.80, b_N 0.0; typical 4.0 to 5.2 / 3.0 to 4.0 / 1.2 to 2.0 | boats of 16, up to 4 | circuit | about 120 | $7.00 | 91 | 2 | N | Y | Circuit | B2 B4 B8 | Water 2 | 4 |
| rowing_boats | Rowing Boats: hire a rowing boat on a lake | Dock 2x1 on a water body of 24 tiles or more | dock $1,500; boat $200 | 20 + 2/boat | 1.60 / 0.30 / 0.30 | boats of 2, 4 to 16 (default 8) | hire 120 + 30 | 51 at 8 boats | $2.90 | 98 | 1 | N | Y | Boat hire, 60 to 300 s, 120 | B2 | Water 1 | 4 |
| swan_boats | Swan Pedal Boats: pedal boats shaped like swans | Dock 2x1 on a water body of 24 tiles or more | dock $1,500; boat $300 | 20 + 2/boat | 1.80 / 0.30 / 0.20 | boats of 2, 4 to 16 (default 8) | hire 120 + 30 | 51 at 8 boats | $3.20 | 98 | 1 | N | Y | Boat hire, 60 to 300 s, 120 | B2 | Water 1 | 4 |
| bumper_boats | Bumper Boats: round motor boats that bump in their own pool | 5x5 | $6,000 | $50 | 2.20 / 1.60 / 0.80 | 10 | 120 | 40 | $3.70 | 94 | 2 | N | Y | Timed 60 to 180 s, 90 | B2 B6 B8 | Water 2 | 4 |

Flume, rapids and splash boat families: channel straight, gentle, steep drop (flume and splash boats only), small and medium curves, lift, station; splash boats add a splash pool piece (DESIGN 10.9).

## 7. Food and drink stalls

Every stall: footprint 1x1, category stall, serves one guest every 2 s (data "serve_s": 2, "places": 1; 4 s until 2026-12-24, when two food and two drink stalls could not feed 250 guests), breakdowns none. The restroom, first aid room and cash machine keep their own times (DESIGN 11.6). Need effects are applied when the guest finishes the item (DESIGN 7.5). Negative numbers lower the need. Kind: F is food (ledger L12), D is drink (L13). Weather group: Cold, Hot or Neutral (DESIGN 16.5). Containers become litter (DESIGN 7.13). Base price is the item's fair price at weather weight 1.0 (ECONOMY 4.4); a new stall starts at its suggested price, 90% of the fair price that day (ECONOMY 4.5). Item prices are the same in every admission mode.

| id | Stall | Build | Run/mo | Item | Kind | Stock cost | Base price | Hunger | Thirst | Restroom | Energy | Happiness | Salty | Weather | Container | Res | Ph |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| burger_stall | Burgers | $1,200 | $25 | Burger | F | $2.20 | $7.00 | −550 | +80 | 0 | 0 | 0 | N | Neutral | wrapper | Shops 1 | 2 |
| pizza_stall | Pizza | $1,300 | $25 | Pizza slice | F | $1.80 | $6.00 | −450 | +60 | 0 | 0 | 0 | N | Neutral | box | Shops 1 | 4 |
| hotdog_stall | Hot Dogs | $1,000 | $20 | Hot dog | F | $1.60 | $5.60 | −400 | +120 | 0 | 0 | 0 | Y | Neutral | wrapper | Shops 1 | 4 |
| fries_stall | Fries | $1,000 | $20 | Fries | F | $1.00 | $4.40 | −300 | +220 | 0 | 0 | 0 | Y | Neutral | box | Shops 1 | 2 |
| chicken_stall | Fried Chicken | $1,500 | $30 | Chicken box | F | $2.80 | $8.00 | −600 | +150 | 0 | 0 | 0 | Y | Neutral | box | Shops 2 | 4 |
| noodle_stall | Noodles | $1,400 | $25 | Noodle bowl | F | $2.00 | $6.80 | −500 | +120 | 0 | 0 | 0 | Y | Neutral | bowl | Shops 2 | 4 |
| taco_stall | Tacos | $1,300 | $25 | Tacos | F | $2.00 | $6.40 | −450 | +100 | 0 | 0 | 0 | N | Neutral | wrapper | Shops 2 | 4 |
| popcorn_stall | Popcorn | $800 | $15 | Popcorn | F | $0.80 | $4.00 | −200 | +200 | 0 | 0 | 0 | Y | Neutral | bag | Shops 1 | 4 |
| cotton_candy_stall | Cotton Candy | $800 | $15 | Cotton candy | F | $0.60 | $3.60 | −120 | +60 | 0 | 0 | +10 | N | Neutral | stick | Shops 1 | 4 |
| ice_cream_stall | Ice Cream | $1,000 | $25 | Ice cream cone | F | $1.00 | $4.00 | −150 | −150 | 0 | 0 | 0 | N | Cold | none | Shops 1 | 4 |
| donut_stall | Donuts | $900 | $15 | Donut | F | $0.80 | $3.60 | −250 | +40 | 0 | 0 | 0 | N | Neutral | bag | Shops 1 | 4 |
| pretzel_stall | Pretzels | $900 | $15 | Pretzel | F | $1.00 | $4.00 | −300 | +200 | 0 | 0 | 0 | Y | Neutral | wrapper | Shops 2 | 4 |
| candy_apple_stall | Candy Apples | $800 | $15 | Candy apple | F | $1.00 | $4.40 | −180 | −40 | 0 | 0 | 0 | N | Neutral | stick | Shops 2 | 4 |
| soft_drink_stall | Soft Drinks | $900 | $20 | Soft drink | D | $0.60 | $3.60 | 0 | −550 | +200 | 0 | 0 | N | Cold | cup | Shops 1 | 2 |
| lemonade_stall | Lemonade | $900 | $20 | Lemonade | D | $0.80 | $4.40 | 0 | −600 | +200 | 0 | 0 | N | Cold | cup | Shops 1 | 4 |
| coffee_stall | Coffee | $1,000 | $20 | Coffee | D | $0.80 | $4.40 | 0 | −350 | +150 | +150 | 0 | N | Hot | cup | Shops 2 | 4 |
| hot_chocolate_stall | Hot Chocolate | $1,000 | $20 | Hot chocolate | D | $1.00 | $4.80 | −80 | −350 | +150 | 0 | 0 | N | Hot | cup | Shops 2 | 4 |

Hot drinks also give +20 happiness at 10 °C or less (DESIGN 7.6).

## 8. Shops, kiosk and photo booth

Footprint 1x1, ledger L14, kept items (DESIGN 7.12), no container. Base price as in section 7.

| id | Shop | Build | Run/mo | Item | Stock cost | Base price | Note | Res | Ph |
|---|---|---|---|---|---|---|---|---|---|
| balloon_shop | Balloons | $700 | $15 | Balloon | $1.20 | $5.00 | impulse 6% (DESIGN 7.11) | Shops 1 | 4 |
| hat_shop | Hats | $900 | $15 | Hat | $3.00 | $10.00 | more sales in sun | Shops 1 | 4 |
| tshirt_shop | T-Shirts | $1,100 | $20 | T-shirt | $6.00 | $18.00 | worn by the guest | Shops 2 | 4 |
| plush_shop | Plush Toys | $1,200 | $20 | Plush toy | $7.00 | $20.00 | | Shops 2 | 4 |
| sunglasses_shop | Sunglasses | $900 | $15 | Sunglasses | $3.00 | $10.00 | more sales in sun | Shops 2 | 4 |
| info_kiosk | Information Kiosk | $800 | $20 | Park map; Umbrella | $0.40; $4.00 | $2.00; $12.00 | map shows a guest every stall, facility and small ride, not only those within 24 tiles (tall rides are seen from further anyway), and cuts wrong turns (DESIGN 7.8, 7.15); umbrellas sell in rain | Shops 1 | 3 |
| photo_booth | On-Ride Photo Booth | $1,200 | $20 | Ride photo | $1.00 | $8.00 | links to one ride with an on-ride photo piece within 5 tiles (DESIGN 11.5) | Shops 1 | 4 |

## 9. Facilities and path items

| id | Item | Footprint | Build | Run/mo | Rules | Scenery value | Res | Ph |
|---|---|---|---|---|---|---|---|---|
| restroom | Restrooms | 1x1 | $1,200 | $50 | 4 guests at once, 10 s each; optional fee (DESIGN 11.6) | 0 | always | 2 |
| first_aid | First Aid Room | 1x1 | $1,500 | $70 | 2 guests at once, 10 s each, nausea to 0 | 0 | Shops 1 | 4 |
| cash_machine | Cash Machine | 1x1 | $1,000 | $40 | 1 guest at once, 6 s, withdraw $80 to $200 | 0 | Shops 1 | 4 |
| bench | Bench | path edge | $60 | 0 | seats 2 | 1 | always | 2 |
| litter_bin | Litter Bin | path edge | $50 | 0 | holds 80 containers | 0 | always | 2 |
| lamp | Lamp | path edge | $40 | 0 | lights 2 tiles at night (Phase 5) | 1 | always | 3 |
| queue_screen | Queue Screen | queue edge | $300 | 0 | covers 4 queue tiles each way, patience × 1.4 | 0 | always | 3 |
| queue_mister | Mister: a fine cool spray over a queue | queue edge | $350 | 0 | covers 4 queue tiles each way; at 24 °C or more patience × 1.2 and thirst rises at 70% (FEATURES F10); breakable | 0 | always | 3 |
| fountain_small | Small Fountain | 1x1 | $400 | 0 | | 8 | always | 3 |
| fountain_large | Large Fountain | 2x2 | $1,500 | 0 | value per tile | 12 | Scenery 1 | 3 |
| fountain_jets | Jumping Jets: water jets that leap between basins | 1x1 | $600 | 0 | | 9 | Scenery 1 | 4 |
| flower_bed | Flower Bed | 1x1 | $30 | 0 | garden: needs watering (DESIGN 11.8) | 4 | always | 3 |
| rose_bed | Rose Bed | 1x1 | $45 | 0 | garden: needs watering | 5 | always | 3 |
| planter | Planter | quarter | $15 | 0 | garden: needs watering | 2 | always | 3 |

Path styles and queue lines are priced in ECONOMY 2.2.

## 10. Scenery themes

Each theme is one research item (category SC) and has walls, roofs, props, trees and a path style. Footprint: Q quarter tile, F full tile, E tile edge, 2x2 four tiles. "Roof" items count as roofs for covered and tunnels (DESIGN 16.4, RATINGS 9.3). Values are per item (per tile for 2x2 items). Themes after Classic fairground are built in Phase 4. Each theme set below is the starter list; more pieces may be added in Phase 4.

Walls, doors and trims (added 2026-12-24). Walls and trims stand on a tile edge, up to 4 levels of 3 m (DESIGN 18.1a), and roofs can sit on them (18.1b). A door wall is a gate piece: it may stand where a path crosses the edge, and it blocks nothing. A trim is a cap: it takes a level like a wall, nothing stands on it, and it does not lift a roof. Door and window walls cost a little more than the plain walls of their set and have the value of its best plain wall. Trims cost about what a hedge costs and have value 1.

Every set has a door wall and a trim. Six sets also have a window wall; in the space port set the glass wall serves as the window, and in the spooky hollow set the old brick wall does.

What a house costs and does (checked 2026-12-24 for all 22 door, window and trim pieces). A house of 2 by 2 tiles, two levels high, has 16 wall pieces, 8 trims on top and 4 roofs. With 1 door, 4 windows, 11 plain walls and 8 trims, and the walls and roofs named below, it costs:

| Set | Walls and roofs used | House |
|---|---|---|
| Classic fairground | canvas walls, canopy roofs | $566 |
| Western mining town | plank walls, tin roofs | $532 |
| Pirate cove | hull walls, thatched roofs | $626 |
| Space port | panel walls with glass walls as windows, hatch roofs | $708 |
| Jungle ruins | carved walls, leaf roofs | $676 |
| Medieval castle | battlements, tile roofs | $762 |
| Spooky hollow | crooked walls with brick walls as windows, patched roofs | $526 |
| Candy land | wafer walls, icing roofs | $624 |

Each of its tiles holds 4 walls, 2 trims and a roof, 13 to 17 points, so every tile reaches the cap of 12 (DESIGN 18.4) and every house gives 48, whatever the set. A house one level high gives 9 to 11 a tile, 36 to 44 in all. A guest on a path beside the house has all of it inside the 5 by 5 window, so one house alone passes the 30 for T38 and the happiness step in DESIGN 7.6. That is the value of 3 oaks on each of the 4 tiles ($480), and far cheaper than a large fountain ($1,500 for 48). This is fine. The cap of 12 a tile stops more walls from adding more. The ride bonus counts only the first 6 items of one kind at full value (RATINGS 9.2), so a house of mixed pieces helps a ride more than a house of one wall.

10.1 Classic fairground (Scenery 1; Phase 3). Path style: painted boards.

| id | Piece | Kind | Footprint | Cost | Value |
|---|---|---|---|---|---|
| fair_wall_canvas | Striped canvas wall | wall | E | $20 | 2 |
| fair_wall_plank | Painted plank wall | wall | E | $18 | 2 |
| fair_wall_door | Tent door wall (gate piece) | wall | E | $22 | 2 |
| fair_wall_window | Ticket window wall | wall | E | $22 | 2 |
| fair_edge_valance | Canvas peak trim (cap) | trim | E | $12 | 1 |
| fair_roof_canopy | Striped canopy roof | roof | F | $35 | 3 |
| fair_roof_pennant | Pennant string roof | roof | F | $30 | 3 |
| fair_booth | Prize booth front | prop | F | $120 | 6 |
| fair_organ | Band organ wagon | prop | F | $150 | 6 |
| fair_ticket_box | Ticket box | prop | Q | $60 | 4 |
| fair_light_arch | Light arch | prop | F | $80 | 5 |
| fair_tree_ball | Clipped ball tree | tree | Q | $40 | 4 |
| fair_tree_cone | Clipped cone tree | tree | Q | $40 | 4 |

10.2 Western mining town (Scenery 1; Phase 4). Path style: packed dirt.

| id | Piece | Kind | Footprint | Cost | Value |
|---|---|---|---|---|---|
| west_wall_plank | Rough plank wall | wall | E | $18 | 2 |
| west_wall_adobe | Adobe wall | wall | E | $22 | 2 |
| west_wall_door | Saloon door wall (gate piece) | wall | E | $22 | 2 |
| west_wall_window_plank | Shutter window wall | wall | E | $20 | 2 |
| west_edge_false_front | False front trim (cap) | trim | E | $14 | 1 |
| west_roof_tin | Tin roof | roof | F | $30 | 3 |
| west_roof_shingle | Shingle roof | roof | F | $35 | 3 |
| west_water_tower | Water tower | prop | 2x2 | $300 | 8 |
| west_store_front | Store front | prop | F | $150 | 6 |
| west_ore_cart | Ore cart on rails | prop | Q | $40 | 3 |
| west_barrels | Barrel stack | prop | Q | $25 | 2 |
| west_cactus | Tall cactus | tree | Q | $25 | 3 |
| west_dry_pine | Dry pine | tree | F | $35 | 4 |

10.3 Pirate cove (Scenery 2; Phase 4). Path style: weathered planks.

| id | Piece | Kind | Footprint | Cost | Value |
|---|---|---|---|---|---|
| pirate_wall_hull | Ship hull wall | wall | E | $24 | 2 |
| pirate_wall_harbor | Harbor stone wall | wall | E | $22 | 2 |
| pirate_wall_door | Gangway hatch wall (gate piece) | wall | E | $26 | 2 |
| pirate_wall_window | Stern window wall | wall | E | $26 | 2 |
| pirate_edge_rail | Ship rail trim (cap) | trim | E | $14 | 1 |
| pirate_roof_thatch | Thatched lean-to roof | roof | F | $30 | 3 |
| pirate_roof_sail | Sailcloth roof | roof | F | $35 | 3 |
| pirate_anchor | Anchor | prop | Q | $40 | 3 |
| pirate_cannon | Cannon | prop | Q | $60 | 4 |
| pirate_chest | Treasure chest | prop | Q | $50 | 4 |
| pirate_shipwreck | Shipwreck bow | prop | 2x2 | $320 | 8 |
| pirate_palm | Palm tree | tree | F | $45 | 4 |
| pirate_palm_lean | Leaning palm | tree | F | $45 | 4 |

10.4 Space port (Scenery 3; Phase 4). Path style: metal grating.

| id | Piece | Kind | Footprint | Cost | Value |
|---|---|---|---|---|---|
| space_wall_panel | Hull panel wall | wall | E | $26 | 2 |
| space_wall_glass | Glass wall | wall | E | $30 | 3 |
| space_wall_door | Airlock wall (gate piece) | wall | E | $34 | 3 |
| space_edge_trim | Hull band trim (cap) | trim | E | $16 | 1 |
| space_roof_dome | Dome roof | roof | F | $45 | 3 |
| space_roof_hatch | Hatch roof | roof | F | $35 | 3 |
| space_dish | Radio dish | prop | F | $140 | 6 |
| space_rocket | Rocket on its pad | prop | 2x2 | $400 | 10 |
| space_robot | Robot statue | prop | Q | $90 | 5 |
| space_beacon | Beacon mast | prop | Q | $50 | 3 |
| space_crystal_tree | Crystal tree | tree | F | $60 | 5 |
| space_glow_fern | Glow fern | tree | Q | $30 | 3 |

10.5 Jungle ruins (Scenery 2; Phase 4). Path style: mossy flagstones.

| id | Piece | Kind | Footprint | Cost | Value |
|---|---|---|---|---|---|
| jungle_wall_carved | Carved stone wall | wall | E | $26 | 3 |
| jungle_wall_vines | Vine covered wall | wall | E | $22 | 2 |
| jungle_wall_door | Temple doorway wall (gate piece) | wall | E | $30 | 3 |
| jungle_wall_window | Carved window wall | wall | E | $28 | 3 |
| jungle_edge_lintel | Carved lintel trim (cap) | trim | E | $16 | 1 |
| jungle_roof_slab | Stone slab roof | roof | F | $40 | 3 |
| jungle_roof_leaf | Leaf thatch roof | roof | F | $30 | 3 |
| jungle_stone_head | Giant stone head | prop | F | $200 | 7 |
| jungle_pillar | Broken pillar | prop | Q | $50 | 3 |
| jungle_bridge_post | Rope bridge posts | prop | Q | $35 | 2 |
| jungle_waterfall_rock | Waterfall rock | prop | 2x2 | $350 | 9 |
| jungle_banyan | Banyan tree | tree | 2x2 | $120 | 8 |
| jungle_fern_palm | Fern palm | tree | Q | $30 | 3 |

10.6 Medieval castle (Scenery 2; Phase 4). Path style: cobbles.

| id | Piece | Kind | Footprint | Cost | Value |
|---|---|---|---|---|---|
| castle_wall_battlement | Battlement wall | wall | E | $30 | 3 |
| castle_wall_timber | Timber frame wall | wall | E | $22 | 2 |
| castle_wall_gate | Gatehouse wall (gate piece) | wall | E | $36 | 3 |
| castle_wall_slit | Arrow slit wall | wall | E | $32 | 3 |
| castle_edge_eave | Parapet trim (cap) | trim | E | $16 | 1 |
| castle_roof_cone | Cone tower roof | roof | F | $45 | 4 |
| castle_roof_tile | Red tile roof | roof | F | $35 | 3 |
| castle_banner | Banner pole | prop | Q | $35 | 3 |
| castle_knight | Knight statue | prop | Q | $90 | 5 |
| castle_well | Stone well | prop | F | $80 | 4 |
| castle_catapult | Catapult | prop | 2x2 | $250 | 8 |
| castle_poplar | Tall poplar | tree | Q | $35 | 4 |
| castle_apple_tree | Apple tree | tree | F | $45 | 4 |

10.7 Spooky hollow (Scenery 2; Phase 4). Friendly, not frightening. Path style: dark stones.

| id | Piece | Kind | Footprint | Cost | Value |
|---|---|---|---|---|---|
| spooky_wall_crooked | Crooked fence wall | wall | E | $18 | 2 |
| spooky_wall_brick | Old brick wall | wall | E | $22 | 2 |
| spooky_wall_door | Crooked doorway wall (gate piece) | wall | E | $24 | 2 |
| spooky_edge_gutter | Pumpkin gutter trim (cap) | trim | E | $12 | 1 |
| spooky_roof_slate | Crooked slate roof | roof | F | $35 | 3 |
| spooky_roof_patched | Patched roof | roof | F | $30 | 3 |
| spooky_ghost | Friendly ghost cutout | prop | Q | $45 | 3 |
| spooky_pumpkins | Pumpkin pile | prop | Q | $30 | 3 |
| spooky_lantern | Lantern post | prop | Q | $40 | 3 |
| spooky_cauldron | Bubbling cauldron | prop | F | $90 | 5 |
| spooky_twisted_tree | Twisted bare tree | tree | F | $40 | 4 |
| spooky_willow | Weeping willow | tree | F | $50 | 5 |

10.8 Candy land (Scenery 3; Phase 4). Path style: candy stripes.

| id | Piece | Kind | Footprint | Cost | Value |
|---|---|---|---|---|---|
| candy_wall_wafer | Wafer wall | wall | E | $22 | 2 |
| candy_wall_frosting | Frosting wall | wall | E | $24 | 2 |
| candy_wall_door | Candy doorway wall (gate piece) | wall | E | $26 | 2 |
| candy_wall_window | Icing window wall | wall | E | $26 | 2 |
| candy_edge_icing | Icing trim (cap) | trim | E | $14 | 1 |
| candy_roof_icing | Icing roof | roof | F | $35 | 3 |
| candy_roof_gumdrop | Gumdrop roof | roof | F | $40 | 3 |
| candy_lollipop | Giant lollipop | prop | Q | $45 | 4 |
| candy_cane_arch | Candy cane arch | prop | F | $70 | 5 |
| candy_cupcake_house | Cupcake house | prop | 2x2 | $300 | 9 |
| candy_gummy_bear | Gummy bear statue | prop | Q | $60 | 4 |
| candy_lollipop_tree | Lollipop tree | tree | Q | $40 | 4 |
| candy_floss_tree | Cotton candy tree | tree | F | $50 | 5 |

## 11. General scenery (no theme)

Always available from Phase 3 (research code "always").

| id | Piece | Kind | Footprint | Cost | Value |
|---|---|---|---|---|---|
| tree_oak | Oak | tree | F | $40 | 4 |
| tree_pine | Pine | tree | F | $35 | 3 |
| tree_birch | Birch | tree | Q | $30 | 3 |
| tree_maple | Maple | tree | F | $45 | 4 |
| bush_round | Round bush | plant | Q | $10 | 1 |
| hedge | Hedge | plant | E | $12 | 1 |
| rock_small | Small rock | prop | Q | $10 | 1 |
| rock_large | Large rock | prop | F | $30 | 2 |
| fence_plain | Plain fence | fence | E | $8 | 0 |
| fence_picket | Picket fence | fence | E | $12 | 1 |
| wall_brick | Brick wall | wall | E | $20 | 1 |
| roof_flat | Flat roof | roof | F | $25 | 1 |
| statue_plain | Stone statue | prop | Q | $80 | 4 |
| lily_pads | Lily pads (on water) | water | Q | $15 | 2 |
| pier_post | Pier posts (in water) | water | Q | $20 | 1 |
| launch_pad | Fireworks launch pad (Phase 5) | prop | Q | $150 | 0 |

11.2 Landmarks and park dressing (added 2026-12-23, Phase 4). Costs and values sit in the bands of the sets above: small dressing like the general set, props like theme props, big landmarks at $50 to $90 a point of value so they cannot be farmed for scenery value. "always" items are open in every park. The ten landmarks are one research item each in Scenery and theming, tier 1, placed at the end of every research list that has items, unless the park shows the landmark from the start (SCENARIOS 26.2). Values are per item (per tile for 2x2 items).

| id | Piece | Kind | Footprint | Cost | Value | Res |
|---|---|---|---|---|---|---|
| reeds | Reeds | plant | Q | $12 | 1 | always |
| driftwood | Driftwood | prop | Q | $10 | 1 | always |
| rowing_boat | Rowing boat pulled up on a bank | prop | F | $40 | 2 | always |
| hay_cart | Hay cart | prop | F | $60 | 3 | always |
| bunting_line | Bunting line | fence | E | $25 | 2 | always |
| hedge_rabbit | Hedge rabbit | plant | Q | $90 | 4 | always |
| hedge_swan | Hedge swan | plant | Q | $90 | 4 | always |
| hedge_elephant | Hedge elephant | plant | Q | $90 | 4 | always |
| popcorn_cart_prop | Popcorn cart (a prop, sells nothing) | prop | Q | $70 | 3 | always |
| balloon_arch | Balloon arch | prop | F | $90 | 5 | always |
| photo_wall | Photo wall | prop | F | $110 | 5 | always |
| giant_chair | Giant garden chair | prop | F | $100 | 5 | always |
| text_sign | Sign with your own words (up to 24 characters, FEATURES F12); paint slots Board, Post | prop | F | $40 | 2 | always |
| roof_path_shelter | Shelter roof (over a path) | roof | F | $45 | 3 | always |
| roof_path_pergola | Pergola roof (over a path) | roof | F | $40 | 3 | always |
| roof_path_glass | Glass vault roof (over a path) | roof | F | $60 | 4 | always |
| tree_blossom | Blossom tree | plant | F | $50 | 5 | always |
| bridge_ruin | Stone bridge ruin | prop | 2x2 | $200 | 6 | Scenery 1 |
| canyon_rock_arch | Canyon rock arch | prop | F | $200 | 6 | Scenery 1 |
| sea_serpent | Sea serpent statue (in water) | water | F | $300 | 7 | Scenery 1 |
| ice_swan | Ice swan | prop | Q | $150 | 6 | Scenery 1 |
| stage_small | Small stage | prop | F | $250 | 6 | Scenery 1 |
| windmill_farm | Farm windmill | prop | 2x2 | $600 | 10 | Scenery 1 |
| lighthouse | Lighthouse | prop | F | $700 | 10 | Scenery 1 |
| clock_tower | Clock tower | prop | F | $500 | 8 | Scenery 1 |
| balloon_tethered | Tethered balloon | prop | 2x2 | $900 | 9 | Scenery 1 |
| fountain_dancing | Dancing fountain | fountain | F | $900 | 11 | Scenery 1 |

11.3 Wall dressing and signposts (added 2026-12-25, FEATURES F24 and F26). Numbers as in the files. A face piece hangs on one face of a wall at one level and needs the wall; its value counts on the wall's inside tile. A themed poster counts for its theme bonus (RATINGS 9.5) but is listed by its own id in every campaign park, so no theme research is needed for it.

| id | Piece | Footprint | Cost | Value | Theme | Res |
|---|---|---|---|---|---|---|
| signpost | Signpost: arrows naming the three nearest rides; guests within 2 tiles see 16 tiles further (FEATURES F24); paint slots Post, Arrows | path edge | $30 | 1 | none | always |
| wall_awning | Striped awning over a door or window; paint slots Stripes, Frame | wall face | $35 | 2 | none | always |
| poster_fair | Fair poster (a coaster picture) | wall face | $20 | 2 | fairground | always |
| poster_west | Wanted poster (a cactus picture) | wall face | $20 | 2 | western | always |
| poster_pirate | Treasure map poster (a ship) | wall face | $20 | 2 | pirate | always |
| poster_space | Star chart poster (a moon) | wall face | $20 | 2 | space | always |
| poster_jungle | Expedition poster (a palm) | wall face | $20 | 2 | jungle | always |
| poster_castle | Tournament poster (a castle) | wall face | $20 | 2 | castle | always |
| poster_spooky | Ghost notice (a friendly ghost) | wall face | $20 | 2 | spooky | always |
| poster_candy | Sweet shop poster (a lollipop) | wall face | $20 | 2 | candy | always |
| neon_star | Neon star: glows at night and lights paths within 2 tiles (DESIGN 16.6); paint slot Glow | wall face | $45 | 3 | none | always |
| neon_arrow | Neon arrow: glows at night and lights paths within 2 tiles (DESIGN 16.6); paint slot Glow | wall face | $45 | 3 | none | always |
| neon_heart | Neon heart: glows at night and lights paths within 2 tiles (DESIGN 16.6); paint slot Glow | wall face | $45 | 3 | none | always |
| neon_bolt | Neon bolt: glows at night and lights paths within 2 tiles (DESIGN 16.6); paint slot Glow | wall face | $45 | 3 | none | always |
| neon_rocket | Neon rocket: glows at night and lights paths within 2 tiles (DESIGN 16.6); paint slot Glow | wall face | $45 | 3 | none | always |
| neon_icecream | Neon ice cream: glows at night and lights paths within 2 tiles (DESIGN 16.6); paint slot Glow | wall face | $45 | 3 | none | always |
| neon_note | Neon note (a music note): glows at night and lights paths within 2 tiles (DESIGN 16.6); paint slot Glow | wall face | $45 | 3 | none | always |

## 12. Brief section 8 checklist

| Brief entry | ROSTER id |
|---|---|
| Wooden | wooden_coaster |
| Junior | junior_coaster |
| Mine train | mine_train |
| Steel looping | looping_coaster |
| Corkscrew | corkscrew_coaster |
| Inverted | inverted_coaster |
| Suspended swinging | suspended_coaster |
| Flying | flying_coaster |
| Stand-up | standup_coaster |
| Hyper | hyper_coaster |
| Launched | launched_coaster |
| Vertical drop | vertical_drop_coaster |
| Wild mouse | wild_mouse |
| Spinning | spinning_coaster |
| Bobsled | bobsled_coaster |
| Wing | outrider_coaster |
| Hybrid wood and steel | hybrid_coaster |
| Water coaster | water_coaster |
| Drop tower, launched | rocket_tower |
| Drop tower, slow climb | freefall_tower |
| Swinging ship | swinging_ship |
| Looping ship | looping_ship |
| Giant pendulum with spinning gondola | great_pendulum |
| Flipping gondola ride | flip_gondola |
| Tilting spinning wheel | rising_ring |
| Twisting arm ride | twisting_arm |
| Swing tower | swing_tower |
| Rotor drum | spin_drum |
| Go-karts | go_karts |
| Motion simulator | motion_simulator |
| Carousel | carousel |
| Ferris wheel | big_wheel |
| Observation tower | observation_tower |
| Teacups | spinning_cups |
| Bumper cars | bumper_cars |
| Car ride | car_ride |
| Tracked dark ride with scenes | story_ride |
| Haunted house | haunted_house |
| Fun house | fun_house |
| Hedge maze | hedge_maze |
| Mini golf | mini_golf |
| Spiral slide | spiral_slide |
| 3D cinema | cinema_3d |
| Circus show tent | circus_tent |
| Miniature railway | mini_railway |
| Monorail | monorail |
| Chairlift | chairlift |
| Log flume | log_flume |
| River rapids | river_rapids |
| Splash boats | splash_boats |
| Rowing boats | rowing_boats |
| Swan pedal boats | swan_boats |
| Bumper boats | bumper_boats |
| Burgers, pizza, hot dogs, fries, fried chicken, noodles, tacos | burger_stall, pizza_stall, hotdog_stall, fries_stall, chicken_stall, noodle_stall, taco_stall |
| Popcorn, cotton candy, ice cream, donuts, pretzels, candy apples | popcorn_stall, cotton_candy_stall, ice_cream_stall, donut_stall, pretzel_stall, candy_apple_stall |
| Soft drinks, lemonade, coffee, hot chocolate | soft_drink_stall, lemonade_stall, coffee_stall, hot_chocolate_stall |
| Balloons, hats, T-shirts, plush toys, sunglasses | balloon_shop, hat_shop, tshirt_shop, plush_shop, sunglasses_shop |
| Information kiosk (maps and umbrellas) | info_kiosk |
| On-ride photo booths | photo_booth |
| Restrooms, first aid room, cash machine | restroom, first_aid, cash_machine |
| Benches, litter bins, lamps, queue-line screens | bench, litter_bin, lamp, queue_screen |
| Fountains, gardens | fountain_small, fountain_large, fountain_jets; flower_bed, rose_bed, planter |
| Classic fairground, Western mining town, Pirate cove, Space port, Jungle ruins, Medieval castle, Spooky hollow, Candy land | ROSTER 10.1 to 10.8 |

Counts: 18 coaster types, 12 thrill ride entries, 14 gentle rides, 3 transport rides, 6 water rides, 17 food and drink stalls, 5 souvenir shops, the kiosk and the photo booth, 3 facilities, 4 path items, 3 fountains, 3 garden types, 8 themes of 10 pieces each, 16 general scenery pieces, and 26 landmark and dressing pieces (11.2). Added beyond the brief: fountain_jets, rose_bed, planter, the general scenery set, and the tight curve track family (DESIGN 10.1).



## 13. Eighty new rides (2026-12-24)

The rides of RIDES_80, short. Looks, sizes and heights are in RIDES_80. Every flat ride here is in the "thrill" category of 7.4 (the screens sort by intensity), so it gives 50 + 8 × E guest slots, up to three quarters of its riders a month.

13.1 Flat rides, with the numbers of the tuning pass of 2026-12-24 (tuning-2026-12-24-rides80.md), as they are in data/rides. Riders a month is 480 × seats / cycle.

| No | Id | Name | Tiles | Build | Run a month | E | I | N | Seats x cycle s | Riders a month | Reliability % | Wear | Small riders | Research tier |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| M1 | frog_hoppers | Lily Pad Leap | 2x2 | $3,000 | $25 | 2.90 | 2.80 | 1.12 | 8 x 60 | 64 | 93 | 3 | N | 1 |
| M2 | busy_bees | Busy Bees | 3x3 | $3,500 | $25 | 2.98 | 2.86 | 1.57 | 12 x 90 | 64 | 94 | 2 | Y | 1 |
| M3 | tugboat_rock | Tugboat Rock | 4x2 | $4,000 | $30 | 3.06 | 2.92 | 2.04 | 16 x 100 | 76 | 93 | 2 | Y | 1 |
| M4 | rolling_barrels | Rolling Barrels | 3x3 | $4,500 | $35 | 3.14 | 2.97 | 2.08 | 16 x 100 | 76 | 92 | 3 | N | 1 |
| M5 | umbrella_whirl | Umbrella Whirl | 3x3 | $4,500 | $35 | 3.22 | 3.03 | 2.12 | 16 x 100 | 76 | 93 | 2 | N | 1 |
| M6 | caterpillar_dash | Caterpillar Dash | 4x4 | $5,500 | $40 | 3.30 | 3.09 | 1.70 | 20 x 110 | 87 | 93 | 2 | Y | 1 |
| M7 | music_box | Music Box | 3x3 | $5,000 | $40 | 3.38 | 3.15 | 1.73 | 16 x 100 | 76 | 94 | 2 | Y | 1 |
| M8 | flying_carpet | Palace Rug | 5x3 | $6,000 | $45 | 3.46 | 3.21 | 1.77 | 20 x 110 | 87 | 93 | 2 | Y | 1 |
| M9 | jellyfish_drift | Jellyfish Drift | 4x4 | $5,500 | $40 | 3.55 | 3.26 | 1.79 | 16 x 100 | 76 | 93 | 2 | Y | 1 |
| M10 | moon_hopper | Moon Hopper | 4x4 | $6,000 | $45 | 3.63 | 3.32 | 1.83 | 18 x 110 | 78 | 93 | 2 | Y | 1 |
| M11 | balloon_rise | Balloon Rise | 4x4 | $7,500 | $55 | 3.71 | 3.38 | 1.86 | 24 x 120 | 96 | 92 | 2 | Y | 1 |
| M12 | kraken_tubs | Kraken Tubs | 4x4 | $8,000 | $60 | 3.79 | 3.44 | 2.41 | 24 x 120 | 96 | 92 | 2 | Y | 2 |
| M13 | snow_sleds | Snow Sleds | 5x5 | $7,500 | $55 | 3.87 | 3.50 | 1.93 | 24 x 130 | 88 | 92 | 2 | N | 2 |
| M14 | windmill_wheel | Windmill Wheel | 4x3 | $5,500 | $40 | 3.95 | 2.60 | 1.43 | 20 x 150 | 64 | 92 | 2 | Y | 2 |
| M15 | dragon_chase | Dragon Chase | 5x5 | $9,000 | $70 | 4.03 | 3.61 | 1.99 | 24 x 120 | 96 | 92 | 2 | N | 2 |
| M16 | clockwork_whirl | Clockwork Whirl | 4x4 | $9,000 | $70 | 4.11 | 3.67 | 2.02 | 24 x 120 | 96 | 92 | 2 | N | 2 |
| M17 | airship_swing | Airship Swing | 5x5 | $9,500 | $70 | 4.19 | 3.73 | 2.61 | 24 x 120 | 96 | 91 | 3 | N | 2 |
| M18 | hula_disc | Hula Disc | 4x4 | $10,500 | $80 | 4.27 | 3.79 | 2.65 | 28 x 120 | 112 | 91 | 3 | N | 2 |
| M19 | big_beat | Big Beat | 5x4 | $10,000 | $75 | 4.35 | 3.85 | 1.54 | 24 x 120 | 96 | 91 | 3 | N | 2 |
| M20 | whale_tail | Whale Tail | 5x4 | $10,000 | $75 | 4.43 | 3.90 | 2.15 | 24 x 120 | 96 | 91 | 3 | N | 2 |
| M21 | grand_carousel | Grand Carousel | 5x5 | $12,000 | $90 | 4.51 | 2.40 | 1.32 | 48 x 120 | 192 | 90 | 3 | Y | 2 |
| M22 | comet_swings | Comet Swings | 5x5 | $13,000 | $100 | 4.59 | 4.02 | 2.81 | 32 x 120 | 128 | 90 | 3 | N | 2 |
| M23 | flower_power | Petal Spin | 5x5 | $11,000 | $85 | 4.67 | 4.08 | 2.86 | 24 x 120 | 96 | 90 | 3 | N | 3 |
| M24 | rodeo_bulls | Rodeo Bulls | 4x4 | $7,000 | $55 | 4.75 | 4.14 | 2.90 | 16 x 120 | 64 | 90 | 3 | N | 3 |
| M25 | deep_dive | Deep Dive | 5x4 | $12,000 | $90 | 4.84 | 4.19 | 2.93 | 24 x 120 | 96 | 90 | 3 | N | 3 |
| M26 | beetle_bowl | Beetle Bowl | 5x5 | $9,500 | $70 | 4.92 | 4.25 | 2.98 | 20 x 120 | 80 | 89 | 3 | N | 3 |
| M27 | dock_crane | Dock Crane | 6x5 | $11,000 | $85 | 5.00 | 4.31 | 3.00 | 24 x 130 | 88 | 89 | 3 | N | 3 |
| M28 | half_pipe_surf | Surfboard Swing | 7x4 | $12,500 | $95 | 5.08 | 4.37 | 3.00 | 24 x 120 | 96 | 89 | 3 | N | 3 |
| M29 | storm_chasers | Storm Chasers | 6x6 | $11,500 | $85 | 5.16 | 4.43 | 3.00 | 24 x 130 | 88 | 89 | 3 | N | 3 |
| M30 | lantern_wheel | Lantern Wheel | 7x4 | $15,000 | $115 | 5.24 | 3.20 | 1.76 | 40 x 180 | 106 | 88 | 3 | Y | 3 |
| M31 | gravity_garden | Gravity Garden | 7x7 | $19,000 | $145 | 5.32 | 4.54 | 3.00 | 36 x 130 | 132 | 88 | 3 | N | 3 |
| M32 | orbit_works | Orbit Works | 8x8 | $20,000 | $150 | 5.40 | 4.60 | 3.00 | 48 x 150 | 153 | 88 | 3 | N | 3 |
| T1 | snap_jaws | Snap Jaws | 3x3 | $11,500 | $85 | 5.20 | 6.00 | 2.40 | 8 x 50 | 76 | 90 | 3 | N | 2 |
| T2 | gyro_rings | Gyro Rings | 3x3 | $7,000 | $55 | 5.33 | 6.05 | 4.24 | 8 x 80 | 48 | 90 | 3 | N | 2 |
| T3 | twin_hammers | Twin Hammers | 5x3 | $15,000 | $115 | 5.47 | 6.10 | 3.36 | 16 x 90 | 85 | 89 | 3 | N | 2 |
| T4 | scorpion_sting | Scorpion Sting | 5x5 | $18,000 | $135 | 5.60 | 6.16 | 4.31 | 20 x 80 | 120 | 88 | 3 | N | 2 |
| T5 | tumble_bench | Tumble Bench | 5x3 | $19,000 | $145 | 5.73 | 6.21 | 3.42 | 28 x 105 | 128 | 88 | 3 | N | 2 |
| T6 | cyclone_disc | Cyclone Disc | 7x3 | $19,500 | $145 | 5.87 | 6.26 | 4.38 | 28 x 103 | 130 | 87 | 4 | N | 2 |
| T7 | thunder_claw | Thunder Claw | 5x5 | $20,500 | $155 | 6.00 | 6.31 | 4.42 | 24 x 87 | 132 | 88 | 3 | N | 2 |
| T8 | sky_hook | Sky Hook | 4x4 | $15,000 | $115 | 6.13 | 6.36 | 2.54 | 6 x 50 | 57 | 88 | 3 | N | 2 |
| T9 | red_planet | Red Planet | 5x5 | $22,000 | $165 | 6.27 | 6.41 | 4.49 | 32 x 114 | 134 | 88 | 4 | N | 2 |
| T10 | mantis_strike | Mantis Strike | 6x5 | $23,000 | $175 | 6.40 | 6.47 | 4.50 | 24 x 85 | 135 | 87 | 4 | N | 2 |
| T11 | lava_launcher | Lava Launcher | 5x5 | $30,000 | $225 | 6.53 | 6.52 | 2.61 | 16 x 56 | 137 | 87 | 4 | N | 3 |
| T12 | viper_pit | Viper Pit | 6x6 | $25,000 | $190 | 6.67 | 6.57 | 4.50 | 30 x 104 | 138 | 87 | 4 | N | 3 |
| T13 | propeller | Propeller | 5x4 | $26,000 | $195 | 6.80 | 6.62 | 4.50 | 16 x 80 | 96 | 86 | 4 | N | 3 |
| T14 | double_blast | Double Blast | 6x3 | $34,000 | $255 | 6.93 | 6.67 | 2.67 | 24 x 81 | 142 | 86 | 4 | N | 3 |
| T15 | whirlwind_tower | Whirlwind Tower | 5x5 | $28,500 | $215 | 7.07 | 6.73 | 3.70 | 24 x 80 | 144 | 86 | 4 | N | 3 |
| T16 | crossfire | Near Miss | 8x5 | $29,500 | $220 | 7.20 | 6.78 | 4.50 | 40 x 133 | 144 | 85 | 4 | N | 3 |
| T17 | ice_breaker | Polar Swing | 7x5 | $30,500 | $230 | 7.33 | 6.83 | 3.76 | 40 x 110 | 174 | 85 | 4 | N | 3 |
| T18 | nova_wheel | Nova Wheel | 7x7 | $32,000 | $240 | 7.47 | 6.88 | 4.50 | 36 x 117 | 147 | 85 | 4 | N | 3 |
| T19 | wishing_well | Wishing Well Drop | 6x6 | $41,500 | $310 | 7.60 | 6.93 | 2.77 | 20 x 64 | 150 | 85 | 4 | N | 3 |
| T20 | canyon_swing | Canyon Swing | 9x5 | $34,500 | $260 | 7.73 | 6.99 | 3.84 | 24 x 76 | 151 | 85 | 4 | N | 4 |
| T21 | firebird | Ember Bird | 7x7 | $36,000 | $270 | 7.87 | 7.04 | 4.50 | 32 x 101 | 152 | 84 | 4 | N | 4 |
| T22 | clockwork_titan | Clockwork Titan | 7x7 | $37,500 | $280 | 8.00 | 7.09 | 3.90 | 32 x 101 | 152 | 84 | 5 | N | 4 |
| T23 | meteor_strike | Meteor Strike | 8x8 | $39,000 | $295 | 8.13 | 7.14 | 4.50 | 36 x 112 | 154 | 83 | 5 | N | 4 |
| T24 | sea_serpent_spin | Sea Serpent Spin | 9x7 | $41,000 | $310 | 8.27 | 7.19 | 4.50 | 40 x 123 | 156 | 83 | 5 | N | 4 |
| T25 | black_hole | Star Whirlpool | 8x8 | $42,500 | $320 | 8.40 | 7.24 | 4.50 | 40 x 122 | 157 | 82 | 5 | N | 4 |
| T26 | tesla_coils | Lightning Works | 8x8 | $44,000 | $330 | 8.53 | 7.30 | 4.50 | 40 x 121 | 158 | 82 | 5 | N | 4 |
| T27 | sky_needle | Sky Needle | 7x7 | $57,500 | $430 | 8.67 | 7.35 | 2.94 | 36 x 108 | 160 | 83 | 5 | N | 4 |
| T28 | storm_king | Storm King | 11x11 | $48,000 | $360 | 8.80 | 7.40 | 4.07 | 64 x 150 | 204 | 82 | 5 | N | 4 |

13.2 Tracked rides. Prices as in section 2: track and support per piece, car per car. b_e, b_i and b_n are the type's offsets: each rating is the measured value times a, plus b (RATINGS). Two are proposed changes, shown with the value in the file now. Every row is filled from its file (the last four on 2026-12-25). Where a is not 1 for a rating, the row says so.

| No | Id | Name | Track a piece | Support | Car | Seats a car | Max height m | Max speed m/s | Run a month | Reliability % | Wear | Research tier | b_e, b_i, b_n |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| M33 | toboggan_run | Mountain Toboggan | $24 | $0.6 | $180 | 2 | 14 | 18 | $32 | 95 | 2 | 1 | 0.2, 0, 0 |
| M34 | treetop_cycles | Treetop Cycles | $38 | $1.1 | $260 | 2 | 16 | 19 | $52 | 94 | 3 | 2 | 1.2, 0, 0.1 |
| M35 | steeple_chase | Hedge Gallop | $30 | $0.9 | $340 | 4 | 22 | 22 | $46 | 93 | 3 | 2 | 0.2, 0, 0 |
| M36 | soapbox_derby | Soapbox Derby | $28 | $0.7 | $240 | 2 | 12 | 20 | $44 | 92 | 3 | 2 | 1, 0.6, 0.5 |
| M37 | dragon_family | Dragon Coaster | $30 | $0.9 | $300 | 2 | 18 | 20 | $54 | 91 | 3 | 2 | 0.2, 0, 0 |
| M38 | sidecar_coaster | Sidecar Coaster | $45 | $1.1 | $420 | 2 | 28 | 30 | $80 | 90 | 3 | 3 | 1.4, 0.6, 0.2 (now 2.0, 1.0, 0.2) |
| M39 | swing_boats | Sky Longboats | $46 | $1.2 | $400 | 4 | 22 | 22 | $68 | 89 | 3 | 3 | 1.2, 0, 0.1 |
| M40 | bamboo_rapids | Bamboo Slide | $38 | $0.9 | $500 | 6 | 18 | 20 | $70 | 88 | 3 | 3 | 0.7, 0, 0 |
| T29 | floorless_coaster | Floorless Coaster | $56 | $1.3 | $700 | 4 | 56 | 36 | $100 | 90 | 3 | 3 | 0, 0, 0.2 |
| T30 | blade_coaster | Blade Coaster | $60 | $1 | $300 | 2 | 46 | 33 | $90 | 89 | 3 | 4 | 0.6, 0.5, 0.3 |
| T31 | superbike_coaster | Superbike Coaster | $68 | $1.1 | $620 | 4 | 40 | 36 | $120 | 88 | 4 | 3 | 1.95, 1.2, 0.2 (now 1.95, 2.2, 0.2) |
| T32 | pipeline_coaster | Pipeline Coaster | $64 | $1.3 | $600 | 4 | 48 | 34 | $110 | 87 | 3 | 4 | 0.9, 0.9, 0 |
| T33 | twin_spike | Twin Spike Shuttle | $72 | $1.2 | $820 | 4 | 60 | 40 | $130 | 86 | 4 | 3 | 3.6, 2.2, 0.7 |
| T34 | trapdoor_coaster | Trapdoor Coaster | $62 | $1.3 | $900 | 4 | 80 | 42 | $120 | 85 | 4 | 4 | 3.3, 2.1, 1.2 |
| T35 | somersault_coaster | Somersault Coaster | $60 | $1.2 | $740 | 4 | 50 | 34 | $110 | 84 | 3 | 3 | 2.4, 2, 1.8 |
| T36 | storm_launch | Multi Launch Coaster | $72 | $1.2 | $850 | 4 | 60 | 40 | $140 | 84 | 4 | 4 | 1.5, 1, 0.2 |
| T37 | backwards_coaster | Moonwalk Coaster | $56 | $1.2 | $680 | 4 | 56 | 36 | $105 | 82 | 3 | 3 | 2.2, 1.5, 0.1 |
| T38 | giga_coaster | Skyline Coaster | $62 | $1.4 | $750 | 4 | 95 | 46 | $150 | 82 | 4 | 4 | 2.4, 0.6, 0 (a_n 0.9) |
| T39 | super_hybrid | Iron Timber Giant | $68 | $1.7 | $800 | 4 | 75 | 41 | $150 | 81 | 4 | 4 | 1.7, 1.1, 0.1 (a_e 1.1) |
| T40 | cloud_coaster | Cloudbreaker Coaster | $80 | $1.5 | $1,000 | 4 | 130 | 57 | $180 | 80 | 5 | 4 | 2.5, 1.2, 0.2 |
