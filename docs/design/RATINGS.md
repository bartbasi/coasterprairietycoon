# Ride ratings model

Design document. Owner: game-designer. Cited as RATINGS n.

This file defines how excitement (E), intensity (I) and nausea (N) come from what a ride does. Every formula and constant here is our own and is a starting value for balance. Type constants live in ROSTER 2.2 and in each ride's ROSTER row; this file uses them by name.

## 1. Scales and storage

| Rating | Range | Meaning |
|---|---|---|
| Excitement E | 0.00 to 10.00 | how much fun the ride is |
| Intensity I | 0.00 to 15.00 | how strong it feels. Above 9.90 no guest will ride (DESIGN 7.3: the highest i_hi is 9.90). |
| Nausea N | 0.00 to 10.00 | how sick it makes riders |

- Every rating is computed in double precision, then rounded half up to hundredths and stored as an integer (6.25 is stored as 625).
- The formulas use only +, −, ×, ÷, min and max. No powers, roots, logarithms or trigonometry. This keeps results identical on every platform that follows IEEE 754 double arithmetic, which Godot's float does.
- If raw intensity exceeds 15.00 it is stored as 15.00 and shown as "15.00+".
- Rating labels for the UI: 0 to 1.99 Low, 2.00 to 3.99 Mild, 4.00 to 5.99 Medium, 6.00 to 7.99 High, 8.00 to 9.99 Very high, 10.00 and up Extreme. The number is always shown next to the label.

## 2. Measured inputs

The coaster-engineer's physics records these for one lap of the first train during the test run, at the middle of the train (DESIGN 10.4). g values are in the rider's frame and are averaged over a 0.25 s moving window before any maximum or minimum is taken, so single-sample spikes do not count.

| Symbol | Unit | Definition |
|---|---|---|
| v_max | m/s | highest speed during the lap |
| v_avg | m/s | L / T |
| g_v_max | g | largest vertical g. 1.0 is sitting still upright. Positive pushes the rider into the seat. |
| g_v_min | g | smallest vertical g. Below 0 lifts the rider out of the seat. |
| g_lat | g | largest absolute sideways g |
| t_air | s | total time with vertical g below 0.2 while speed is above 3 m/s |
| n_drops | count | number of drops. A drop is a descent of at least 4 m from a local high point to the next local low point. A descent ends when the height rises again by more than 1 m. |
| h_max | m | height of the largest drop |
| n_inv | count | number of times the rider's up direction turns from pointing up to pointing down |
| L | m | track length along the center line for one lap, station included |
| T | s | lap time from leaving the station to stopping in it, not counting the station dwell. If T < 1, use 1. |
| v_splash | m/s | highest speed of the middle of the train on a splash pool piece; 0 on a ride without one |

Swinging cars (the suspended coaster) hang free and swing out in turns. Riders feel the swing as the sideways part of the ride, so for them g_lat is the sine of the swing angle plus whatever push is left past the swing. The swing stops at 1.2 radians, so the swing part stays under 0.93 g and a swinging car never shows the lateral warning from the swing alone.

For rides set to more than one lap, L and T are the one-lap values times the lap count. The other inputs are not multiplied. Shuttle rides measure the full out and back run as one lap.

## 3. Helper

sat(x, k) = x / (x + k) for x ≥ 0 and k > 0. It rises from 0 toward 1 and reaches 0.5 at x = k. Every term that could grow without limit goes through sat or min, so every term has a ceiling.

clamp(x, a, b) = min(b, max(a, x)).

## 4. Excitement terms

| Term | Formula | Ceiling | Idea |
|---|---|---|---|
| E1 top speed | 2.0 × sat(v_max, 20) | 2.0 | speed thrills, with less gain per m/s at the top |
| E2 average speed | 1.0 × sat(v_avg, 12) | 1.0 | a ride that keeps its pace is better than one that crawls |
| E3 biggest drop | 1.5 × sat(h_max, 25) | 1.5 | one big drop matters most |
| E4 drop count | 0.12 × min(n_drops, 10) | 1.2 | hills keep it lively |
| E5 airtime | 2.0 × sat(t_air, 4) | 2.0 | floating out of the seat is the best part |
| E6 inversions | 1.6 × sat(n_inv, 3) | 1.6 | the first few inversions count most |
| E7 duration | 1.0 × sat(T, 60) | 1.0 | longer rides are worth more, up to a point |
| E8 lateral fun | 0.6 × min(g_lat, 1.2) / 1.2 | 0.6 | some sideways push is fun |
| E9 pressing g | 0.5 × clamp((g_v_max − 1.5) / 2.0, 0, 1) | 0.5 | a firm valley or loop is fun |
| E10 splash | 0.5 × clamp((v_splash − 5) / 10, 0, 1) | 0.5 | a boat that hits a splash pool fast makes a big splash; at the current's pace it makes none |

E_raw = E1 + E2 + E3 + E4 + E5 + E6 + E7 + E8 + E9 + E10.

## 5. Intensity terms

| Term | Formula | Idea |
|---|---|---|
| I1 positive g | 1.0 × max(0, g_v_max − 1.0) | no ceiling: strong pressing pushes intensity up without limit |
| I2 negative g | 1.0 × max(0, −g_v_min) | no ceiling: being thrown up feels strong |
| I3 lateral g | 1.5 × g_lat | no ceiling: sideways force feels the strongest per g |
| I4 speed | 1.5 × sat(v_max, 25) | ceiling 1.5 |
| I5 inversions | 1.5 × sat(n_inv, 4) | ceiling 1.5 |
| I6 drop | 1.0 × sat(h_max, 40) | ceiling 1.0 |
| I7 extreme forces | 2.0 × X, with X from section 8.1 | no ceiling: forces past what riders take well count again |

I_raw = I1 + I2 + I3 + I4 + I5 + I6 + I7. The force terms have no ceiling on purpose: extreme g pushes intensity past 9.90, where no guest will ride. The final value is capped at 15.00 for display (section 1).

Calibration (December 2026). The first weights (2.0 for I2, 2.5 for I3, no I7) put an ordinary layout of most types 1 to 2 points above its ROSTER 2.2 range. With these weights an ordinary layout lands in its range, and I7 keeps an extreme one too intense to ride: 14.3 still comes out at 15.00+. The check is the pair of built-in designs per coaster type in data/designs/ (section 15).

## 6. Nausea terms

| Term | Formula |
|---|---|
| N1 lateral g | 1.5 × g_lat |
| N2 inversions | 1.5 × sat(n_inv, 3) |
| N3 negative g | 1.0 × max(0, −g_v_min) |
| N4 positive g | 0.5 × max(0, g_v_max − 1.0) |
| N5 duration | 0.5 × sat(T, 90) |

N_raw = N1 + N2 + N3 + N4 + N5. The final value is capped at 10.00.

## 7. Type constants

Each coaster type and each other tracked ride has six constants (ROSTER 2.2 for coasters, the ride rows in ROSTER 3 to 6 for other tracked rides):

- a_E, b_E: excitement multiplier and add
- a_I, b_I: intensity multiplier and add
- a_N, b_N: nausea multiplier and add

They give each type its character: a spinning coaster adds nausea, a stand-up coaster adds intensity, a flying coaster adds excitement for its riding position.

The game reads them from data/coasters/ and data/rides/, and ROSTER 2.2 lists the same values. The December 2026 calibration changed these:

| Type | Changed | Why |
|---|---|---|
| spinning_coaster | b_E 1.5, b_I 0.9, b_N 2.4 | E and N fell short of the range |
| suspended_coaster | b_E 1.2, a_I 0.85, b_N 0.1 | E fell short; the swing now counts as g_lat (section 2) |
| hyper_coaster | b_E 2.4, a_I 1.0, b_I 0.6 | a hyper that fits a normal park rated below a corkscrew coaster |
| launched_coaster | b_E 2.0, b_I 1.0 | as the hyper |
| hybrid_coaster | b_E 1.7, b_I 1.1 | as the hyper |
| outrider_coaster | b_E 1.6, b_I 0.8 | as the hyper |
| vertical_drop_coaster | b_E 1.5, b_I 0.8 | as the hyper |
| flying_coaster | b_E 1.2, b_I 1.1 | as the hyper |
| wild_mouse | b_E 1.0, b_I 0.6, b_N 0.5 | a short tight layout fell short of all three |
| water_coaster | b_E 0.7, a_I 0.85, a_N 0.85 | E short, I and N high |
| chairlift | b_I 0.1 | the wheels are slow, I fell short |
| river_rapids | b_I 1.0, b_N 1.1 | the water slows the rafts before the bends (section 12), so the rough water is in the constants |

Two type fields of the new coasters (RIDES_80) change the ratings. The game designer checks these numbers later.

- "backwards": true (the riders face backwards) adds 0.3 to b_E and 0.4 to b_N, and adds the why line "Riders face backwards" after the best three.
- "seat_spin": true (the seats turn head over heels on their own). Every full turn a seat makes over a lap is a flip, n_flip, worked out from the track alone (TrackRide.seat_flips). Flips count like inversions, with the same saturation, wherever n_inv counts for the rider: E6, N2, the dull factor and the "Plenty of inversions" line use n_inv + n_flip. I5 keeps n_inv alone, since the forces are the track's.

## 8. Factors that cut excitement

8.1 Force factor. Extreme forces make a ride unpleasant, so they cut excitement as well as raising intensity.

X = max(0, g_v_max − 4.5) + 1.5 × max(0, −g_v_min − 1.0) + 2.0 × max(0, g_lat − 1.4)

F_force = max(0.3, 1 − 0.25 × X)

A ride with no extreme force has X = 0 and F_force = 1. The floor of 0.3 keeps a little excitement so the why lines stay readable.

8.2 Short factor. A short ride is worth little whatever it does.

F_short = min(1, T / 35) × min(1, L / 180)

8.3 Dull factor. A ride with no drop of 4 m, no inversion and almost no airtime is dull.

F_dull = 0.6 if h_max < 4 and n_inv = 0 and t_air < 0.3; otherwise 1.0.

Types marked "no dull check" in ROSTER (transport rides, the car ride, the story ride, go-karts) use F_dull = 1.0 always. Their appeal is the view, the scenes or the racing, which their b_E carries.

## 9. Bonuses from scenery, tunnels, water and theme

9.1 Ride tiles. The set of tiles that hold any of the ride's track pieces, stations, entrances and exits (tracked rides), or its footprint, entrance and exit (flat rides). n_ride is the number of those tiles.

9.2 Scenery. The region is every tile within 3 tiles (in both x and y, so a square) of any ride tile, the ride tiles included. Only scenery whose center is in the region and above the terrain surface counts. An item stands on the tile under its center: its own tile when it is one tile, the lower right of its four tiles when it is two tiles wide. Path items (benches, lamps, bins) do not count.
- Story ride scenes. The story ride's show building holds up to five scenes. Each stands on a straight, level piece of at least 3.6 m that is not a station or a lift; when there are more such pieces than five, the five are spread evenly along the track, the same pieces the ride's model draws. Each scene counts as scenery value 3, doubled because it is inside the building (6), on the middle tile of its piece. The player's own scenery cannot stand inside the building (it must keep 4 m over the rail), so it counts as it does anywhere else.
- Each item's value is its scenery value from ROSTER, × 0.25 if it is a wilted garden bed.
- Identical items: within the region, each scenery definition counts its first 6 items at full value and every further item of the same definition at 25%. Items are taken in tile order (row by row, y then x) and, within a tile, in order of item id.
- Each tile's counted total is capped at 12, or 24 for a tile that holds a story ride scene.
- S = the sum of the capped tile totals over the region.
- density d = S / n_ride.
- B_scenery = 1.2 × sat(d, 8).

9.3 Tunnels (tracked rides only). n_tunnel = the number of ride tiles where the track is underground, or where a scenery item marked roof is above the rail within 6 m. Mine train coasters count n_tunnel × 2.

B_tunnel = 0.5 × sat(n_tunnel, 8).

9.4 Water. n_water = the number of ride tiles that are above ground, within 1 tile of a terrain water tile, and whose track or footprint is at most 8 m above that water's level.

B_water = 0.4 × sat(n_water, 10). For the water coaster and every ride in the Water category, B_water is doubled.

9.5 Theme. The theme is judged on the player's own scenery only: S here is the counted scenery value without the story ride scenes, which carry no theme and so never take a theme away from a story ride. For each of the 8 themes, sum the counted scenery value in S that comes from items tagged with that theme. If S ≥ 100 and one theme holds at least 60% of S, the ride is themed: B_theme = 0.3 and the ride panel shows "Themed: {theme}". Otherwise B_theme = 0.

9.6 Total and caps. B = min(B_cap, B_scenery + B_tunnel + B_water + B_theme).

| Ride kind | B_cap |
|---|---|
| Coasters and other tracked rides | 1.5 |
| Story ride (tracked dark ride) | 2.0 |
| Flat rides, shows, walk-throughs, boat hire | 0.8 |

9.7 When it is computed. A ride's bonus is marked dirty when any scenery, roof, terrain water or track tile changes inside its region. Rides are marked at the next second boundary (DESIGN 6.2), and each marked bonus is worked out within the second after it, on tick (ride id mod 20), so many changes at once do not make the game stutter. Until then the ride panel shows the old bonus marked "updating" (DESIGN 22.9). All bonuses are recomputed at each month start. The bonus does not need a new test run.

9.8 Why these limits stop farming. The per-tile cap stops stacking many items on one tile. The identical item rule stops filling the region with copies of the cheapest item. sat makes each extra point worth less. The region is only 3 tiles wide, so scenery far away does nothing. B has a hard cap, so scenery can lift a ride by at most 1.5 (2.0 for the story ride, 0.8 for flat rides), never turn a dull ride into a great one.

9.9 Phase. Before Phase 3, B = 0 for every ride.

## 10. Final assembly for tracked rides

E_core = (E_raw × a_E + b_E) × F_force × F_short × F_dull

E = clamp(E_core + B, 0, 10)

I = clamp(I_raw × a_I + b_I, 0, 15)

N = clamp(N_raw × a_N + b_N, 0, 10)

Round each to hundredths (section 1). These are the ride's ratings until its next test. Age and weather do not change them; they change the appeal value guests use (section 13).

## 11. Why lines

The ride panel lists up to 3 positive lines (the three largest terms or bonuses that pass their threshold, largest first) and every warning that applies. Each line names its number so the player can act on it.

| Id | Shown when | Text |
|---|---|---|
| W01 | E1 ≥ 1.20 | High top speed ({v_max} m/s) |
| W02 | E3 ≥ 0.90 | Big drop ({h_max} m) |
| W03 | E4 ≥ 0.84 | Lots of drops ({n_drops}) |
| W04 | E5 ≥ 0.80 | Strong airtime ({t_air} s) |
| W05 | E6 ≥ 0.80 | Plenty of inversions ({n_inv}) |
| W06 | E7 ≥ 0.55 | A good long ride ({T} s) |
| W07 | B_scenery ≥ 0.40 | Scenery nearby adds excitement |
| W08 | B_tunnel ≥ 0.20 | Tunnels add excitement |
| W09 | B_water ≥ 0.15 | Running close to water adds excitement |
| W10 | B_theme > 0 | Themed: {theme} |
| W11 | E10 ≥ 0.35 | A big splash ({v_splash} m/s) |
| X01 | g_v_max > 4.5 | Vertical forces too high ({g_v_max} g), and for a type with long slope pieces ": use the long slope pieces at the bottom of drops" |
| X02 | g_v_min < −1.0 | Negative g too strong ({g_v_min} g) |
| X03 | g_lat > 1.4 | Lateral forces too high ({g_lat} g) |
| X04 | T < 35 | Ride is too short ({T} s) |
| X05 | L < 180 | Track is too short ({L} m) |
| X06 | F_dull = 0.6 | Nothing much happens: no real drop, no inversion, no airtime |
| X07 | I > 9.90 | Too intense for any guest |
| X08 | 8.80 < I ≤ 9.90 | Only daredevils will ride this |
| X09 | N > 7.50 | Most guests would feel sick |
| X10 | 5.50 < N ≤ 7.50 | Many guests would feel sick |

The panel also shows "Suits about {p}% of guests", where p = 100 × P_I × P_N:
- P_I is the share of guests whose i_hi ≥ I, from the thrill class table in DESIGN 7.3, treating each class's i_hi as uniform over its range.
- P_N is the share of guests whose nausea limit ≥ N, from the nausea class table in DESIGN 7.3.
- Example: I = 6.81 gives P_I = 0.35 × (7.00 − 6.81) / 2.50 + 0.35 + 0.15 = 0.5266. N = 3.41 gives P_N = 1.00. p = 53%.

## 12. Flat rides and other fixed rides

Flat rides, walk-through attractions, shows and boat hire rides take their base values E_def, I_def, N_def from their ROSTER row, then:

- Duration (Timed and Power modes, and Boat hire with the hire time): m_dur = 0.85 + 0.15 × min(2, d / d_def), where d is the set duration and d_def the default. Other modes: m_dur = 1.
- Power (Power mode only, p from 1 to 5, default 3): m_pow = 1 + 0.08 × (p − 3) for excitement; i_pow = n_pow = 1 + 0.12 × (p − 3) for intensity and nausea. Other modes: all three are 1.
- Size options (hedge maze, mini golf) have their own base values per size in ROSTER.

E = clamp(E_def × m_dur × m_pow + B, 0, 10), with B from section 9 and B_cap 0.8.

I = clamp(I_def × i_pow, 0, 15). N = clamp(N_def × n_pow, 0, 10).

Ratings are known as soon as the ride is placed and change only when its settings or its bonus change. No test run is needed.

Tracked rides that are not coasters (go-karts, car ride, story ride, log flume, river rapids, splash boats, miniature railway, monorail, chairlift) use section 10 with their own constants. Go-karts measure the lap of a kart driven at its full speed.

Water rides (log flume, river rapids, splash boats) float on a current. On level water the current pushes a slow boat up to its speed at 1 m/s², and the water brakes a faster boat by 2 m/s² for each m/s it is over the current's speed, at least 4 m/s². A splash pool brakes twice as hard: 4 m/s² per m/s, at least 12 m/s². Real boats lose most of their speed in the water at the foot of a drop, and so a player's first flume works: a boat leaving a 15 m drop at about 17 m/s is down to about 6 m/s after two tiles of level water and takes a small turn calmly (0.2 g sideways). A medium turn right at the foot stays under the lateral warning (0.8 g), and a small turn right at the foot is rough but rideable (1.8 g, I about 6.4). The splash pool's use is the splash: a pool right at the foot of a drop is hit fast and adds E10.

The water coaster's boats ride coaster track and have no current. Its splash pool drags at their hulls instead: 0.05 × v² m/s² while the middle of the train is on the pool. Over the pool's 8 m a boat keeps e^(−0.4) = 0.67 of its speed, so one that hits the water at 15 m/s runs on at about 10 m/s, and no boat ever stops there. The splash counts the same way: v_splash is the fastest the middle of the train ran on the pool, and E10 follows from it.

## 13. Appeal excitement E_app

Guests do not use E directly. They use the appeal value E_app, which falls with age and moves with weather:

E_app = E × age multiplier × weather multiplier, rounded to hundredths.

| Ride age in whole months | Age multiplier |
|---|---|
| 0 to 2 | 1.10 |
| 3 to 11 | 1.00 |
| 12 to 23 | 0.95 |
| 24 to 47 | 0.90 |
| 48 to 95 | 0.82 |
| 96 or more | 0.75 |

| Weather condition (DESIGN 16) | Weather multiplier |
|---|---|
| Open-air ride in light rain | 0.80 |
| Open-air ride in heavy rain or storm | 0.60 |
| Covered ride in any rain | 1.10 |
| Water category ride or water coaster at 26 °C or more | × 1.20 (combines with the rows above) |
| Water category ride or water coaster at 12 °C or less | × 0.70 (combines with the rows above) |
| Anything else | 1.00 |

Before Phase 3 the weather multiplier is 1.00.

E_app is used for: guest ride choice (DESIGN 7.8), fair ride price (ECONOMY 4.2), the entrance fair value (ECONOMY 4.3), ride exit happiness (DESIGN 7.6), the photo chance (DESIGN 11.5) and the ride quality part of the park rating (DESIGN 17.1). The ride panel shows E and E_app side by side with the reason, for example "Guests see 5.90 (ride age 2 years)".

## 14. Worked examples

Values in the tables are rounded to 5 decimals; the final ratings are rounded to 2.

14.1 A gentle junior layout. Junior coaster (ROSTER 2.2: a_E 1.0, b_E 0.2, a_I 0.9, b_I 0.0, a_N 0.8, b_N 0.0). A 9 m lift, four small hills and two turns.

Inputs: L = 320 m, T = 52 s, v_max = 13.0 m/s, v_avg = 6.2 m/s, g_v_max = 2.1, g_v_min = 0.3, g_lat = 0.7, t_air = 0.4 s, n_drops = 4, h_max = 9 m, n_inv = 0. Scenery: n_ride = 60, S = 160, so d = 2.66667. No tunnels, no water, no theme.

| Term | Working | Value |
|---|---|---|
| E1 | 2.0 × 13 / 33 | 0.78788 |
| E2 | 6.2 / 18.2 | 0.34066 |
| E3 | 1.5 × 9 / 34 | 0.39706 |
| E4 | 0.12 × 4 | 0.48000 |
| E5 | 2.0 × 0.4 / 4.4 | 0.18182 |
| E6 | 0 | 0.00000 |
| E7 | 52 / 112 | 0.46429 |
| E8 | 0.6 × 0.7 / 1.2 | 0.35000 |
| E9 | 0.5 × (2.1 − 1.5) / 2.0 | 0.15000 |
| E10 | no splash pool | 0.00000 |
| E_raw | sum | 3.15171 |
| E_core | (3.15171 × 1.0 + 0.2) × 1 × 1 × 1 | 3.35171 |
| B | 1.2 × 2.66667 / 10.66667 | 0.30000 |
| E | 3.35171 + 0.30000 | 3.65 |
| I_raw | 1.1 + 0 + 1.05 + 0.51316 + 0 + 0.18367 + 0 | 2.84683 |
| I | 2.84683 × 0.9 | 2.56 |
| N_raw | 1.05 + 0 + 0 + 0.55 + 0.18310 | 1.78310 |
| N | 1.78310 × 0.8 | 1.43 |

Result: E 3.65 (Mild), I 2.56 (Mild), N 1.43 (Low). Why lines: none of the positive thresholds are reached, which tells the player the ride is pleasant but has no standout feature. Suits about 100% of guests (P_I = 0.15 × (4.50 − 2.56) / 2.00 + 0.85 = 0.99550; P_N = 1.00).

14.2 A good hyper layout. Hyper coaster (section 7: a_E 1.0, b_E 2.4, a_I 1.0, b_I 0.6, a_N 0.9, b_N 0.0). A 64 m lift, a 62 m first drop, eight more camelback hills, a wide turnaround, a lake beside the return run.

Inputs: L = 1,650 m, T = 118 s, v_max = 33.5 m/s (a loss-free 62 m drop gives at most 34.9 m/s; friction and drag take the rest), v_avg = 19.0 m/s, g_v_max = 3.9, g_v_min = −0.7, g_lat = 0.9, t_air = 7.5 s, n_drops = 9, h_max = 62 m, n_inv = 0. Scenery density d = 4.0 (B_scenery 0.40). Water: n_water = 10 (B_water 0.20).

| Term | Working | Value |
|---|---|---|
| E1 | 2.0 × 33.5 / 53.5 | 1.25234 |
| E2 | 19 / 31 | 0.61290 |
| E3 | 1.5 × 62 / 87 | 1.06897 |
| E4 | 0.12 × 9 | 1.08000 |
| E5 | 2.0 × 7.5 / 11.5 | 1.30435 |
| E6 | 0 | 0.00000 |
| E7 | 118 / 178 | 0.66292 |
| E8 | 0.6 × 0.9 / 1.2 | 0.45000 |
| E9 | 0.5 × min(1, 1.2) | 0.50000 |
| E10 | no splash pool | 0.00000 |
| E_raw | sum | 6.93148 |
| X | 0 (3.9 ≤ 4.5, 0.7 ≤ 1.0, 0.9 ≤ 1.4) | F_force = 1 |
| E_core | 6.93148 × 1.0 + 2.4 | 9.33148 |
| B | 0.40 + 0.20 | 0.60000 |
| E | 9.33148 + 0.60000 | 9.93 |
| I_raw | 2.9 + 0.7 + 1.35 + 0.85897 + 0 + 0.60784 + 0 | 6.41681 |
| I | 6.41681 × 1.0 + 0.6 | 7.02 |
| N_raw | 1.35 + 0 + 0.7 + 1.45 + 0.28365 | 3.78365 |
| N | 3.78365 × 0.9 | 3.41 |

Result: E 9.93 (Very high), I 7.02 (High), N 3.41 (Mild). Why lines: "Strong airtime (7.5 s)", "High top speed (33.5 m/s)", "Lots of drops (9)" (the biggest drop, E3 1.06897, is fourth). Suits about 50% of guests (P_I = 0.35 × (8.80 − 7.02) / 1.80 + 0.15 = 0.49611; P_N = 1.00). With the first hyper constants (b_E 0.3, a_I 0.85, b_I 0.0) the same layout gave E 7.83 and, with these weights, I 5.45: a full size hyper now rates near the top of the scale, and a hyper that fits a normal park (the built-in Cloud Nine Express, 24 by 42 tiles) about 7.3.

14.3 A brutal over-intense layout. Steel looping coaster (ROSTER 2.2: a_E 1.0, b_E 0.0, a_I 1.0, b_I 0.0, a_N 1.0, b_N 0.0; ROSTER 2.1: height limit 48 m, top speed 30 m/s). A 48 m lift, a 46 m drop into a tight loop, small-radius banked turns taken far too fast, seven inversions packed together, sharp crests.

Inputs: L = 980 m, T = 74 s, v_max = 29.0 m/s (under the type's 30 m/s, so the test passes; a loss-free 46 m drop gives at most 30.0 m/s), v_avg = 17.5 m/s, g_v_max = 6.4, g_v_min = −1.6, g_lat = 2.3, t_air = 3.2 s, n_drops = 6, h_max = 46 m, n_inv = 7. Some trees: B = 0.20.

| Term | Working | Value |
|---|---|---|
| E1 | 2.0 × 29 / 49 | 1.18367 |
| E2 | 17.5 / 29.5 | 0.59322 |
| E3 | 1.5 × 46 / 71 | 0.97183 |
| E4 | 0.12 × 6 | 0.72000 |
| E5 | 2.0 × 3.2 / 7.2 | 0.88889 |
| E6 | 1.6 × 7 / 10 | 1.12000 |
| E7 | 74 / 134 | 0.55224 |
| E8 | 0.6 × 1.2 / 1.2 | 0.60000 |
| E9 | 0.5 × min(1, 2.45) | 0.50000 |
| E10 | no splash pool | 0.00000 |
| E_raw | sum | 7.12985 |
| X | (6.4 − 4.5) + 1.5 × (1.6 − 1.0) + 2.0 × (2.3 − 1.4) = 1.9 + 0.9 + 1.8 | 4.60000 |
| F_force | max(0.3, 1 − 1.15) | 0.30000 |
| E_core | 7.12985 × 0.3 | 2.13896 |
| E | 2.13896 + 0.20 | 2.34 |
| I_raw | 5.4 + 1.6 + 3.45 + 0.80556 + 0.95455 + 0.53488 + 2.0 × 4.6 | 21.94499 |
| I | min(15, 21.94499) | 15.00, shown "15.00+" |
| N_raw | 3.45 + 1.05 + 1.6 + 2.7 + 0.22561 | 9.02561 |
| N | 9.02561 × 1.0 | 9.03 |

Result: E 2.34 (Mild), I 15.00+ (Extreme), N 9.03 (Very high). Why lines: "Vertical forces too high (6.4 g)", "Negative g too strong (−1.6 g)", "Lateral forces too high (2.3 g)", "Too intense for any guest", "Most guests would feel sick". Suits 0% of guests. The same track elements at sane forces would rate about 7.1 excitement, so the player sees that the layout has the parts but the forces ruin it.

14.4 A short dull ride (extra check for the "short dull ride rates low" rule). Launched coaster (section 7: a_E 1.0, b_E 2.0, a_I 1.0, b_I 1.0). A 120 m flat oval pushed by one launch section.

Inputs: L = 120 m, T = 25 s, v_max = 8.0, v_avg = 4.8, g_v_max = 1.3, g_v_min = 0.8, g_lat = 0.6, t_air = 0, n_drops = 0, h_max = 0, n_inv = 0. No bonus.

E_raw = 0.57143 (E1) + 0.28571 (E2) + 0.29412 (E7) + 0.30000 (E8) = 1.45126. E_core = (1.45126 + 2.0) × 1 × (25/35 × 120/180 = 0.47619) × 0.6 = 0.98607. E = 0.99 (Low). Why lines: "Ride is too short (25 s)", "Track is too short (120 m)", "Nothing much happens: no real drop, no inversion, no airtime".

## 15. Tests the engineers should write

- The four worked examples, input to output, exact to the hundredth.
- sat(0, k) = 0. An all-zero input (L = 0, T raised to 1) gives E = 0, because F_short = 0.
- Monotonic checks: raising g_lat from 1.4 to 2.0 with everything else fixed raises I (by 3.30 with a_I 1: 0.9 through I3, 2.4 through I7) and lowers E.
- The splash: v_splash 13 m/s adds 0.40 to E_raw and shows W11; 4 m/s adds nothing.
- Every built-in design in data/designs/ placed on flat land: the typical one of each type rates inside its range in ROSTER 2.2 with no warning line, the ambitious one at least the low end of the excitement range, under the daredevil line and under the sickness line (tests/track/test_track_designs.gd).
- Water: level water takes a boat from 17 m/s to 5.8 m/s in two tiles; a 15 m drop into a medium turn shows no warning, into a small turn it is rough but under the daredevil line (tests/track/test_track_rides.gd).
- Caps: E never above 10.00 with every input huge; N never above 10.00; I stored never above 15.00.
- Bonus: 100 copies of one 4-value item on separate tiles in the region count as 6 × 4 + 94 × 1 = 118, not 400.
- Flat rides: power 5 on a ride with E_def 4.00, d = d_def, B = 0 gives E = 4.64.
- E_app: E 6.00, age 30 months, light rain, open-air gives 6.00 × 0.90 × 0.80 = 4.32.
