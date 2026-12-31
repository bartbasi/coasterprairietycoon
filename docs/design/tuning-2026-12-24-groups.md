# Groups against guests alone, 2026-12-24

Why groups earned 19 percent less than guests alone in s09, what was tried, and the smallest set of rule changes that brings the gap within 10 percent. Measured by the sim engineer on a frozen copy of the tree (taken at 03:05). The repo was not changed.

## How it was measured

- A trace tool on the copy plays each park for 6 months with the sensible bot. That is the same bot and the same months as tools/soak/sensible_run.gd.
- The parks are s09_windmill_ridge and s05_old_gristmill_fair, seeds 1, 2 and 3 for each. Runs went one at a time.
- "None" is the same run with groups switched off in the scenario. The gap is total income over the three seeds against "none".
- Once a second the tool notes what every guest in the park is doing. It also records:
  - each wait at a meeting point: how long, and how often the same member waits;
  - each ride choice of a group: how many members ride out of how many;
  - who started each group's trip home, for what reason, and the group's mean happiness at that moment.
- Moods are the mean happiness (of 1000) of everyone in the park at the end of each month, averaged over the three seeds.

## Where the time goes (today's rules)

Share of guest seconds in the park, s09, three seeds:

| | walking | in line | aboard | stall | waiting for the group | walking back to the group | leaving |
|---|---|---|---|---|---|---|---|
| groups | 56 % | 6.5 % | 21.4 % | 2.0 % | 3.7 % | 3.3 % | 6.0 % |
| no groups | 59 % | 9.2 % | 25.5 % | 1.8 % | 0 | 0 | 4.3 % |

In s05, waiting is 5.5 % and walking back is 1.7 %.

**Waits.**
- About 1,100 waits per seed in s09. Two thirds are under 10 s: members who step off a ride or leave a counter before the others. The mean is 16 s.
- The few waits over 60 s carry most of the waiting time. They come from rides that only part of the group goes on.
- Most members wait 2 to 6 times a visit; one in six waits 7 times or more.

**Walking back.** Nearly all of it (14,400 of 15,600 s in s09 seed 1) is the members who stay behind walking from the ride's entrance round to its exit, where they meet the riders. Most of these walks take 30 to 90 s.

**Ride choices.** Over 2,497 group ride choices, 30 % were rides only part of the group went on. 11 % were rides that 1 or 2 members of a group of 3 or more went on. Overall, 87 % of member places went to riding.

**Why "I'm waiting for my group." was the top thought.** T61 fires at the start of every wait, including the many waits under 10 s. That puts it first or second in every group run (1,100 to 1,250 a run in s09).

## Why groups leave earlier

- Visits in s09: groups 1,061 s on average, guests alone 1,252 s (15 % shorter). Guest seconds in the park are 10 % lower with groups, at about the same number of arrivals.
- Each member has its own visit length, its own rain draw and its own unhappiness count. The first member to reach any of them sends the whole group home. So a group of four leaves at the earliest of four clocks.
- In the six runs, 556 trips home were started. The main reasons:
  - unhappiness: 267 (242 of them with the group's mean below 400);
  - the end of a visit: 153;
  - rain: 127. Rain sent groups home 231 times in s09 against 131 for guests alone. 54 of these groups had a mean happiness of 600 or more.
- A teen started 146 of the 556 trips home, an adult the rest. A child never does (7.18).

## What was tried (three seeds, income gap against no groups)

| Change | s09 | s05 | Notes |
|---|---|---|---|
| Today's rules | -19.2 % | -14.6 % | |
| a. Ride choice counts the waiting once more (fit × share of riders) | -18.8 % | -15.2 % | Partial choices barely change. Few rides suit the whole group anyway. |
| b. Waiting members use a stall or restroom they need within 8 tiles | -19.6 % | -14.6 % | About 30 to 100 trips a run. They only replace buying later. |
| c. Grown-ups who wait go on another ride within 8 tiles, wait up to 150 s | -19.1 % | -15.2 % | Almost never fires: rides are further apart than that. |
| c at 20 tiles, with d and e | -8.9 % | -9.3 % | 6 to 29 rides a run. Slightly worse than d and e alone. |
| d. The group stays unless its mean happiness is below 400 (or someone is sick) | -18.4 % | -16.0 % | Most groups that leave for unhappiness are below 400. |
| d at 150 (the leaving mark of a guest alone) | -16.2 % | -13.5 % | |
| e. Only the leader reads the visit length and the rain | -14.8 % | -11.4 % | Rain trips home fall to the level of guests alone. |
| f. T61 only after 30 s of waiting | -18.8 % | (same) | Thoughts only: T61 leaves the top six. |
| **d at 150, with e** | **-8.5 %** | **-7.6 %** | Visits as long as alone (1,293 s against 1,252). |
| **d at 150, with e and f** | **-8.1 %** | **-7.6 %** | T61 is out of the top six in all six runs. |

## Recommendation

Three small rules. Together they bring the gap within 10 % in both parks: -8.1 % in s09 and -7.6 % in s05.

1. **The group leaves on one set of clocks.** The leader's visit length is the group's, and the rain draw is made for the leader only. (Change e.)
2. **The group's average decides on unhappiness.** A member who is unhappy for 60 s sends the group home only when the group's mean happiness is below the mark a guest alone leaves at (150), or when a member is sick. Otherwise its count starts again. (Change d at 150.)
3. **T61 only after 30 s of waiting.** A wait of a few seconds at a ride exit is not worth a thought. (Change f.)

**Cost in ticks.** No measurable cost.
- Rule 1 saves a random draw for each member who is not the leader. It adds one group lookup per member a second.
- Rule 2 runs only when a member would leave for unhappiness: a loop over at most 5 members.
- Rule 3 is one subtraction per waiting member a second.
- Run times rose about 5 %, in step with the 13 % more guest seconds in the park. Per guest, the cost is the same.

**What a, b and c show.** The remaining 8 % is the price of splitting up: members who wait or walk round to the exit are not riding. In s09 the share of time in line or aboard is 27.6 % for groups against 34.7 % alone. None of a, b or c recovers it in these parks.

## For the mood work (month 3 onward)

| Month | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|
| s09 no groups | 704 | 676 | 634 | 561 | 455 | 464 |
| s09 groups, today | 701 | 667 | 650 | 607 | 509 | 514 |
| s09 groups, recommended set | 701 | 669 | 632 | 559 | 459 | 445 |
| s05 no groups | 672 | 614 | 560 | 517 | 451 | 422 |
| s05 groups, today | 668 | 607 | 597 | 559 | 472 | 501 |
| s05 groups, recommended set | 667 | 611 | 578 | 545 | 441 | 460 |

- Today, groups look happier from month 3 on. The reason is that their unhappy members are sent home sooner, together with everyone else. That raises the average of those who stay.
- With the recommended set, groups stay as long as guests alone and their mood falls like the mood of guests alone.
- So waiting is not what makes moods fall from month 3:
  - T61 costs no happiness;
  - the drop is the same with and without groups;
  - the drop is the same with and without the waiting.
