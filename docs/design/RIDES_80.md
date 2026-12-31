# Eighty new rides

Written by the lead on 2026-12-24. Requested: 40 medium and 40 very thrilling rides with increasing size and complexity, and amazing graphics. Cited as RIDES_80.

32 medium and 28 very thrilling flat rides are listed here (part 1). 8 medium and 12 very thrilling tracked rides are in part 2. All names, looks and stories are our own. If a name turns out to belong to a maker or another game, tell the lead.

## How a flat ride is made

- data/rides/<id>.json: the same keys as data/rides/great_pendulum.json, "phase": 4, "kind": "flat", "category": "thrill" (medium rides too: the screens sort by intensity), "model": the id, "paint_slots" (4 words), "extras", "model_params": {"gate_look": ...}, a "blurb" of 57 to 72 characters in the voice of the others. Take size, height, seats, ratings and cost from the tables. "clearance" is the height of the moving ride in whole meters. Nausea: spinning in one plane 0.5 of the intensity, several axes 0.8, straight up and down 0.4.
- src/models/rides/new_<id>.gd: static func build(params: Dictionary, style: ModelStyle) -> ModelResult. The pack file (src/models/rides/pack_<letter>.gd, already there, already known to RideModels) maps the ids to these files with preload. Nobody else edits your pack file.
- Movements: ModelResult in src/models/kit/model_result.gd: spin, swing, bob, slide, lift, drop, launch, and new: "tilt" (turns about the axis from 0 to "amount" radians with ease, holds, and comes back within the ride's run) and "loop" (a swing that grows until it goes over the top, then calms down). Parts can sit on parts: that is how a ride gets complicated.
- Paint slots: kit.paint_from(slot) and its helpers (see src/models/kit/mesh_kit.gd and the carousel); Main, Second, Trim, Base or better words.

## What makes it amazing

1. One idea that a child can name from far away: the silhouette tells what it is at the farthest zoom.
2. A story at every distance: far the shape, middle the moving parts, near small things that make you smile (a mouse in the clock, a gull on the funnel). At least three small stories per ride.
3. Two layers of movement at least, three from the middle of the list on, and something that moves while the ride waits.
4. Night is its own picture: rows of bulbs, glowing eyes, lit windows, a lamp at the gate. Use result.lights with care (at most 4).
5. Five to seven strong colors out of ModelStyle with light and dark shades of each; no gray boxes, no bare sticks; big round forms, clean bevels. Look at docs/art/STYLE.md and the best we have: carousel, spinning_cups, haunted_house, great_pendulum.
6. All four sides are front sides, the players turn the park. No faces that flicker, no seat inside a mesh, nothing outside the footprint below 4 m, riders clear of everything in every position of the movement.
7. Budget for the phone: medium 5,000 to 11,000 triangles, very thrilling 7,000 to 14,000, the last five of each list up to 18,000. At most 14 moving parts. No faces nobody can see, small things with few sides.
8. Not gory, not scary beyond a friendly haunted house.

## Part 1a: medium, 32 flat rides

| # | Pack | Id | Name | Tiles | Height m | Seats | Excitement | Intensity | Build cost | Run a month | Research tier | The idea |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| M1 | a | frog_hoppers | Lily Pad Leap | 2x2 | 9 | 8 | 2.90 | 2.80 | $5,000 | $50 | 1 | A giant friendly frog in a round pond; eight small frogs on lily pads shoot up and drop in turns; dragonflies that circle. |
| M2 | a | busy_bees | Busy Bees | 3x3 | 7 | 12 | 2.98 | 2.88 | $5,000 | $55 | 1 | Fat striped bees on arms fly round a golden hive that drips honey; each bee bobs on its own; sunflowers round the rim. |
| M3 | a | tugboat_rock | Tugboat Rock | 4x2 | 7 | 16 | 3.06 | 2.97 | $5,500 | $55 | 1 | A round nosed tugboat rolls to and fro over a painted wave while it turns; smoking funnel, gulls, life rings. |
| M4 | a | rolling_barrels | Rolling Barrels | 3x3 | 7 | 16 | 3.14 | 3.05 | $6,000 | $60 | 1 | Leaning wooden barrels spin on a tilting table; a giant barrel with a dripping tap lies on its side at the back; lanterns. |
| M5 | a | umbrella_whirl | Umbrella Whirl | 3x3 | 9 | 16 | 3.22 | 3.14 | $6,000 | $65 | 1 | One giant umbrella as the roof with a rim of glowing raindrops; cabins under six small umbrellas swing far out round a fountain of glass rain. |
| M6 | a | caterpillar_dash | Caterpillar Dash | 4x4 | 7 | 20 | 3.30 | 3.22 | $6,500 | $65 | 1 | A long smiling caterpillar runs round a ring of hills through a bitten apple; leaf canopy, mushrooms. |
| M7 | a | music_box | Music Box | 3x3 | 10 | 16 | 3.38 | 3.30 | $7,000 | $70 | 1 | An open jewel box, a dancer turning on top, seats on velvet cushions that rise in waves; a wind up key that turns. |
| M8 | b | flying_carpet | Palace Rug | 5x3 | 13 | 20 | 3.46 | 3.39 | $7,500 | $75 | 1 | A fringed carpet on two pairs of arms sweeps in a level circle in front of a palace with onion domes. |
| M9 | b | jellyfish_drift | Jellyfish Drift | 4x4 | 11 | 16 | 3.55 | 3.47 | $8,000 | $75 | 1 | Glowing glass jellyfish rise and sink on their stalks while they circle a coral reef; magical at night. |
| M10 | b | moon_hopper | Moon Hopper | 4x4 | 9 | 18 | 3.63 | 3.55 | $8,500 | $80 | 1 | Six wheeled moon buggies bound in long arcs round a big half lit moon with craters; a gold landing craft and a flag on top. |
| M11 | b | balloon_rise | Balloon Rise | 4x4 | 15 | 24 | 3.71 | 3.64 | $9,000 | $80 | 1 | Patchwork hot air balloons lift off together, circle and drift, baskets swaying; burner flames glow. |
| M12 | b | kraken_tubs | Kraken Tubs | 4x4 | 10 | 24 | 3.79 | 3.72 | $9,500 | $85 | 2 | Wash tubs on the curling arms of a friendly purple kraken; arms rise in turn, the tubs spin. |
| M13 | b | snow_sleds | Snow Sleds | 5x5 | 9 | 24 | 3.87 | 3.81 | $10,500 | $90 | 2 | Sleds race a wavy ring round a snowy alp with a tiny chalet and a tunnel of ice; runs forward, then back. |
| M14 | b | windmill_wheel | Windmill Wheel | 4x3 | 18 | 20 | 3.95 | 3.89 | $11,000 | $90 | 2 | An old mill whose four long sails carry gondolas that stay level; the mill cap turns, tulips below. |
| M15 | c | dragon_chase | Dragon Chase | 5x5 | 10 | 24 | 4.03 | 3.97 | $11,500 | $95 | 2 | A long scaled dragon chases its own tail over steep humps round a castle keep; eyes glow, wings flap. |
| M16 | c | clockwork_whirl | Clockwork Whirl | 4x4 | 10 | 24 | 4.11 | 4.06 | $12,000 | $100 | 2 | Big brass gears that mesh and carry riders from wheel to wheel under a clock face; little cuckoo doors. |
| M17 | c | airship_swing | Airship Swing | 5x5 | 15 | 24 | 4.19 | 4.14 | $13,000 | $100 | 2 | Copper airships with turning propellers hang from a mooring mast and swing out as it spins. |
| M18 | c | hula_disc | Hula Disc | 4x4 | 8 | 28 | 4.27 | 4.23 | $13,500 | $105 | 2 | A big flower disc wobbles round a smoking volcano with a lit crater; riders sit in blossoms; palm trees, torches. |
| M19 | c | big_beat | Big Beat | 5x4 | 9 | 24 | 4.35 | 4.31 | $14,000 | $110 | 2 | A giant drum kit: riders sit on drum heads that jump to the beat, cymbals crash, sticks swing. |
| M20 | c | whale_tail | Whale Tail | 5x4 | 12 | 24 | 4.43 | 4.39 | $15,000 | $110 | 2 | A great blue whale: riders sit in its tail that sweeps up and down, the blow hole sprays, waves roll. |
| M21 | d | grand_carousel | Grand Carousel | 5x5 | 15 | 48 | 4.51 | 4.48 | $15,500 | $115 | 2 | A two storey carousel with a winding stair: horses, swans and lions below, balloons and sleighs above; mirrors, gold, hundreds of bulbs. |
| M22 | d | comet_swings | Comet Swings | 5x5 | 15 | 32 | 4.59 | 4.56 | $16,000 | $120 | 2 | Chair swings under a tilting canopy painted as a night sky; the crown rises, tips and turns against the chairs. |
| M23 | d | flower_power | Petal Spin | 5x5 | 12 | 24 | 4.67 | 4.65 | $17,000 | $120 | 3 | A huge flower: petals with riders open and close while it spins; bees, a ladybird, leaves that sway. |
| M24 | d | rodeo_bulls | Rodeo Bulls | 4x4 | 8 | 16 | 4.75 | 4.73 | $17,500 | $125 | 3 | Bucking mechanical bulls in a sand ring with a saloon front, barrels and a scoreboard. |
| M25 | d | deep_dive | Deep Dive | 5x4 | 12 | 24 | 4.84 | 4.81 | $18,500 | $125 | 3 | A yellow and brass submarine plunges and climbs in a glass tank with coral, fish shoals and bubbles. |
| M26 | d | beetle_bowl | Beetle Bowl | 5x5 | 9 | 20 | 4.92 | 4.90 | $19,000 | $130 | 3 | Shiny beetles race up the steep wall of a wooden bowl; the bowl's rim is a leaf garland. |
| M27 | e | dock_crane | Dock Crane | 6x5 | 20 | 24 | 5.00 | 4.98 | $20,000 | $135 | 3 | A harbor crane lifts a container with open sides full of riders, swings it over the water and spins it. |
| M28 | e | half_pipe_surf | Surfboard Swing | 7x4 | 12 | 24 | 5.08 | 5.06 | $21,000 | $135 | 3 | A giant surfboard slides up and down a curling glass wave while it turns; palm hut, sharks fin. |
| M29 | e | storm_chasers | Storm Chasers | 6x6 | 16 | 24 | 5.16 | 5.15 | $21,500 | $140 | 3 | Pick up trucks orbit a turning funnel cloud that lifts them; a flying cow, a barn, lightning at night. |
| M30 | e | lantern_wheel | Lantern Wheel | 7x4 | 36 | 40 | 5.24 | 5.23 | $22,500 | $145 | 3 | A great wheel whose paper lantern cabins slide on inner rails as it turns; dragons hold the hub. |
| M31 | e | gravity_garden | Gravity Garden | 7x7 | 16 | 36 | 5.32 | 5.32 | $23,000 | $145 | 3 | Three tilting discs like water lilies on one turning stem, each spinning its own way; waterfalls between them. |
| M32 | e | orbit_works | Orbit Works | 8x8 | 20 | 48 | 5.40 | 5.40 | $24,000 | $150 | 3 | A walk in clockwork model of a solar system: planets with cabins on long brass arms at different speeds and heights, moons round the planets, a burning sun. |

## Part 1b: very thrilling, 28 flat rides

| # | Pack | Id | Name | Tiles | Height m | Seats | Excitement | Intensity | Build cost | Run a month | Research tier | The idea |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| T1 | f | snap_jaws | Snap Jaws | 3x3 | 26 | 8 | 5.20 | 6.30 | $14,000 | $100 | 2 | A dragon's neck as a tower: the jaws with the seats creep up, wait, then snap down; smoke and glowing eyes. |
| T2 | f | gyro_rings | Gyro Rings | 3x3 | 11 | 8 | 5.33 | 6.41 | $14,500 | $110 | 2 | Three nested golden rings turning on three axes with the riders in the middle; armillary sphere base. |
| T3 | f | twin_hammers | Twin Hammers | 5x3 | 20 | 16 | 5.47 | 6.53 | $16,000 | $120 | 2 | Two forge hammers swing against each other through full circles over an anvil with sparks. |
| T4 | f | scorpion_sting | Scorpion Sting | 5x5 | 16 | 20 | 5.60 | 6.64 | $17,000 | $135 | 2 | A giant scorpion: the tail whips riders overhead, the claws open and close; desert rocks. |
| T5 | f | tumble_bench | Tumble Bench | 5x3 | 14 | 28 | 5.73 | 6.76 | $18,500 | $145 | 2 | A long bench between two carved totem arms turns over and over; fountains shoot up under it. |
| T6 | f | cyclone_disc | Cyclone Disc | 7x3 | 12 | 28 | 5.87 | 6.87 | $20,500 | $155 | 2 | A spinning disc with riders facing out races up and down a towering half pipe striped like a storm. |
| T7 | g | thunder_claw | Thunder Claw | 5x5 | 19 | 24 | 6.00 | 6.99 | $22,000 | $165 | 2 | A steel eagle's claw grips riders and swings and spins them ever higher between two storm pylons. |
| T8 | g | sky_hook | Sky Hook | 4x4 | 48 | 6 | 6.13 | 7.10 | $24,000 | $180 | 2 | A lattice crane: riders lie in a harness, are pulled up to the top and let go into one huge swing. |
| T9 | g | red_planet | Red Planet | 5x5 | 15 | 32 | 6.27 | 7.22 | $26,000 | $190 | 2 | A tilting centrifuge drum in a mars base: it spins, rises on its edge, floor drops; dust, domes, rovers. |
| T10 | g | mantis_strike | Mantis Strike | 6x5 | 20 | 24 | 6.40 | 7.33 | $28,000 | $200 | 2 | A green praying mantis with two folding arms that grab, twist and throw their cars; wings buzz. |
| T11 | g | lava_launcher | Lava Launcher | 5x5 | 45 | 16 | 6.53 | 7.45 | $30,000 | $210 | 3 | Riders are shot out of a volcano's crater on a tower of rock; lava streams glow, smoke rings rise. |
| T12 | g | viper_pit | Viper Pit | 6x6 | 14 | 30 | 6.67 | 7.56 | $32,000 | $220 | 3 | Five vipers rise from a stone pit and whip their heads with riders round each other; hissing steam. |
| T13 | h | propeller | Propeller | 5x4 | 44 | 16 | 6.80 | 7.68 | $34,500 | $235 | 3 | One arm forty meters long like a propeller, a car at each end that rolls freely; hangar base and wind sock. |
| T14 | h | double_blast | Double Blast | 6x3 | 72 | 24 | 6.93 | 7.79 | $36,500 | $245 | 3 | Two launch towers linked by a bridge, one fires while the other falls; lightning coils between them. |
| T15 | h | whirlwind_tower | Whirlwind Tower | 5x5 | 62 | 24 | 7.07 | 7.91 | $39,000 | $255 | 3 | A ring of riders spirals up round a twisted tower, tips its seats and corkscrews down. |
| T16 | h | crossfire | Near Miss | 8x5 | 24 | 40 | 7.20 | 8.02 | $41,500 | $265 | 3 | Two pendulums with spinning rings that cross each other in the middle and just miss; flame bowls. |
| T17 | h | ice_breaker | Polar Swing | 7x5 | 24 | 40 | 7.33 | 8.14 | $44,000 | $280 | 3 | An ice bound ship goes over the top with its deck of riders, smashing icebergs that split; northern lights. |
| T18 | h | nova_wheel | Nova Wheel | 7x7 | 32 | 36 | 7.47 | 8.25 | $46,500 | $290 | 3 | A wheel that rises from flat to upright while its star shaped cars flip; the hub is a bursting star. |
| T19 | i | wishing_well | Wishing Well Drop | 6x6 | 42 | 20 | 7.60 | 8.37 | $49,500 | $300 | 3 | A stone well with a crooked roof on a tall tower: the bucket with riders falls past the rim into green light and mist. |
| T20 | i | canyon_swing | Canyon Swing | 9x5 | 46 | 24 | 7.73 | 8.48 | $52,000 | $310 | 4 | Riders swing out between two sandstone towers over a gorge with a rope bridge and a river. |
| T21 | i | firebird | Ember Bird | 7x7 | 30 | 32 | 7.87 | 8.60 | $54,500 | $320 | 4 | A burning bird with wings of seats that beat, tip and roll as it soars round its nest tower; feathers glow. |
| T22 | i | clockwork_titan | Clockwork Titan | 7x7 | 34 | 32 | 8.00 | 8.71 | $57,500 | $335 | 4 | A brass giant from the waist up: he swings two baskets of riders, turns his body and lifts them overhead; pistons, gauges, steam. |
| T23 | i | meteor_strike | Meteor Strike | 8x8 | 36 | 36 | 8.13 | 8.83 | $60,500 | $345 | 4 | Riders in meteors on long arms plunge into a crater and are hurled out again; shock ring of light. |
| T24 | j | sea_serpent_spin | Sea Serpent Spin | 9x7 | 28 | 40 | 8.27 | 8.94 | $63,000 | $355 | 4 | A serpent's coils rise from a stormy harbor; four coils turn and roll their rows, the head roars over a sinking ship. |
| T25 | j | black_hole | Star Whirlpool | 8x8 | 26 | 40 | 8.40 | 9.06 | $66,000 | $365 | 4 | A tilted glowing disc drags three rings of cars round a dark ball, each ring faster than the next; bent starlight. |
| T26 | j | tesla_coils | Lightning Works | 8x8 | 40 | 40 | 8.53 | 9.17 | $69,000 | $380 | 4 | Three coil towers hurl one ring of cars from tower to tower on rising arms; arcs of light leap; mad inventor's hall. |
| T27 | j | sky_needle | Sky Needle | 7x7 | 112 | 36 | 8.67 | 9.29 | $72,000 | $390 | 4 | The tallest thing in the park: a slender needle, one ring turns slowly up, another drops from the top past it; beacon, clouds round the shaft. |
| T28 | j | storm_king | Storm King | 11x11 | 64 | 64 | 8.80 | 9.40 | $75,000 | $400 | 4 | The greatest of all: a crowned storm giant of cloud and iron who whirls four arms with four spinning crowns of riders while the tower turns, rises and tips; thunder light, rain curtains, a throne of rock. |

Reliability: medium 95 falling to 88, very thrilling 90 falling to 82. Wear 2 to 3 and 3 to 5. cycle_s, duration and mode as the most similar ride we have. The game designer goes over all numbers when the rides stand.

## Part 2: tracked rides

Written with the coaster engineers. Each is a type of its own: its track, supports and train look different from every other, it has at least one thing no other type can do or be, and one ready design that shows it off.

| # | Id | Name | What sets it apart |
|---|---|---|---|
| M33 | toboggan_run | Mountain Toboggan | single sleds on a low stainless trough that hugs the ground, riders brake a little in the curves |
| M34 | treetop_cycles | Treetop Cycles | two riders pedal a flying machine on a slim rail high between the trees |
| M35 | steeple_chase | Hedge Gallop | four horses side by side on four rails over hedges |
| M36 | soapbox_derby | Soapbox Derby | home made carts on a wide wooden road with wild curves |
| M37 | dragon_family | Dragon Coaster | a long powered dragon that runs laps up and down hill, no lift needed |
| M38 | sidecar_coaster | Sidecar Coaster | motorbikes with sidecars, quick low launches |
| M39 | swing_boats | Sky Longboats | boats hung under the rail that rock like a cradle in the curves |
| M40 | bamboo_rapids | Bamboo Slide | long bamboo rafts on a slide of water with small drops |
| T29 | floorless_coaster | Floorless Coaster | no floor under the feet, big sweeping inversions |
| T30 | blade_coaster | Blade Coaster | one narrow rail, riders in single file, very quick changes |
| T31 | superbike_coaster | Superbike Coaster | riders lean forward on race bikes, strong launch, low and fast |
| T32 | pipeline_coaster | Pipeline Coaster | cars run inside two rails like through a pipe, slow heavy rolls |
| T33 | twin_spike | Twin Spike Shuttle | launched up one spike and back up another, never a full circuit |
| T34 | trapdoor_coaster | Trapdoor Coaster | the track itself tips from flat to straight down and lets the train go |
| T35 | somersault_coaster | Somersault Coaster | seats beside the rail that turn head over heels on their own |
| T36 | storm_launch | Multi Launch Coaster | several launches on one lap, up, back and over |
| T37 | backwards_coaster | Moonwalk Coaster | seats face backwards |
| T38 | giga_coaster | Skyline Coaster | up to 95 m high, long fast hills |
| T39 | super_hybrid | Iron Timber Giant | steel on timber up to 75 m with overbanked and outward turns |
| T40 | cloud_coaster | Cloudbreaker Coaster | the tallest and fastest there is: up to 130 m, one launch, one enormous hill |
