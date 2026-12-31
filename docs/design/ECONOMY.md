# Economy

Design document. Owner: game-designer. Cited as ECONOMY n.

Every number here is a starting value for balance, invented for this game from plausible park economics and the time scale in DESIGN 6. Rules for how money moves are in DESIGN 13; this file holds the amounts.

## 1. Units and display

- Money is stored in whole cents as 64-bit integers. Amounts below are in dollars for reading.
- Display: "$1,234.50". The HUD may shorten large amounts to "$12.3k" and "$1.25M", always with the full value on tap.
- Any formula that yields a fraction of a cent rounds down (toward zero for positive values), unless the formula says otherwise.

## 2. Construction costs

2.1 Rides, stalls, shops, facilities, path items and scenery cost what their ROSTER row says. Ledger categories are in DESIGN 13.2.

2.2 Paths (ledger L22).

| Item | Cost per tile |
|---|---|
| Gravel path | $8 |
| Paved path | $12 |
| Brick path | $15 |
| Boardwalk path | $18 |
| Themed path (any of the 8) | $16 |
| Queue line | $10 |
| Extra for a sloped tile | +$2 |
| Extra for an elevated tile | +$2 per meter from the terrain to the deck |
| Extra for a tunnel tile (DESIGN 5.9) | +$20 |

2.3 Land, terrain and water.

| Item | Cost | Ledger |
|---|---|---|
| Land | the scenario's price per tile, typically $40 to $150 | L24 |
| Terrain | $3 per corner per meter moved, pushed corners included (DESIGN 5.3) | L23 |
| Water | $8 per tile per meter of level change | L23 |
| Ground paint (grass, short grass, sand, dirt, rock) | $2 per owned tile whose paint changes; a tile that already has that paint costs nothing; free in the scenario editor (DESIGN 4.3) | L23 |

2.4 Underground. Track pieces fully below the surface cost × 1.5 and need no supports. Stalls and facilities placed underground cost +$300 each. Ride entrances and exits underground cost +$50 each.

2.5 Tracked rides (ledger L20).

- Length unit: one unit is 4 m of track center line. Each piece's length in units is its center line length / 4 m, rounded to the nearest 0.5. The coaster-engineer computes it per piece definition.
- Piece cost = track price per unit (ROSTER 2.1, or the ride's row) × family multiplier × length units, rounded down to the dollar.

| Family | Multiplier |
|---|---|
| Straight | 1.0 |
| Gentle slope | 1.2 |
| Steep slope | 1.5 |
| Vertical | 2.0 |
| Curve (tight, small, medium, large) | 1.1 |
| Banked curve, banked straight | 1.3 |
| Leaning curve | 1.2 |
| S-bend | 1.2 |
| Helix | 1.4 |
| Vertical loop, corkscrew, inline roll, half loop | 2.5 |
| Chain lift | +0.8 added to the slope's multiplier |
| Launch section | 4.0 |
| Brakes | 1.5 |
| Block brakes | 2.5 |
| Station | 3.0 |
| On-ride photo | 3.0 |
| Water section | 1.5 |

- Supports: support price per meter (ROSTER 2.1) × height in meters from the terrain to the rail at the piece's middle × length units, rounded down to the dollar. Pieces over water measure to the water surface. Underground pieces have no supports.
- Vehicles: car price × cars per train × trains, charged when trains or cars are added.
- Ride entrance $150, ride exit $100.

Rough totals for typical layouts:

| Layout | Track | Supports | Vehicles | Total |
|---|---|---|---|---|
| Junior coaster, 80 units, 9 m lift, 4 cars | about $2,100 | about $250 | $1,000 | about $3,600 |
| Looping coaster, 250 units, 40 m lift, 1 train of 6 | about $14,700 | about $3,000 | $3,000 | about $21,000 |
| Hyper coaster, 412 units, 64 m lift, 2 trains of 7 | about $29,500 | about $8,900 | $9,800 | about $48,500 |

The Total column also includes the ride entrance and exit ($250).

2.6 Scenario-placed items. Trees and scenery the scenario placed can be removed for free and refund nothing. Rides and stalls the scenario placed refund 25% of their ROSTER build cost when demolished.

## 3. Demolition and undo refunds

| What is demolished | Refund (ledger L16) |
|---|---|
| A ride (track, supports, trains, entrance, exit) that has never been Open | 100% of what was paid |
| A stall, shop or facility that has never made a sale | 100% |
| A path, path item or scenery item built today or yesterday (game days) | 100% |
| Any other ride, track piece, train or car, stall, shop or facility | 50% of what was paid |
| Any other path, path item or scenery | 25% |
| Terrain, water and ground paint edits | nothing; editing back costs again |
| Land | cannot be sold |

Undo follows DESIGN 21.2: 100% back for an undone build, the exact refund charged back for an undone demolish.

## 4. Prices and fair value

4.1 Limits.

| Price | Range | Step |
|---|---|---|
| Ride ticket | $0.00 to $40.00 | $0.10 |
| Food, drink, shop item | $0.00 to $40.00 | $0.10 |
| Entrance fee | $0.00 to $100.00 | $0.50 |
| Restroom fee | $0.00 to $10.00 | $0.10 |

Guest money scale. In the first review the honest ride capacity per month (DESIGN 9.6) showed that parks earned too little for their build costs. Every guest-facing money amount was doubled: fair prices, item prices and stock costs, guest cash, the cash machine and the cash thresholds in DESIGN 7.7 and 7.17. Build costs, running costs, wages, research, marketing and loans did not change.

4.2 Fair ride price. F_ride = $0.80 + $1.40 × E_app, where E_app is the ride's appeal excitement (RATINGS 13). In cents with E_app in hundredths: F_ride = 80 + (140 × E_app_h) / 100, integer division. In parks with admission "Both", F_ride is halved (integer division), because guests also paid at the gate. A guest refuses when price > F_ride × τ / 100 (DESIGN 7.9).

| E_app | 1.50 | 3.00 | 5.00 | 7.00 | 9.00 |
|---|---|---|---|---|---|
| F_ride | $2.90 | $5.00 | $7.80 | $10.60 | $13.40 |
| F_ride with "Both" | $1.45 | $2.50 | $3.90 | $5.30 | $6.70 |

Because E_app falls with age (RATINGS 13), an old ride supports a lower price. This is how guests "refuse a ride they think costs too much for its excitement and age".

4.3 Fair entrance value. F_entry = $10.00 + $0.50 × the sum over open rides of min(E_app, 8.00), capped at $100.00. In cents: 1,000 + (50 × sum of capped E_app_h) / 100. In parks with admission "Both", F_entry is halved. Recomputed at every second boundary (DESIGN 6.2) and kept. Examples: an empty park is worth $10.00 at the gate ($5.00 with "Both"); 12 open rides with an average E_app of 3.50 give $10.00 + $0.50 × 42 = $31.00, or $15.50 with "Both".

4.4 Fair item price.
- Food and drink: F_item = base price (ROSTER 7) × (0.8 + 0.2 × weather weight (DESIGN 16.5)), rounded down to the cent. A soft drink (base $3.60) at 30 °C: $3.60 × 1.2 = $4.32. At 5 °C: $3.60 × 0.88 = $3.16.
- Souvenirs, park map, ride photo: F_item = base price.
- Hat and sunglasses on a sunny day of 24 °C or more: base × 1.2.
- Umbrella while raining: base × 1.3.
- Restroom fee: fair value $1.00. Guests always use the restroom; a fee above $1.00 × τ / 100 only costs happiness (T67).

4.5 Suggested price and starting prices. Every price panel has a "Suggest" button that sets the price to 90% of the current fair value (F_ride, F_entry or F_item, each for this park's admission mode), rounded down to the price step. Starting prices use the same value:
- a new ride starts at its suggested price when it is placed (flat rides) or first passes its test (tracked rides), unless the player already set one (DESIGN 9.7);
- a new stall or shop starts each item at its suggested price on the day it is built;
- a scenario's entrance fee starts at the suggested fee for its starting park (DESIGN 13.1), except rescue scenarios (SCENARIOS).
Since τ is at least 90, every guest accepts a suggested price on the day it is set. Examples in a "Both" park: a new carousel (E 1.60, E_app 1.76) has F_ride $3.26 / 2 = $1.63 and starts at $1.40, which a guest with τ = 90 accepts up to $1.46; an empty park has F_entry $5.00, so its fee starts at $4.50. In an "Entrance only" park an empty park's fee starts at $9.00.

The ROSTER Price column is the suggested price for a "Rides only" park, for reference.

## 5. Guest money

5.1 Guest cash at arrival is set per scenario (SCENARIOS). Typical ranges: $60 to $140 early, $100 to $300 late.

5.2 Expected spending per visit in a small park with ride prices (for checking balance, not a rule):

| Spend | Count per visit | Typical price | Total |
|---|---|---|---|
| Rides | 5 to 7 | $4.20 | $21 to $29 |
| Food | 2 | $4.80 | $9.60 |
| Drinks | 2 | $3.20 | $6.40 |
| Souvenir or map | 0 to 1 | $4.50 | $0 to $4.50 |
| Total | | | about $37 to $50 |

A guest at the bottom of a $60 to $140 range can afford a full visit and will look for a cash machine near the end.

## 6. Running costs

- Rides, stalls, shops and facilities: the monthly amount in their ROSTER row. Tracked rides: base + per car amount × cars in service (all cars of all trains).
- Charged daily in 8 parts (DESIGN 13.3). Rides only on days they end Open; stalls, shops and facilities every day they exist.
- Ledger L25 for rides, L26 for stalls, shops and facilities.

## 7. Staff

| Staff | Hiring fee | Wage per month at level 1 | Level 2 wage | Level 3 wage |
|---|---|---|---|---|
| Handyman | $50 | $120 | $150 | $210 |
| Mechanic | $50 | $200 | $230 | $290 |
| Security guard | $50 | $150 | $180 | $240 |
| Entertainer | $50 | $140 | $170 | $230 |

Training fee: $300 from level 1 to 2, $600 from level 2 to 3 (ledger L29). Wages are charged daily (DESIGN 13.3, ledger L28).

## 8. Research

| Funding | Points per day (DESIGN 15.1) | Cost per month |
|---|---|---|
| None | 0 | $0 |
| Low | 12 | $150 |
| Normal | 24 | $300 |
| High | 40 | $550 |

At Normal funding a tier 1 item (200 points) takes 9 days (about one month), a tier 4 item (720 points) 30 days (under four months). Ledger L31.

## 9. Loans

- Each scenario sets starting loan, maximum loan and annual rate. Typical rates: 5% to 11%. Sandbox default: maximum $50,000 at 6%.
- Borrow and repay in steps of $1,000.
- Interest at each month end = (balance in cents × rate in basis points + 60,000) / 120,000, integer division (DESIGN 13.5). Example: $20,000 at 6% is (2,000,000 × 600 + 60,000) / 120,000 = 10,000 cents = $100.00 per month.

## 10. Marketing

10.1 Campaigns (DESIGN 14).

| Campaign | Minimum cost per month | Rate per guest slot per month | Arrival boost | Length |
|---|---|---|---|---|
| Park advertising | $400 | $1.00 | +0.25 | 1 to 4 months |
| Ride advertising | $250 | $0.60 | +0.10 | 1 to 4 months |
| Free entry vouchers | $200 | $0.50 | +0.20 | 1 to 3 months |
| Free ride vouchers | $150 | $0.35 | +0.12 | 1 to 3 months |
| Food vouchers | $120 | $0.30 | +0.08 | 1 to 3 months |

Cost per month = the larger of the minimum and the rate × G_cap when the campaign starts, rounded down to the dollar, fixed for the campaign (DESIGN 14.2). A small park pays about the minimum: at G_cap 411 (14.1) park advertising costs $411. A big park pays more: at G_cap 1,170 (14.2) it costs $1,170. The boost is a share of arrivals, so its value grows with the park; the rate makes the cost grow with it too. Park advertising then returns about 1.7 to 1 in a small park and about 2.5 to 1 in a big one in summer, and about break even in a winter month, so it is a choice and not a must.

The cost of what voucher guests do not pay is not charged; it is simply income not earned.

10.2 f_market = 1 + the sum of the arrival boosts of running campaigns + any VIP effect (DESIGN 7.19, +0.25 or −0.10), clamped to 0.5 to 1.8. With no campaigns and no VIP effect it is 1.0.

## 11. Park value constants

- Land: no value. Owned tiles add nothing to park value, so no objective can be met by the map alone (DESIGN 13.7).
- Ride, stall and facility value: what was paid × max(0.4, 1 − 0.01 × age in months).
- Paths, path items and scenery: 50% of what was paid.
- Objects the scenario placed: at list cost, with the scenario's age (DESIGN 13.7).
- Rough guide for targets: a park value of V needs about 1.2 × V to 1.4 × V spent on building, because rides lose 1% a month and paths and scenery count at half.

## 12. Fireworks

Launch pad: $150 each (ROSTER 11, ledger L22). Each cue in a show costs, per run (ledger L34):

| Effect | Cost per cue |
|---|---|
| Comet | $2 |
| Peony | $3 |
| Crackle | $3 |
| Strobe | $3 |
| Ring | $4 |
| Willow | $4 |
| Palm | $4 |
| Fountain | $1 |

A 60 cue show costs about $180 per run. There are 9.6 nights a year (DESIGN 16.6), so a show run every night costs about $1,730 a year, about $144 a month on average; every 4th night, about $430 a year.

## 13. Starting money by difficulty

Each scenario sets its own numbers (SCENARIOS); these bands guide new scenarios and the scenario editor's presets.

| Difficulty | Starting cash | Starting loan | Maximum loan | Rate | Guest cash |
|---|---|---|---|---|---|
| 1 | $18,000 to $25,000 | $8,000 to $10,000 | $20,000 to $30,000 | 6% | $60 to $140 |
| 2 | $15,000 to $30,000 | $10,000 to $20,000 | $30,000 to $40,000 | 6% to 8% | $70 to $180 |
| 3 | $6,000 to $35,000 | $10,000 to $40,000 | $40,000 to $50,000 | 6% to 9% | $70 to $200 |
| 4 | $2,000 to $50,000 | $20,000 to $50,000 | $45,000 to $80,000 | 7% to 10% | $80 to $220 |
| 5 | $1,500 to $80,000 | $30,000 to $80,000 | $70,000 to $150,000 | 7% to 11% | $80 to $300 |

Rescue and tight money scenarios may sit outside a band on purpose (scenario 5's cash, for example); SCENARIOS says so where it happens. In a "pay off the loan" scenario the maximum loan sits a little above the starting loan, by $6,000 to $12,000, as a cushion for the first winter (DESIGN 20.1, section 16). The loan may sit below the band (scenario 12's $12,000): a pay off scenario's park is built mostly from its starting cash and the loan is what its profit must repay. Anything borrowed from the cushion must be repaid too.

## 14. Sample months (balance check, not rules)

14.1 A small park, admission "Rides only", in May, before Phase 5 (f_night 1.0). Rides, all open 3 to 11 months: carousel, spinning cups, big wheel, swing tower, swinging ship, bumper cars, junior coaster (E 3.50, one train of 4 cars, 8 seats, 82 s cycle). Stalls: burgers, fries, soft drinks, popcorn. 2 restrooms. 2 handymen, 1 mechanic. Research Normal. Loan $10,000 at 6%. All prices at Suggest.

Slots (DESIGN 7.4, the smaller of the table value and half the capacity per month): carousel min(52, 72) = 52; cups min(56, 57) = 56; big wheel min(57, 64) = 57; swing tower min(80, 69) = 69; ship min(82, 64) = 64; bumper cars min(59, 40) = 40; junior coaster min(132, 23) = 23. G_cap = 50 + 52 + 56 + 57 + 69 + 64 + 40 + 23 = 411. (Written before 2026-12-24, when the cap was half the capacity. With three quarters it is: swing tower 80, ship 82, bumper cars 59, junior coaster 34, the rest unchanged, so G_cap = 470 and the park settles near 254 guests. The sample keeps the old numbers below.)

Factors: rating 550 (f_rating 0.75), temperate May at 16 °C (f_season 0.83), spring weather on average (f_weather about 0.87: 30% sunny and 30% partly cloudy at 1.00, 18% overcast at 0.90, 14% light rain at 0.60, 6% heavy rain at 0.35, 2% storm at 0.20). Guests settle near 411 × 0.75 × 0.83 × 0.87 = 222. Visits per month are about guests × 8 / 25 = 71. Rides wanted: 71 × 6 = 426 a month, against a capacity of 144 + 115 + 128 + 139 + 128 + 80 + 46 = 780, so the rides run at about 55% and queues stay short.

| Line | Month |
|---|---|
| Ride tickets (426 rides × about $4.40; guests favor the more exciting rides) | +$1,874 |
| Food (142 × $4.60, the average suggested price of burger, fries and popcorn) | +$653 |
| Drinks (142 × $3.20) | +$454 |
| Ride running costs (30 + 30 + 40 + 60 + 50 + 40 + 50) | −$300 |
| Stall and facility running costs (25 + 20 + 20 + 15 + 2 × 50) | −$180 |
| Stock (142 food × about $1.33 + 142 drinks × $0.60) | −$274 |
| Wages (2 × $120 + $200) | −$440 |
| Research | −$300 |
| Loan interest | −$50 |
| Profit | about +$1,440 |

The player's levers are visible in this table: research is the biggest cost they control, there are no shops, the coaster has one train and gives only 23 slots, and July brings about 37% more guests than May (f_season 1.14 against 0.83). Winter months make little or nothing.

Payback, honestly counted. A month holds 480 s of motion, so a carousel carries at most 144 riders a month. A new $4,500 carousel adds 52 slots, about 28 guests at these factors. Each guest here brings about $13.40 a month ($2,981 / 222), so the carousel adds about $376 a month, less $30 running cost and about $35 of stock: about $310 a month. It pays for itself in about 15 game months (2 hours at 1x, 30 minutes at 4x). A coaster pays back only when it runs enough trains to fill its slots.

14.2 A mid park, "Both", in July, with Phase 5 night (f_night 0.93 on average). 18 rides, all at least 3 months old: a looping coaster (E 5.80) and a wooden coaster (E 6.20), each with 2 trains and 104 slots, and 16 other rides averaging 57 slots. G_cap = 50 + 208 + 912 = 1,170. Rating 650 (0.85), July at 23 °C (f_season 1.04 × 1.1 = 1.14), summer weather (about 0.90), f_night 0.93: about 950 guests and 304 visits a month. 12 stalls and shops, one park advertising campaign, 12 staff, research High, loan $30,000 at 6%. Prices at Suggest: the entrance F_entry = ($10.00 + $0.50 × 60) / 2 = $20.00, so the fee is $18.00; rides average about $2.60.

| Line | Month |
|---|---|
| Entrance (304 × $18.00) | +$5,472 |
| Ride tickets (304 × 6 × about $2.60) | +$4,742 |
| Food and drink (304 × (2 × $4.60 + 2 × $3.20)) | +$4,742 |
| Shops | +$900 |
| Running costs (rides $1,300, stalls and facilities $460) | −$1,760 |
| Stock | −$1,474 |
| Wages (6 handymen, 3 mechanics, 2 guards, 1 entertainer) | −$1,760 |
| Research High | −$550 |
| Marketing (park advertising at G_cap 1,170) | −$1,170 |
| Loan interest | −$150 |
| Profit | about +$8,990 |

In January (2 °C, f_season 0.41, winter weather about 0.82) the same park holds about 310 guests and roughly breaks even. Over a year it makes about $55,000 to $65,000 if park advertising runs only in the summer months. A $21,000 coaster with 2 trains adds about 85 guests in July and about $1,100 a month in summer net of its running cost and stock, about $700 a month averaged over the year: it pays for itself in about 2.5 years. With 1 train its slots fall to about 57 and payback roughly doubles. This is the main reason to research block brakes and run more trains.

## 15. Tuning knobs

The first numbers to change if soak or playtests show a problem:

| Problem | Knob |
|---|---|
| Parks grow too slowly | the guest money scale (fair prices, item prices and guest cash together, × 1.25 to × 1.5), or build costs in ROSTER (all × 0.8), or a longer day (DESIGN 26, question 1) |
| Parks get rich too fast | the $1.40 per E in F_ride, wages, running costs |
| Coasters not worth building | the coaster row of the slot table (DESIGN 7.4), or default trains |
| Guests refuse too much | τ range in DESIGN 7.3, F_ride and F_entry constants |
| Loans too easy | rates per scenario |
| Research too slow | points per day (DESIGN 15.1) or tier costs (DESIGN 15.3) |
| Marketing useless or mandatory | boosts or the rates per guest slot in 10.1 |

## 16. Tuning pass 2026-12-23: a forgiving first winter

The probe bot (SCENARIOS 26.4) played every campaign park for at least a year from the start month, through its first winter. The numbers and the runs are in docs/design/tuning-2026-12-23.md. What it showed:
- A park makes most of its money from May to October. From December to April a 10 to 14 ride park with its stalls and 5 staff loses $100 to $1,300 a month. Over the first winter that adds up to $1,000 to $4,000.
- In the earlier runs three parks (7, 12 and 16) went bankrupt in their third year, after winning. That bot never borrowed more than half its loan room and let cash sit below $0 at month ends while room was left. The new bot borrows like a careful player and keeps about $3,000 in hand, and with a cushion of loan room no park went bankrupt in its first year.
- The cleanliness part of the rating fell to 0 at 0.15 dirt a path tile. A few pieces of vomit in a queue were enough. That took up to 150 points off the rating and, through f_rating, about a fifth of the guests. Change 8 softens it.

Changes, each in the scenario files unless it says otherwise:
1. A loan cushion everywhere. Every park's maximum loan is now at least $6,000 above its starting loan, and in groups A and B at least $12,000, so the first winter can be borrowed through. Changed: 6, Saltmarsh Flats, $24,000 to $30,000; 12, Frostline Lodge, $22,000 to $24,000; 19, Driftwood Delta, $30,000 to $40,000. In a pay off the loan park the cushion must be repaid too, so it softens the winter without making the goal easier (DESIGN 20.1 now allows it; section 13 says so).
2. Rescue parks start with their park and little cash. 5 has $12,000 cash and $20,000 of its $40,000 loan used; 10 has $10,000 and $30,000 of $55,000 at 9%; 15 has $15,000 and $60,000 of $90,000 at 10%. The rides are already built, so the cash is for repairs, staff and a few new rides. Each has $20,000 or more of loan room for the winter. In the first run 15 had $80,000 of room and its cash went below $0 at the end of February and March of Year 2, so it has $10,000 more; its rescue rating is 500, the level the bot held through four months of summer and autumn. 5, Old Gristmill Fair, asks for rating 480 (it was 500): its old rides break down often, the reliability part sits near 0 with one mechanic, and the bot held 487 to 499 from August to December.
3. Park value parks need some profit. Park value counts what was built, so money in hand plus loan room can be turned into value in the first week. The goal now sits above that: 4, Harbor Lights Pier, has $30,000 cash and $20,000 of room for a $45,000 goal (it was $40,000 and $35,000 for $30,000); paths count half and value ages, so the bot turned $37,000 of spending into $34,000 of value; 14, Sunken Garden Works, has $60,000 and $30,000 of room for $100,000 (it was $110,000 and $50,000 for $70,000); 20, Starlight Exposition, keeps $200,000 and $100,000 of room for $280,000 (it was $150,000). Rides lose 1% of their value a month (13.7), so the parks also need building that keeps going.
4. Goal sizes follow the bot, which builds plain parks: each target sits at or under what the bot reached, and a coaster goal is proven by building the coasters on the map (SCENARIOS 26.6). A player with coasters, marketing and good prices wins with room to spare.
5. Clover Meadow is unchanged: no seasons, no loan, the same goal.
6. data/balance/economy.json: guest_atm_min and guest_atm_max are now $80 and $200, as DESIGN 11.6 and ROSTER say. The code already paid these doubled amounts; the data file still had the old $40 to $100.
7. Fixes from building the coaster goals on the maps (tuning file, "Coaster goals"). 3, Pinecone Hollow: the hollow land costs $15 a tile (it was $30), so the land for a second coaster costs about $8,000 and the coaster about the same. 7, Copperbluff Quarry: the goal is 2 coasters of different types at E 3.00 (it was 3); the plateau round the pit holds two of the test layouts and no more. The third milestone, 2 coasters at E 3.00, became a month with $1,000 of profit. 16, Cinderpeak Caldera: the island is wider and the cone narrower, so long coasters fit on the flat ring.

8. Cleanliness (approved 2026-12-23, DESIGN 17.1). The cleanliness part now reaches 0 at 0.5 dirt a path tile (it was 0.15). One sick guest in a queue costs a few points instead of 20 to 30, so the rating swings less and a park with enough handymen keeps most of the 150. The code change is the sim engineer's; the goals above were set with the old, harsher rule, so they only get easier.

9. Ratings that hold (2026-12-24, DESIGN 7.5, 7.6, 7.18 and 17.1). Guests now set out for food and drink in time, crowding starts at 36, cleanliness reaches 0 at 1 piece of dirt a path tile, reliability counts 8 days per 5 rides, and groups stay as long as guests alone. A park run with care now holds a rating of about 580 or more all year (its lowest month in the twelve month runs was 577 to 636; the rescue lines of item 2 were set when it fell to about 500). The rating goals moved with it: 10, Lantern Bay Boardwalk, rescue at 560 (was 520) with 270 guests (was 300), because the bot's six ride park held 589 or more but reached 300 guests in only one month; 15, Thistledown Downs, rescue at 600 (was 500), which the bot wins in October Year 1 with a mechanic per 3 rides and misses with 2; 18, Glassridge Heights, 750 guests at 600 (was 540). 5, Old Gristmill Fair, keeps 480 with 120 pieces of starting litter (was 300); the bot met it at the end of October Year 1.

Not changed: wages, running costs, research costs and the season factor. Tests pin the wages, and the bot shows the winter is survivable with a cushion. If playtests still find the first winter too harsh, the next knob is research cost per month (a player who forgets to lower it pays $300 a month all winter).
