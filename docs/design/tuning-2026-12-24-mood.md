# Why rating and happiness fall from month 3 (2026-12-24)

Written by the sim-engineer for the lead and the game designer. Nothing here is in src or data yet. The numbers wait for the designer's check.

## How it was measured

- One frozen copy of the tree, taken at 03:05. It has the group fix (only members who need something go to the counter, refusal memory at stalls) and the help off a broken ride. It is the same guest code as at 02:15. The copy lives in the scratchpad, not in the repo.
- In the copy, every change to a guest's happiness is booked under its source: each row of the 7.6 table, every thought, ride exits, food and drink, souvenirs and fireworks. Seconds spent waiting for the group are booked apart. Arrivals and leavers are booked too. Each month the booked total equals the measured change of the summed happiness of the guests inside, to the point. The change of the mean splits exactly into the sources plus two flow terms. "Arrivals" is new guests compared with the mean. "Leavers" is guests who left compared with the mean.
- The player is qa's sensible bot: five flat rides, two food stalls, two drink stalls, a restroom, two benches, two bins, two handymen and a mechanic. It uses the suggested prices. The 25-ride park is the prospering bot told to want 25 rides (sandbox, seed 1).
- 12 months each, one run at a time.
- No group buys drinks over and over in these runs. The most drinks any guest bought in a whole visit was 6.

## 1. The rating, part by part

Columns: rating, then happiness (300), ride quality (200), variety (100), cleanliness (150), reliability (100), safety (100), guest flow (50), then guests inside.

| Park | Month | Rating | Happy | Quality | Variety | Clean | Reliab | Safety | Flow | Guests |
|---|---|---|---|---|---|---|---|---|---|---|
| Clover 1 | 2 | 680 | 217 | 19 | 50 | 141 | 100 | 100 | 50 | 164 |
| Clover 1 | 6 | 515 | 164 | 17 | 50 | 68 | 85 | 100 | 50 | 243 |
| Clover 1 | 12 | 505 | 164 | 17 | 50 | 74 | 70 | 100 | 50 | 207 |
| Clover 2 | 2 | 680 | 217 | 19 | 50 | 143 | 100 | 100 | 50 | 168 |
| Clover 2 | 6 | 582 | 171 | 17 | 50 | 123 | 80 | 100 | 50 | 281 |
| Clover 2 | 12 | 582 | 181 | 17 | 50 | 113 | 65 | 100 | 50 | 249 |
| Clover 3 | 2 | 679 | 214 | 19 | 50 | 146 | 100 | 100 | 50 | 167 |
| Clover 3 | 6 | 385 | 139 | 17 | 50 | 0 | 35 | 100 | 50 | 239 |
| Clover 3 | 12 | 458 | 159 | 17 | 50 | 11 | 65 | 100 | 50 | 205 |
| Old Gristmill 2 | 2 | 442 | 186 | 17 | 40 | 0 | 40 | 100 | 50 | 114 |
| Old Gristmill 2 | 6 | 443 | 161 | 25 | 60 | 0 | 65 | 100 | 50 | 139 |
| Old Gristmill 2 | 12 | 446 | 166 | 25 | 60 | 0 | 60 | 100 | 50 | 69 |
| 25 rides | 2 | 725 | 202 | 50 | 100 | 150 | 100 | 100 | 50 | 70 |
| 25 rides | 6 | 485 | 142 | 86 | 100 | 0 | 5 | 100 | 50 | 632 |
| 25 rides | 12 | 676 | 189 | 72 | 100 | 142 | 25 | 100 | 50 | 284 |

A new park starts high because it gets 400 of its points for nothing having gone wrong yet: clean paths, no breakdowns, no crash and nobody lost. Three parts fall after that:

- Cleanliness: 150 down to 0 to 120.
- Reliability: 100 down to 0 to 85.
- Happiness: about 215 down to 140 to 180.

Ride quality and variety stay low in Clover, at about 70 together. Five gentle rides cannot earn more.

## 2. Happiness, source by source

Clover seed 3, the change of the mean each month. The row adds up to the measured change.

| Month | Mean | Change | Rides | Tame rides | Food, drink | All fine | Hunger | Thirst | Restroom | Crowding | Litter | Vomit | Nausea | Prices | Breakdowns | Benches | Arrivals | Leavers |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 3 Jun | 678 | −38 | +49 | +11 | +25 | +6 | −58 | −50 | −7 | −16 | −10 | −3 | −2 | −10 | −4 | 0 | −16 | +47 |
| 4 Jul | 574 | −104 | +42 | +13 | +42 | +4 | −75 | −58 | −16 | −36 | −53 | −9 | −6 | −10 | −4 | 0 | −2 | +65 |
| 5 Aug | 477 | −97 | +46 | +10 | +53 | +2 | −99 | −57 | −17 | −38 | −82 | −4 | −8 | −7 | −5 | −1 | +26 | +85 |
| 6 Sep | 464 | −13 | +57 | +12 | +61 | +2 | −102 | −57 | −19 | −37 | −89 | −3 | −6 | −6 | −6 | −3 | +48 | +135 |
| 9 Dec | 579 | +61 | +61 | +12 | +46 | +4 | −77 | −45 | −16 | −15 | −66 | −2 | −6 | −6 | −2 | −5 | +55 | +124 |
| 12 Mar | 531 | −14 | +49 | +10 | +48 | +3 | −91 | −60 | −15 | −23 | −67 | −3 | −8 | −10 | −4 | −2 | +40 | +117 |

Small rows are left out of the table but counted in the sums: too tame (T58) about −1, waiting in line under −1, the rest under ±1.

Per guest and month, averaged over months 4 to 12, in points:

| Source | Clover 1 | Clover 2 | Clover 3 | Old Gristmill 2 | 25 rides |
|---|---|---|---|---|---|
| Rides | +38 | +52 | +53 | +45 | +48 |
| Tame rides | +8 | +12 | +11 | +5 | +3 |
| Food and drink | +48 | +46 | +48 | +18 | +24 |
| All fine (+0.1/s) | +5 | +4 | +3 | +5 | +4 |
| Entertainers | 0 | 0 | 0 | 0 | +16 |
| **Hunger** | **−91** | **−71** | **−85** | −34 | −50 |
| **Thirst** | **−58** | **−86** | **−52** | −39 | **−79** |
| Restroom | −18 | −10 | −17 | −13 | −6 |
| **Litter** | −48 | −13 | **−71** | **−81** | −50 |
| Crowding | −15 | −30 | −26 | −3 | −14 |
| Vomit and nausea | −7 | −8 | −9 | −4 | −3 |
| Prices (T07, T30) | −6 | −8 | −8 | −3 | −1 |
| Breakdowns (T12, T13, T68) | −1 | −2 | −3 | −2 | −1 |
| Missing benches (tired, T27) | −5 | −4 | −3 | 0 | 0 |
| Rain | 0 | 0 | 0 | −50 | −39 |
| Vandalism (broken items, T37) | 0 | 0 | 0 | −10 | −14 |
| Waiting for the group | no groups | no groups | no groups | −9 | −7 |
| Waiting in line | 0 | 0 | 0 | 0 | 0 |
| Novelty of rides ridden before | no rule | no rule | no rule | no rule | no rule |

Notes:

- Novelty only changes which ride a guest picks (7.8). A ride ridden for the tenth time still gives the full exit bonus, so it costs nothing.
- Waiting for the group is the 7.6 rows that run while a member waits, mostly hunger, thirst and litter. The T61 thought itself is worth 0. In Old Gristmill and the 25-ride park it is 7 to 9 points per guest and month.
- Why the mean settles where it does: guests arrive at about 675 and leave at 260 to 500, often at 0. The mean is where the in-park drift of about −100 per guest and month meets the flow of fresh guests. The first two months look good only because every guest is new.

## 3. The causes that carry most of it

**A. Guests only go for food or drink once they are already suffering. This is a fault in the code, not the player.** DESIGN 7.5 says a guest seeks a fix at 500, with a 2% chance per second, and always at 700. The code rolls the 2% once per decision (`GuestStore._decide`). A decision comes after each ride or stall, or every 30 s while wandering, so the real chance is close to nothing. In practice guests set out at 700, exactly where the −0.5 per second starts.

At the end of every day, 25 to 30% of all guests are walking to a stall. One in three is hungry or thirsty. The average walk is 16 tiles and 30 s or more, at 1 m/s.

A sensible player cannot fix this. The 25-ride park has 30 stalls and still loses 79 a month to thirst. This is the biggest single cause in every park: hunger plus thirst cost 120 to 150 points per guest and month in Clover.

**B. Litter.** Two bins and two handymen cannot keep up with 300 guests. Cleanliness goes to 0 and the 7.6 litter row costs up to −90. This one is the player's to fix, and the game already tells them (T34 "Where are the bins?"). In the runs, a bin at each stall plus a handyman per 120 guests holds cleanliness at 85 to 150 and litter at −2 to −10.

Two things are the rules' part:

- The cleanliness part is steep. 0.5 pieces per path tile is enough for 0 points: 47 pieces on 101 tiles, in a park the bot did look after (Clover seed 1, month 9).
- Old Gristmill starts with 159 pieces on the ground, so cleanliness is 0 from the first day whatever the player does in the first months. If that is the point of the map, fine. If not, it needs the start cleaned or more handymen at the start.

**C. The reliability part does not scale and remembers too long. A fault of the rules.** It is 100 − 25 per ride broken right now − 5 per breakdown in the last 30 days. 30 days is almost four months.

- Even with care it falls. Clover with two mechanics who inspect on time still sees 10 to 12 breakdowns in 30 days, and the part goes to 0 to 60.
- The floor alone, at C = 100, is 0.3 × (100 − R)% a cycle. Five rides then still break about 6 times in 30 days, which costs 30 points.
- The 25-ride park with 6 mechanics holds 0 to 25 for half a year. More rides means more breakdowns counted against the same 100 points.
- One snapshot with two rides down costs another 50, and the rating then follows over the next days.

The player's part is a second mechanic once inspections run late. With one mechanic, inspections ran 6 to 15 days late against an interval of 4.

**D (smaller). Crowding, −15 to −40.** Almost all of it is guests walking on paths, not guests in lines. 300 guests on about 100 path tiles reach 24 in a 3 by 3 window near the stalls and the hubs. A player can build more or wider paths. The threshold decides how much of this a normal park pays.

Not causes in these parks: prices (−6 to −8), breakdown thoughts (−1 to −3), waiting in line (0), benches (−3 to −5). Rain matters in Old Gristmill and the sandbox (−40 to −50, −164 in a wet January). That is weather. The info kiosk sells umbrellas.

## 4. Tests in the scratch copy

Clover seed 3, rating / mean happiness at months 2, 4, 6, 9 and 12. "Care" means a bin at each stall and a handyman per 120 guests, checked daily.

| Run | 2 | 4 | 6 | 9 | 12 |
|---|---|---|---|---|---|
| Today's rules, the bot alone | 679 / 716 | 497 / 574 | 385 / 464 | 482 / 579 | 458 / 531 |
| Care | 682 / 718 | 594 / 640 | 500 / 570 | 570 / 631 | 493 / 552 |
| Care + seek each second (A) | 682 / 735 | 611 / 720 | 546 / 655 | 599 / 733 | 556 / 716 |
| Care + A + a second mechanic | 685 / 734 | 654 / 754 | 592 / 676 | 620 / 715 | 568 / 690 |
| Care + A + second mechanic + crowd at 36 | 685 / 737 | 664 / 773 | 621 / 721 | 642 / 740 | 608 / 734 |
| Care + A + crowd 36 + reliability over 8 days per 5 rides (C) | 683 / 738 | 639 / 760 | 581 / 704 | 651 / 731 | 618 / 713 |
| No care, A only | 675 / 731 | 502 / 660 | 436 / 562 | 479 / 634 | 445 / 614 |
| No care, A + crowd 36 + C | 678 / 733 | 535 / 668 | 473 / 593 | 481 / 654 | 491 / 649 |

The same candidate rules (A, crowd 36, C) on the other parks, before → after:

| Park | 2 | 4 | 6 | 9 | 12 |
|---|---|---|---|---|---|
| Clover 1, bot alone → care + rules | 680 / 727 → 675 / 745 | 565 / 610 → 591 / 694 | 515 / 547 → 599 / 653 | 562 / 595 → 514 / 667 | 505 / 549 → 601 / 694 |
| Clover 2, bot alone → care + rules | 680 / 724 → 688 / 747 | 624 / 643 → 668 / 735 | 582 / 572 → 657 / 710 | 551 / 592 → 656 / 720 | 582 / 607 → 648 / 717 |
| 25 rides, its own staff → rules | 725 / 676 → 720 / 667 | 698 / 664 → 629 / 658 | 485 / 475 → 576 / 516 | 587 / 541 → 696 / 630 | 676 / 631 → 765 / 681 |
| Old Gristmill 2, bot alone → care + rules | 442 / 622 → 476 / 619 | 406 / 575 → 502 / 616 | 443 / 540 → 483 / 578 | 363 / 343 → 433 / 373 | 446 / 556 → 473 / 567 |

All four rules together (A, crowd 36, C, cleanliness 0 at 1.0 dirt per tile), with care unless the row says otherwise, months 1 to 12:

| Run | 2 | 4 | 6 | 9 | 12 | Lowest month |
|---|---|---|---|---|---|---|
| Clover 1 | 683 / 745 | 650 / 718 | 611 / 660 | 624 / 669 | 631 / 670 | 610 / 643 (month 10) |
| Clover 2 | 689 / 747 | 672 / 725 | 646 / 693 | 668 / 715 | 670 / 716 | 643 / 693 |
| Clover 3 | 684 / 734 | 639 / 756 | 618 / 704 | 667 / 729 | 623 / 706 | 603 / 704 (month 11) |
| Clover 3, no care | 679 / 732 | 542 / 675 | 438 / 562 | 557 / 649 | 521 / 621 | 438 / 562 (month 6) |

With care, all three Clover seeds hold 600 rating and 600 happiness through month 12. Without care, the park falls in summer and partly recovers.

What the runs show:

- **The seek fix (A) is the change that holds happiness.** With care it keeps the mean at 700 to 770 all year, against 530 to 640.
- **Rating at 600 or more also needs reliability fixed.** Either the player hires a second mechanic, or the part stops counting four months of breakdowns against a fixed 100 (C).
- **One dip is left.** With care and all three rules, Clover seed 1 still drops to 514 in month 9. The cause is cleanliness: 47 pieces of litter on 101 tiles are enough for 0 points. A softer slope removes the dip: cleanliness reaching 0 at 1.0 dirt per tile instead of 0.5 (DIRT_COST 300 to 150).
- **The 25-ride park in summer is the bot's doing.** It kept one handyman for 750 guests, so cleanliness was 0 for four months.
  - My test of A covered lone guests only. Groups decide through `GuestGroups.urgent`, so thirst in that park stayed at −80. A real fix has to cover the group leader's roll too.
- **Old Gristmill** stays under 500 with care, because its paths start dirty and two handymen never dig out.

## 5. Proposal (smallest change first)

1. **Make the seek roll happen each second, as DESIGN 7.5 already says.** For lone guests and group leaders, while they wander or walk to a ride, at most one roll per second. No new numbers. This is the bug fix and the biggest gain.
2. **Reliability part: count breakdowns per 5 rides, over 8 days instead of 30.** Broken now: 25 per ride, per 5 rides, at least 5. This needs DESIGN 17.1 changed. For Clover it means a bad week, not a bad season. For big parks the part stops sitting at 0.
3. **Crowding threshold 24 → 36 in the 3 by 3 window.** Worth about +20 to +30 happiness. Optional. A player who builds more path pays less of it anyway.
4. **Cleanliness part: 0 points at 1.0 dirt per path tile instead of 0.5** (DIRT_COST 300 to 150). This needs DESIGN 17.1 changed. A park whose handymen are working no longer drops to 0 after one busy week.

With all four, the sensible bot plus care holds Clover at 600 or more on both counts, all year, in all three seeds. I did not test the set without the crowding change. On its own, crowding at 36 was worth about +20 to +40 rating and +30 happiness (rows 4 and 5 of the first table).

## What stays hard for a careless player

With all four rules but no bins at the stalls and only two handymen, Clover seed 3 still falls: rating 438 to 560 from month 4, cleanliness 0 in the summer, happiness 560 to 675. It falls more slowly than today (385 / 464 at worst), with T34 "Where are the bins?" as the most common complaint. That matches the goal: neglect costs, and the game says why.

- A player who never adds a mechanic loses some reliability points.
- A player who builds no stalls loses to hunger and thirst much as today, because the fix in point 1 only makes guests set out earlier.
