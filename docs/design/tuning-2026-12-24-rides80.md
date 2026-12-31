# Tuning pass: the eighty new rides (2026-12-24)

Written by the game designer on 2026-12-24. The rides are those of RIDES_80. This pass checks their numbers against the 53 rides we had: excitement, intensity, nausea, costs, seats, cycle, reliability and price. The plan of which park offers which ride is in SCENARIOS 29. The short rows are in ROSTER 13.

## 1. What was wrong

The first numbers of RIDES_80 rise in a straight line with the place in each list: the 28th very thrilling ride has intensity 9.40 and nausea 7.52. Guests ride only what fits their intensity and nausea limits (DESIGN 7.3, 7.8). With those numbers:

- The share of guests who may ride falls from about 60% on the first very thrilling ride to 1% on Storm King. Only the daredevils (15%) with a very high nausea limit (10%) may ride it.
- In a game run of the Halfmoon Lagoon save (975 to 1,350 guests, 4.1 below) six of the new rides drew 0 to 81 riders in a month. The old swing tower in the same park drew 76 to 100.
- In the choice model below only one of the 28 very thrilling rides (T5) pays back inside 4 years. The last 14 take 9 to 64 years.
- The top four very thrilling rides cost $66,000 to $75,000, three times the dearest flat ride we had ($22,000), for rides that almost nobody may board.
- Five rides carried fewer than 64 riders a month (frog hoppers, busy bees, snap jaws, gyro rings, sky hook: few seats on a long cycle). A ride that slow cannot hold its 7.4 guest slots and is a poor buy at any price.

The medium list was nearly right. Its upper half (M22 to M32) had nausea of 3.65 to 4.32, which shuts out the 30% of guests with a low nausea limit (3.5). That cost those rides about half their riders.

## 2. How it was checked

Two tools, both in the game designer's scratch folder, not in the repo.

- A choice model in Node. It draws 12,000 guests with the intensity and nausea classes of DESIGN 7.3, lets each make 6 ride choices with the score of DESIGN 7.8 (top 3, chance by score, novelty steps 1, 0.6, 0.35, 0.15, the fit of 0.5 below the lower limit, nausea that builds up and wears off), and counts rides. Distance and wait are left equal for every ride. Each new ride is put alone into a reference park of 16 old rides (carousel, spinning cups, big wheel, haunted house, swing tower, swinging ship, rising ring, free fall tower, a hyper, a wooden and a corkscrew coaster, an inverted coaster, rocket tower, great pendulum, 3D cinema, bumper cars). The model is scaled so that the old rides come out near what the game run shows in a park of about 1,300 guests: the swing tower 92 a month (game 76 to 100), the rising ring 15 (game 11 to 30).
- The game itself, headless. A script loads a park, applies the numbers of a patch to the loaded ride definitions in memory, builds six of the new rides beside the paths (grand carousel, orbit works, tumble bench, thunder claw, crossfire, wishing well), runs the days and counts riders a ride.

Payback counts two incomes. Tickets: riders × the suggested price (90% of the fair price $0.80 + $1.40 × E, ECONOMY 4.2) less the running cost. Guests: each ride adds guest slots (DESIGN 7.4) and so holds more guests in the park. In the game run a guest in the park spends about $5 a month at stalls and shops (the Halfmoon Lagoon ledger: $6,000 to $6,500 a month from food and shops, 1,200 to 1,350 guests), so each slot is counted at $5 a month. Payback is the build cost divided by the two together.

On the same terms the old rides pay back in 9 to 18 months (gentle: carousel 18, spinning cups 13, big wheel 17, haunted house 10, swing tower 9, bumper cars 11) and 25 to 54 months (thrill: rising ring 25, free fall tower 30, rocket tower 52, great pendulum 54). That is the yardstick.

## 3. The rules of this pass

1. Excitement stays as it is: it orders the rides from small to grand, and the price follows from it.
2. Medium intensity rises from 2.80 on M1 to 4.60 on M32, in even steps by place in the list. Three gentle rides that do not feel wild go lower: the grand carousel 2.40, the windmill wheel 2.60, the lantern wheel 3.20.
3. Very thrilling intensity rises from 6.00 on T1 to 7.40 on T28, in even steps. Every very thrilling ride is then open to the keen and the daredevil guests (half of all guests have an upper limit of 7 or more), and the top one is still out of reach for most.
4. Nausea follows the kind of movement, as RIDES_80 asks: straight up and down 0.40 of the intensity, turning in one plane 0.55, several axes at once 0.70. It is capped at 3.00 for medium rides (open to all but the most queasy) and at 4.50 for very thrilling ones. The movement class of each ride is the "Move" column below (d, s, m).
5. Every ride carries at least 64 riders a month. A very thrilling ride carries enough to hold its full guest slots, (50 + 8 × E) / 0.75 a month, where it can. Seats belong to the models and do not change, so the cycle is shortened, and the ride time ("duration_default") with it by the same seconds, so the loading time stays. The ride time stays at least 20 seconds on a straight up and down ride (a drop or a launch is short by nature) and 40 seconds on the others. Three rides with few seats stay below the mark: gyro rings (8 seats, 48 a month), sky hook (6 seats, 57) and propeller (16 seats, 96). "duration_min" comes down where it was above the new ride time.
6. Build cost grows by the same factor from step to step: medium from $5,000 to $20,000, very thrilling from $16,000 to $48,000, and a quarter more for a very thrilling straight up and down ride (few guests get sick on those, so they draw more riders). Then it is held so that the ride pays back at full load in no more than 12 to 22 months (medium) or 25 to 45 months (very thrilling), rising along each list. Full load is the plain model of ECONOMY 14 and tests/sim/rides/test_ride_balance.gd: seats × 480 / cycle riders a month at the suggested price of a new ride. Rounded to $500. One hand set price: the sky hook costs $15,000, not the $10,000 the rule gives, because a ride that cheap with its excitement made five neighbors poor buys.
7. Running cost is 0.75% of the build cost a month, as for the old flat rides (0.67 to 0.86%), rounded to $5.
8. Reliability and wear stay as content-dev set them: 82 to 94%, wear 2 to 5 (the old rides 85 to 99%, wear 1 to 4). The seven last very thrilling rides wear 5 a cycle; that is their running cost in staff time, and it is fair for the grandest rides.

Why not keep the dearer prices: the price a guest pays is set by excitement, and a flat ride holds at most 120 guest slots. With those limits the top four at their first prices ($66,000 to $75,000) would take 6 to 19 years to pay back even with the new intensities.

Full load and real load. At full load most very thrilling rides pay back in 20 to 27 months, a little under the aim of 25 to 45. They do not run full: only part of the guests may ride them, so in the model they carry 10 to 40% of what they could. Their real payback is 19 to 95 months. Raising their prices to reach 25 to 45 at full load would push the top ones past 10 years in a real park, so the price stays at the curve where that is lower.

## 4. Results

4.1 Game run, the same park and the same month before and after. The Halfmoon Lagoon save of qa-tester (s17, June of year 2, about 1,000 guests) with the six new rides built beside the paths. Days 2 to 10 after the build, one game month. Old rides kept their numbers. The "after" run used an earlier draft of this pass, the same as the final numbers except nausea 3.50 on the thunder claw and the crossfire (final 4.42 and 4.50) and the build costs, which do not change riders.

| Ride | Riders, first numbers | Riders, this pass |
|---|---|---|
| grand_carousel | 81 | 90 |
| tumble_bench | 58 | 71 |
| orbit_works | 1 | 8 |
| thunder_claw | 0 | 12 |
| crossfire | 13 | 38 |
| wishing_well | 12 | 27 |
| All six | 165 | 246 |
| The three old swing towers (unchanged) | 274 | 260 |
| Guests at the end | 1,350 | 1,402 |

The six new rides drew half as many riders again. The old rides lost little. The orbit works drew few riders in both runs; it was placed on the second try at the far edge of the paths, so this is its spot, not its numbers. The game run is short and has one seed; it shows the direction, the model gives the size.

4.2 The model, all sixty rides. Payback before and after, in months, with tickets and guests counted as in section 2 (yardstick: old gentle rides 9 to 18, old thrill rides 25 to 54).

- Medium, before: 11 to 57 months; the upper half (M22 to M32) 27 to 57, because its nausea shut out the queasy guests.
- Medium, after: 7 to 25 months. At full load 10 to 21. They are a little quicker than the old gentle rides, which is right for the bigger, newer rides that a beginner buys first.
- Very thrilling, before: 33 months for T5, all others 49 months or more, ten of them 25 years or more (Storm King 30 years).
- Very thrilling, after: 19 to 95 months, most 28 to 66. At full load 18 to 37. The straight up and down rides (snap jaws, sky hook, lava launcher, double blast, wishing well, sky needle) draw more guests because few get sick on them. Storm King, the grand prize, pays back slowest (95 months) because only about three guests in ten may ride it.

4.3 A ride for every budget. Flat rides now cost $3,000 to $57,500 in small steps: 20 below $10,000, 11 from $10,000 to $15,000, 7 from $15,000 to $20,000, 4 or 5 in each $5,000 step to $45,000, then the Sky Needle at $57,500. The big tracked rides cover $50,000 to $75,000.

4.4 No ride beats all others. In the model no ride has more excitement, a lower price and a faster payback than all the rest. Where one ride beats a neighbor on all three, the two serve different guests or differ by a few dollars: medium neighbors one step apart, the rodeo bulls (16 seats, so cheap at $7,000, but it carries only 64 a month), and the sky hook over the very thrilling rides T3 to T7 that spin and make guests sick. The first very thrilling ride costs a little less than the last medium one and pays back about as fast, so the step from medium to very thrilling is a choice of audience, not a better deal.

4.5 The balance test. tests/sim/rides/test_ride_balance.gd passes with these numbers: "Ran 2 tests in 1 files: 2 passed, 0 failed." Its table of outliers names no new ride. It names two old ones, the bumper boats (40 riders a month, 61 months at full load) and the mini golf (32 riders a month), which this pass did not touch. Later the same day, with the lead's leave, the bumper boats got a cycle of 90 s (was 120) and a default ride time of 60 s (was 90), so the boats load for 30 s and turn over a third faster.

## 5. The changes, flat rides

These numbers are in data/rides now. Move: d straight up and down, s one plane, m several axes. Ride s is the new "duration_default". "Riders a month, model" is with the final numbers in the reference park of about 1,300 guests. Excitement does not change.

| No | Ride | Move | Seats | I | N | Cycle s (ride s) | Riders a month, full | Build $ | Run $ a month | Payback full, months | Riders a month, model | Payback in the model, before > after |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| M1 | frog_hoppers | d | 8 | 2.80 | 1.12 | 90 > 60 (30) | 64 | 5,000 > 3,000 | 50 > 25 | 10.9 | 48 | 21 > 7 |
| M2 | busy_bees | s | 12 | 2.88 > 2.86 | 1.44 > 1.57 | 100 > 90 (60) | 64 | 5,000 > 3,500 | 55 > 25 | 12.4 | 48 | 14 > 8 |
| M3 | tugboat_rock | m | 16 | 2.97 > 2.92 | 2.38 > 2.04 | 100 (70) | 76 | 5,500 > 4,000 | 55 > 30 | 11.7 | 57 | 11 > 8 |
| M4 | rolling_barrels | m | 16 | 3.05 > 2.97 | 2.44 > 2.08 | 100 (70) | 76 | 6,000 > 4,500 | 60 > 35 | 13.0 | 57 | 12 > 9 |
| M5 | umbrella_whirl | m | 16 | 3.14 > 3.03 | 2.51 > 2.12 | 100 (70) | 76 | 6,000 > 4,500 | 65 > 35 | 12.8 | 57 | 12 > 9 |
| M6 | caterpillar_dash | s | 20 | 3.22 > 3.09 | 1.61 > 1.70 | 110 (80) | 87 | 6,500 > 5,500 | 65 > 40 | 13.3 | 65 | 11 > 9 |
| M7 | music_box | s | 16 | 3.30 > 3.15 | 1.65 > 1.73 | 100 (80) | 76 | 7,000 > 5,000 | 70 > 40 | 13.5 | 57 | 14 > 9 |
| M8 | flying_carpet | s | 20 | 3.39 > 3.21 | 1.70 > 1.77 | 110 (90) | 87 | 7,500 > 6,000 | 75 > 45 | 13.8 | 65 | 13 > 10 |
| M9 | jellyfish_drift | s | 16 | 3.47 > 3.26 | 1.74 > 1.79 | 100 (60) | 76 | 8,000 > 5,500 | 75 > 40 | 14.3 | 57 | 16 > 10 |
| M10 | moon_hopper | s | 18 | 3.55 > 3.32 | 1.78 > 1.83 | 110 (80) | 78 | 8,500 > 6,000 | 80 > 45 | 15.0 | 59 | 16 > 11 |
| M11 | balloon_rise | s | 24 | 3.64 > 3.38 | 1.82 > 1.86 | 120 (90) | 96 | 9,000 > 7,500 | 80 > 55 | 14.9 | 72 | 13 > 11 |
| M12 | kraken_tubs | m | 24 | 3.72 > 3.44 | 2.98 > 2.41 | 120 (80) | 96 | 9,500 > 8,000 | 85 > 60 | 15.8 | 72 | 14 > 12 |
| M13 | snow_sleds | s | 24 | 3.81 > 3.50 | 1.91 > 1.93 | 130 (90) | 88 | 10,500 > 7,500 | 90 > 55 | 15.9 | 66 | 17 > 12 |
| M14 | windmill_wheel | s | 20 | 3.89 > 2.60 | 1.95 > 1.43 | 150 (120) | 64 | 11,000 > 5,500 | 90 > 40 | 15.4 | 48 | 26 > 12 |
| M15 | dragon_chase | s | 24 | 3.97 > 3.61 | 1.99 | 120 (90) | 96 | 11,500 > 9,000 | 95 > 70 | 16.8 | 72 | 17 > 13 |
| M16 | clockwork_whirl | s | 24 | 4.06 > 3.67 | 2.03 > 2.02 | 120 (90) | 96 | 12,000 > 9,000 | 100 > 70 | 16.5 | 72 | 18 > 13 |
| M17 | airship_swing | m | 24 | 4.14 > 3.73 | 3.31 > 2.61 | 120 (90) | 96 | 13,000 > 9,500 | 100 > 70 | 17.1 | 72 | 24 > 13 |
| M18 | hula_disc | m | 28 | 4.23 > 3.79 | 3.38 > 2.65 | 120 (90) | 112 | 13,500 > 10,500 | 105 > 80 | 15.9 | 84 | 23 > 12 |
| M19 | big_beat | d | 24 | 4.31 > 3.85 | 1.72 > 1.54 | 120 (90) | 96 | 14,000 > 10,000 | 110 > 75 | 17.6 | 72 | 20 > 14 |
| M20 | whale_tail | s | 24 | 4.39 > 3.90 | 2.19 > 2.15 | 120 (90) | 96 | 15,000 > 10,000 | 110 > 75 | 17.3 | 72 | 21 > 14 |
| M21 | grand_carousel | s | 48 | 4.48 > 2.40 | 2.24 > 1.32 | 120 (90) | 192 | 15,500 > 12,000 | 115 > 90 | 9.7 | 106 | 17 > 12 |
| M22 | comet_swings | m | 32 | 4.56 > 4.02 | 3.65 > 2.81 | 120 (90) | 128 | 16,000 > 13,000 | 120 > 100 | 16.3 | 96 | 33 > 14 |
| M23 | flower_power | m | 24 | 4.65 > 4.08 | 3.72 > 2.86 | 120 (90) | 96 | 17,000 > 11,000 | 120 > 85 | 18.4 | 72 | 38 > 15 |
| M24 | rodeo_bulls | m | 16 | 4.73 > 4.14 | 3.78 > 2.90 | 120 (90) | 64 | 17,500 > 7,000 | 125 > 55 | 17.0 | 48 | 56 > 14 |
| M25 | deep_dive | m | 24 | 4.81 > 4.19 | 3.85 > 2.93 | 120 (90) | 96 | 18,500 > 12,000 | 125 > 90 | 19.3 | 72 | 43 > 16 |
| M26 | beetle_bowl | m | 20 | 4.90 > 4.25 | 3.92 > 2.98 | 120 (90) | 80 | 19,000 > 9,500 | 130 > 70 | 17.9 | 60 | 53 > 15 |
| M27 | dock_crane | m | 24 | 4.98 > 4.31 | 3.98 > 3.00 | 130 (90) | 88 | 20,000 > 11,000 | 135 > 85 | 18.8 | 58 | 53 > 17 |
| M28 | half_pipe_surf | m | 24 | 5.06 > 4.37 | 4.05 > 3.00 | 120 (90) | 96 | 21,000 > 12,500 | 135 > 95 | 19.4 | 58 | 52 > 18 |
| M29 | storm_chasers | m | 24 | 5.15 > 4.43 | 4.12 > 3.00 | 130 (90) | 88 | 21,500 > 11,500 | 140 > 85 | 19.1 | 62 | 57 > 17 |
| M30 | lantern_wheel | s | 40 | 5.23 > 3.20 | 2.62 > 1.76 | 180 (150) | 106 | 22,500 > 15,000 | 145 > 115 | 20.8 | 80 | 27 > 17 |
| M31 | gravity_garden | m | 36 | 5.32 > 4.54 | 4.26 > 3.00 | 130 (90) | 132 | 23,000 > 19,000 | 145 | 20.9 | 65 | 44 > 24 |
| M32 | orbit_works | m | 48 | 5.40 > 4.60 | 4.32 > 3.00 | 150 (120) | 153 | 24,000 > 20,000 | 150 | 18.4 | 65 | 46 > 25 |
| T1 | snap_jaws | d | 8 | 6.30 > 6.00 | 2.52 > 2.40 | 110 > 50 (20) | 76 | 14,000 > 11,500 | 100 > 85 | 22.3 | 57 | 67 > 19 |
| T2 | gyro_rings | m | 8 | 6.41 > 6.05 | 5.13 > 4.24 | 120 > 80 (40) | 48 | 14,500 > 7,000 | 110 > 55 | 21.0 | 18 | 120 > 27 |
| T3 | twin_hammers | s | 16 | 6.53 > 6.10 | 3.27 > 3.36 | 140 > 90 (40) | 85 | 16,000 > 15,000 | 120 > 115 | 25.8 | 33 | 56 > 33 |
| T4 | scorpion_sting | m | 20 | 6.64 > 6.16 | 5.31 > 4.31 | 130 > 80 (40) | 120 | 17,000 > 18,000 | 135 | 20.6 | 18 | 70 > 39 |
| T5 | tumble_bench | s | 28 | 6.76 > 6.21 | 3.38 > 3.42 | 120 > 105 (65) | 128 | 18,500 > 19,000 | 145 | 19.9 | 44 | 33 > 28 |
| T6 | cyclone_disc | m | 28 | 6.87 > 6.26 | 5.50 > 4.38 | 130 > 103 (63) | 130 | 20,500 > 19,500 | 155 > 145 | 19.5 | 30 | 49 > 34 |
| T7 | thunder_claw | m | 24 | 6.99 > 6.31 | 5.60 > 4.42 | 150 > 87 (57) | 132 | 22,000 > 20,500 | 165 > 155 | 19.8 | 29 | 105 > 36 |
| T8 | sky_hook | d | 6 | 7.10 > 6.36 | 3.55 > 2.54 | 150 > 50 (20) | 57 | 24,000 > 15,000 | 180 > 115 | 36.6 | 43 | 2400 > 33 |
| T9 | red_planet | m | 32 | 7.22 > 6.41 | 5.78 > 4.49 | 130 > 114 (104) | 134 | 26,000 > 22,000 | 190 > 165 | 20.1 | 30 | 76 > 37 |
| T10 | mantis_strike | m | 24 | 7.33 > 6.47 | 5.86 > 4.50 | 140 > 85 (65) | 135 | 28,000 > 23,000 | 200 > 175 | 20.8 | 29 | 141 > 39 |
| T11 | lava_launcher | d | 16 | 7.45 > 6.52 | 2.98 > 2.61 | 130 > 56 (46) | 137 | 30,000 | 210 > 225 | 27.2 | 86 | 74 > 28 |
| T12 | viper_pit | m | 30 | 7.56 > 6.57 | 6.05 > 4.50 | 150 > 104 (74) | 138 | 32,000 > 25,000 | 220 > 190 | 21.3 | 28 | 142 > 43 |
| T13 | propeller | m | 16 | 7.68 > 6.62 | 6.14 > 4.50 | 120 > 80 (40) | 96 | 34,500 > 26,000 | 235 > 195 | 33.6 | 29 | 392 > 60 |
| T14 | double_blast | d | 24 | 7.79 > 6.67 | 3.12 > 2.67 | 110 > 81 (51) | 142 | 36,500 > 34,000 | 245 > 255 | 28.2 | 87 | 99 > 31 |
| T15 | whirlwind_tower | s | 24 | 7.91 > 6.73 | 6.33 > 3.70 | 130 > 80 (40) | 144 | 39,000 > 28,500 | 255 > 215 | 22.0 | 28 | 262 > 49 |
| T16 | crossfire | m | 40 | 8.02 > 6.78 | 6.41 > 4.50 | 150 > 133 (103) | 144 | 41,500 > 29,500 | 265 > 220 | 22.6 | 28 | 145 > 50 |
| T17 | ice_breaker | s | 40 | 8.14 > 6.83 | 4.07 > 3.76 | 110 (80) | 174 | 44,000 > 30,500 | 280 > 230 | 18.5 | 27 | 112 > 52 |
| T18 | nova_wheel | m | 36 | 8.25 > 6.88 | 6.60 > 4.50 | 140 > 117 (67) | 147 | 46,500 > 32,000 | 290 > 240 | 23.2 | 28 | 200 > 55 |
| T19 | wishing_well | d | 20 | 8.37 > 6.93 | 3.35 > 2.77 | 110 > 64 (34) | 150 | 49,500 > 41,500 | 300 > 310 | 30.3 | 84 | 261 > 38 |
| T20 | canyon_swing | s | 24 | 8.48 > 6.99 | 4.24 > 3.84 | 150 > 76 (46) | 151 | 52,000 > 34,500 | 310 > 260 | 23.6 | 27 | 598 > 60 |
| T21 | firebird | m | 32 | 8.60 > 7.04 | 6.88 > 4.50 | 120 > 101 (61) | 152 | 54,500 > 36,000 | 320 > 270 | 24.1 | 26 | 261 > 64 |
| T22 | clockwork_titan | s | 32 | 8.71 > 7.09 | 6.97 > 3.90 | 130 > 101 (61) | 152 | 57,500 > 37,500 | 335 > 280 | 24.8 | 25 | 381 > 66 |
| T23 | meteor_strike | m | 36 | 8.83 > 7.14 | 7.06 > 4.50 | 130 > 112 (72) | 154 | 60,500 > 39,000 | 345 > 295 | 25.4 | 25 | 318 > 70 |
| T24 | sea_serpent_spin | m | 40 | 8.94 > 7.19 | 7.15 > 4.50 | 140 > 123 (73) | 156 | 63,000 > 41,000 | 355 > 310 | 26.0 | 24 | 333 > 77 |
| T25 | black_hole | m | 40 | 9.06 > 7.24 | 7.25 > 4.50 | 130 > 122 (82) | 157 | 66,000 > 42,500 | 365 > 320 | 26.4 | 23 | 301 > 80 |
| T26 | tesla_coils | m | 40 | 9.17 > 7.30 | 7.34 > 4.50 | 130 > 121 (81) | 158 | 69,000 > 44,000 | 380 > 330 | 26.7 | 23 | 348 > 84 |
| T27 | sky_needle | d | 36 | 9.29 > 7.35 | 3.72 > 2.94 | 150 > 108 (78) | 160 | 72,000 > 57,500 | 390 > 430 | 35.9 | 74 | 774 > 56 |
| T28 | storm_king | s | 64 | 9.40 > 7.40 | 7.52 > 4.07 | 150 (120) | 204 | 75,000 > 48,000 | 400 > 360 | 21.1 | 22 | 361 > 95 |

## 6. Tracked rides

The eight medium and four very thrilling tracked rides whose files exist have prices close to the old types of their size (track $24 to $68 a piece, cars $180 to $700). Their ratings come from the track the player builds, so only the type offsets matter here. Two are out of line:

- sidecar_coaster: b_e 2.0 and b_i 1.0 are those of the launched coaster, a thrill type. A layout that rates 4 to 5 on another medium type rates 6 here. Proposed: b_e 1.4, b_i 0.6.
- superbike_coaster: b_i 2.2 is the highest intensity offset of any type (the next is 1.1). Every layout lands near the top of the keen guests' limit and loses the moderate ones. Proposed: b_i 1.2.

The other eight wait for their files: twin_spike, trapdoor_coaster, somersault_coaster, storm_launch, backwards_coaster, giga_coaster, super_hybrid, cloud_coaster. The giga coaster, the super hybrid and the Cloudbreaker should land at $50,000 to $75,000 for a typical layout with its trains, to fill the top of the budget (4.3).


## 7. What is applied and what waits

The lead gave the game designer leave on 2026-12-24 to set these fields of the new flat rides: build and running cost, cycle and duration, excitement, intensity, nausea, wear, reliability and research tier. The numbers of section 5 are in data/rides, set one line at a time. Grand carousel and windmill wheel also allow small riders now (a granted key).

Waiting for the owner of data/coasters: the two offsets of section 6. docs/design/tuning-2026-12-24-rides80.patch.json holds them under "_tracked", by key path inside the file.

## 8. Not modeled

- Distance and waits. In the game a ride far from the paths or with a long queue gets fewer riders. Every ride was treated alike.
- Wear. A shorter cycle runs the ride more often, so it wears faster and needs more inspections. The rides with the shortest cycles wear up to three times as fast a month as before (sky hook, snap jaws).
- Children. Groups bring children who ride only rides with small riders allowed and within their own limits. The grand carousel and the windmill wheel now allow small riders (they are a carousel and a wheel).
- Weather, season and marketing scale all rides alike.
- The game run of 4.1 used a draft without the shorter cycles. A shorter cycle changes riders only where a ride was full, which none of the six was.
