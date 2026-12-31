# Coaster Prairie Tycoon: controls and layout

Design document. Owner: ux-designer. Cited as "UX n.n".

This file is the controls and layout specification. It says what is on every screen, how big it is, where it sits, and what each touch, click and key does. The ui-dev builds the screens and panels from it. The ux-designer builds the gesture layer (src/input/) and the tools (src/tools/) from it. Rules and numbers of the game itself live in docs/DESIGN.md and docs/design/; this file cites them as "DESIGN n.n" and "RATINGS n".

The track build window (section 4) is the first risk in the project and gets the most detail.

## 1. Scope, units and ground rules

### 1.1 Reference screens

All sizes are in dp (density independent pixels). Text sizes are in sp. At 100% text size, 1 sp equals 1 dp.

| Screen | Pixels | Density assumed | Size in dp | Insets assumed | Size class |
|---|---|---|---|---|---|
| Landscape phone | 2340 x 1080 | 3.0 | 780 x 360 | 32 on the camera cutout side, 16 at the bottom (gesture bar) | Compact |
| Fold5 inner screen, landscape | 2176 x 1812 | 2.4 | about 907 x 755; this file uses 900 x 750 | 16 at the bottom; a hinge band at mid height (2.6) | Tall |
| Fold5 cover screen, landscape | 2316 x 904 | 2.6 | about 890 x 348 | as the phone | Compact |
| Windows window, mouse | 1920 x 1080 | 1.0 at 100% OS scale | 1920 x 1080 | none | Wide |

- On Windows, 1 dp is 1 pixel at 100% OS display scale. The game follows the OS scale, so at 125% a 1920 x 1080 window is 1536 x 864 dp.
- The layout always uses the real safe area insets the platform reports. The numbers above are for the wireframes only.
- Size class rule: Compact when the short side is under 480 dp. Tall when the short side is 480 dp or more on a touch device. Wide on Windows when the short side is 480 dp or more. A Windows window made smaller than that uses the Compact arrangement with mouse rules.

### 1.2 Words used in this file

| Word | Meaning |
|---|---|
| Build point | The open end of a track where the next piece attaches |
| Ghost | The see-through preview of what a tool would build or change |
| Selection | The builder's current choice of direction, slope, bank and modifier |
| Free view | The part of the screen not covered by controls, where the camera keeps the thing being worked on |
| Primary side | The side of the screen that holds Build and the main tool buttons. Right by default, Left by setting (10.5) |
| Touch | One finger press, mouse click or key press. A press and hold counts as one touch |

### 1.3 Target sizes

Rule: nothing that can be tapped or clicked is smaller than 48 x 48 dp, on any screen, including Windows. Adjacent targets have at least 4 dp between their touch areas. A target's touch area equals its drawn box in this file.

Common components (all screens unless a table says otherwise):

| Component | Size in dp |
|---|---|
| Icon button | 48 x 48 minimum |
| Text button | 48 tall, at least 88 wide |
| Primary button in a sheet or card (Open, Hire, Place) | 56 tall, at least 120 wide |
| List row (rides, staff, guests, notices) | 56 tall, full width of its list |
| Tab | 48 tall, at least 72 wide |
| Chip (filters, categories) | 48 tall, at least 64 wide |
| Segmented control segment | 48 tall, at least 56 wide |
| Toggle row | 48 tall, the switch's touch area is the whole row |
| Stepper (price, speed, counts) | minus 48 x 48, value 72 x 48, plus 48 x 48 |
| Slider | touch area 48 tall over the full track length, at least 200 wide |
| Text field | 48 tall |
| Panel title bar | 56 tall |
| Close button on any panel or sheet | 48 x 48, top right corner of the panel |

Why the main build buttons are larger than 48 dp:

- Build is 96 x 96 dp on the phone (about 15 mm square). It is the most used control in the game, pressed again and again while the eyes stay on the ghost, not on the button. A thumb pad is about 10 to 14 mm wide. At 48 dp (about 7.6 mm) a thumb that is not looking misses often. At 96 dp it does not.
- Build sits in the corner under the resting thumb, so it can be found by feel and held for hold to repeat (4.12).
- Direction and slope buttons are 64 dp (about 10 mm). They are used every few pieces, with the eyes partly on the view.
- Rare controls (Switch end, Elements, Extras, camera buttons) stay at 48 to 56 dp to save the view.

### 1.4 Text

| Use | Size at 100% |
|---|---|
| Labels under or inside icon buttons | 12 sp, never smaller |
| Body text, list rows, info strip | 14 sp |
| HUD numbers (cash, guests, rating) | 16 sp |
| Panel and screen titles | 18 sp |
| Build button label | 16 sp bold |

Every icon button also has a text name, shown either as its label or, when space is short, on long press (touch) or hover (mouse). Text contrast is at least 4.5:1 (CLAUDE.md). Colors come from src/theme/ and the chosen art direction; this file names no UI colors.

### 1.5 Tools change the park only through commands

Every tool follows ARCHITECTURE 5.4 and 12. While the player aims, the tool calls `Park.check()` with the command it would send and draws the ghost from the result. When the player commits, the tool calls `Park.submit()`. Undo submits the inverse commands that the applied command returned. No tool, panel or tutorial step edits park state any other way. The camera, the ghost, the selection, the open panels and the overlays are view state and are never saved in the park.

| Tool | Command it checks and submits (names are illustrative; the owning engineer names them) | One undo entry per |
|---|---|---|
| Track builder | place a station; build one track piece; build a list of pieces (close circuit, join a gap); remove a track piece; set a piece's modifier and brake speed; place a ride entrance or exit; start a test | piece, list, removal or modifier change |
| Paths and queues | place paths with the stroke's tile list, kind, style and heights | stroke |
| Scenery | place scenery items with positions, rotations and heights | stroke or tap |
| Terrain | raise, lower, level or smooth a selection by n steps; paint a surface | release |
| Water | change the water level of a selection by n steps | release |
| Land | buy a list of tiles | stroke |
| Rides and stalls | place a ride or stall with position and rotation | placement |
| Demolish | demolish a list of objects | confirm |
| Patrol zone | set a staff member's zone cells | not undoable (DESIGN 21.2); sent once on Done |
| Saved design | place a design with position and rotation | placement |

Nothing in this file needs the network, an account or a file import. Saved track designs and player scenarios live in the app's own storage (ARCHITECTURE 11).

## 2. Gestures and input

### 2.1 Where a gesture goes

1. A gesture that starts on a panel, sheet, button or bar goes to it, even if the finger then leaves it (ARCHITECTURE 12).
2. Otherwise it goes to the active tool, if the tool takes that gesture (table in 2.3).
3. Otherwise it goes to the camera.

A tap on the world with no tool active selects what is under the finger and opens its info panel (section 8). Hit testing looks for the nearest object whose screen outline lies within 24 dp of the touch point. If two or more objects of different kinds or several guests are within that radius, a chooser opens beside the finger: one 56 dp row per candidate (up to 6, nearest first), with an icon and a name. This keeps crowds tappable at any zoom.

### 2.2 Gesture thresholds

| Gesture | Rule |
|---|---|
| Tap | Press and release with less than 8 dp of movement, released before the long press time |
| Long press | Held 450 ms with less than 8 dp of movement. Fires while still held |
| Drag | Starts once the finger has moved 8 dp. The first 8 dp are then applied so the drag does not jump |
| Double tap | Not used anywhere, so a tap never waits to see if a second one follows |
| Two finger gesture | Starts when a second finger lands while the first is down |
| Pinch lock | The distance between the fingers changes by 24 dp before the twist lock is reached |
| Twist lock | The angle between the fingers changes by 20 degrees before the pinch lock is reached |
| Twist step | A locked twist turns the view one 90 degree step at 30 degrees of finger turn, then one more step for each further 90 degrees |
| Two finger pan | The midpoint of the two fingers pans the view during any two finger gesture, locked or not |
| Fling | A one finger pan released faster than 600 dp per second keeps gliding and slows to a stop in 400 ms. Off with reduce motion |
| Hold to repeat (Build, Demolish last, steppers) | First repeat after 400 ms, then one every 250 ms while held |
| Edge push | During a paint or move drag, a finger within 48 dp of the free view edge pans the view toward that edge, up to 600 dp per second, faster nearer the edge |
| Vertical drag step (terrain, water) | 24 dp of finger travel per 1 m step |

### 2.3 Gesture conflicts and how each is settled

| Conflict | Rule |
|---|---|
| Pan against paint drag | In a painting tool (paths, queues, scenery paint, land, terrain selection, patrol zones, demolish marking) one finger paints and two fingers move the camera. In every other state one finger pans. The tool bar says "Two fingers to move the view" the first three times a paint tool opens |
| Paint stroke, then a second finger lands | If the second finger lands within 150 ms of the first, nothing was painted and the gesture is a two finger camera gesture. If it lands later, the stroke in progress is dropped (strokes only commit on release) and the gesture becomes a camera gesture |
| Twist against pinch | Whichever lock is reached first wins for the rest of that gesture: a pinch never rotates and a twist never zooms. Two finger pan works in both |
| Tap against drag | Movement under 8 dp is a tap. A pan never selects anything and never fires a button |
| Drag that starts on a ghost against pan | In the ride and station placement tools, a drag that starts within the ghost's outline plus 16 dp moves the ghost. A drag that starts elsewhere pans |
| Long press against hold to repeat | Buttons with hold to repeat do not show the long press name; their name is always printed on them |
| Long press on a button | Shows the button's name and, if it is disabled, the reason. Releasing does not press the button |
| Long press on the world in a scenery or path tool | Picks the item or path style under the finger, so the player can copy what they see |
| A touch at the moment the window changes size (fold, unfold, rotation) | Cancelled. Nothing commits. A held Build stops |
| The window loses focus or the app is paused (a call, another window) while a finger, button or key is held | Cancelled the same way. Held keys, a held Build or Demolish last, a fling and an unfinished stroke all stop. The next touch starts fresh |

### 2.4 Mouse

| Mouse input | Action |
|---|---|
| Left click | Same as a tap |
| Left press and hold, left drag | Same as touch hold and one finger drag (paint in paint tools; pan elsewhere) |
| Right drag or middle drag | Pan, in every tool |
| Wheel | Zoom by a factor of 1.2 per notch, about the cursor |
| Right click | Cancels the stroke or placement in progress; with nothing in progress, closes the active tool |
| Hover 500 ms on a button | Tooltip with its name, key and, if disabled, the reason |
| Edge scroll | Cursor within 8 px of the window edge pans the view. On by default in full screen, off in a window. Setting in 10.5 |

### 2.5 Android Back and system gestures

- Back closes the top layer, in this order: chooser or tray, popover, info panel, management screen, active tool or build window, and finally opens the Pause menu. On the Pause menu Back resumes the game screen. On the front door Back leaves the app after the save in ARCHITECTURE 4.
- Leaving the track builder with Back keeps the ride as it is (state Building if the circuit is open). Nothing is lost.
- The bottom 16 dp gesture area and the side edge swipe zones belong to the system. No control relies on a drag that starts inside them. Buttons may sit near a side edge because taps there still work.

### 2.6 The Fold5: hinge, folding and unfolding

- In landscape on the inner screen the hinge runs across the screen at mid height (about y 375 dp). The crease is a slight ridge under the finger. Rule: on a Tall screen whose short side is at least 0.75 of its long side, the band from y 351 to y 399 dp holds no control. Drags may cross it freely. On a plain tablet this band costs nothing.
- Godot 4.7 has no way to read the hinge position or the fold posture without a plugin, and plugins are not allowed. The band is therefore placed by screen shape, not by detection.
- The Tall layouts put every control in the lower half or along the side edges, where the hands hold the device. In tabletop posture (half folded, bottom half on a table) the view then sits in the upright top half and the controls in the flat bottom half, with no special mode.
- Folding while the app is in front: the window changes to the cover screen. The layout switches to Compact. The build window stays open with the same selection, build point and ghost. The camera keeps the build point (or the selected object) centered in the new free view. Info panels over the Compact limit (8.1) close, newest kept. A gesture in progress is cancelled (2.3).
- If the phone pauses the app on fold instead, the shell saves (ARCHITECTURE 4) and, on return, the game comes back paused, with the build window, selection and camera as they were. If the system ended the app, the park loads from that save, paused, on the park screen.
- Unfolding is the same in reverse. Closed panels stay closed.

### 2.7 Windows key map (park screen)

Keys can be rebound in Settings (10.5). The track builder adds its own keys (4.23). While a build window is open, its keys take priority over the park keys below.

| Action | Key |
|---|---|
| Pause and resume | P, Pause |
| Speed 1x, 2x, 4x | 1, 2, 3 |
| Pan | Arrow keys; hold Shift for faster |
| Zoom in, out | +, minus; Page Up, Page Down; wheel |
| Rotate view left, right | comma, period |
| Center on the selected object | Home |
| Underground view | U |
| Undo | Ctrl+Z |
| Quick save | Ctrl+S |
| Close the top panel or tool; with none open, Pause menu | Esc |
| Build menu (rides, stalls, shops, facilities) | F2 |
| Paths | F3 |
| Scenery | F4 |
| Land (terrain, water, buy land) | F5 |
| Demolish | F6 |
| Views and overlays | F7 |
| Finance | F |
| Guests | G |
| Staff | S |
| Ride list | I |
| Research | R |
| Park rating and awards | A |
| Objective | O |
| News | N |

## 3. Camera

### 3.1 Pan, zoom and rotate

| Control | Rule |
|---|---|
| Pan | One finger drag (two fingers in paint tools), right or middle mouse drag, arrow keys. The ground point under the finger stays under the finger |
| Pan limit | The view center stays inside the map plus 8 tiles on each side |
| Zoom | Pinch about the pinch midpoint; wheel about the cursor; keys about the screen center |
| Zoom limits | Measured as the on-screen length of one tile edge: 6 dp at the farthest, 96 dp at the nearest. The park opens at 24 dp. The track builder opens at 40 dp unless the player is already nearer. Only the track builder's framing of a finish may go below 6 dp, to 3 dp (4.16) |
| Rotate | Two finger twist (2.2), the two rotate buttons, or comma and period. Four 90 degree steps. The point at the center of the free view stays at the center. The turn animates over 250 ms, or cuts at once with reduce motion |
| Rotate buttons | 48 x 48 each in the HUD on Windows and in every build window; on the phone and Fold5 park screens they live in the Views popover (7.6) to save space, since twist is always there |

At 6 dp per tile a 128 tile map is about 1,090 dp across its diagonal, so the whole map fits the Fold5 and Windows screens, and the phone shows about three quarters of it. At 96 dp per tile a phone shows about 6 tiles across, enough to place a bench on the right tile edge.

### 3.2 Follow

| Follow target | Starts | Stops |
|---|---|---|
| Build point (track builder) | When the builder opens, after every Build, on Follow, on Home | When the player pans. Pinch and twist do not stop it: they zoom and turn about the build point |
| Train during a test | When Test is tapped (4.20) | Pan; closing the result card |
| Guest or staff member | Follow toggle in their info panel | Pan; closing the panel |
| Notice subject | Tapping a notice moves the camera to it once (DESIGN 21.3) | Not a follow |

Follow keeps its target inside the middle 50% of the free view. When the target leaves that box the camera eases for 250 ms (a cut with reduce motion) so the target sits at the free view center. The camera never rotates by itself. Height is followed: the camera centers on the target's 3D point, so a lift hill climbs on screen as it is built.

When the player has panned away (Follow off) and taps Build, and the new ghost would be outside the free view, the camera recenters and Follow turns back on. The player never builds something they cannot see.

### 3.3 Views

The Views popover (7.6) holds: Underground (cuts away the terrain surface around the build point or the screen center, 8 tile radius), Ride heights (height labels on every track piece and path), one overlay at a time from DESIGN 22.1, and on the phone the two rotate buttons. Each overlay's second signal is in 15.1.

Underground (DESIGN 5.9):

- The row shows only in a park whose scenario allows underground building. The U key works the same. In a park without it, U changes nothing and says "Underground building isn't available in this park yet."
- Two things turn the view on: the player's switch (the Views row, the U key, the Underground chip of the path tool), and a build point under the ground (4.8, 5.2). The view is on while either is. A build point coming back up hands the view back to the player's switch, so a player who turned it on keeps it on.
- The cut is centered on the build point while one is below the ground, else on the middle of the screen, and follows the camera.
- Taps (8): with the view on, a tap inside the cut finds what is below the ground first: a guest or staff member within 28 dp of the touch, else the nearest track, stall or tunnel path along the touch. With nothing below there, or with the view off, a tap finds only what is on the surface. A guest walking in a tunnel is never picked through the hill above.

## 4. Track build window

### 4.1 Goals

1. Most pieces take one touch: Build. Choosing the shape takes one touch more, and only when the shape changes.
2. The eyes stay on the ghost. Build and the shape buttons are found by thumb position.
3. Every refusal says why in words, before the player commits.
4. Nothing is lost by mistake: every build is one Undo away, and leaving the window keeps the ride.
5. The same window on phone, Fold5 and Windows. Only the arrangement and sizes change.

### 4.2 Starting a new ride

1. Tap Build in the HUD (7.2). The build menu opens as a sheet: category chips across the top (Coasters, Thrill, Gentle, Transport, Water, Food and drink, Shops, Facilities), ride cards below. The sheet remembers the last chip. In a park with no open ride and no chip picked yet, it opens on Gentle, not Coasters: a first ride that is placed in one tap brings guests in a minute, while a first coaster takes many steps and a test before anyone rides (the Clover Meadow walk in 7.7).
2. The Coasters chip opens on "Ready to ride": a strip of up to four big cards of whole coasters this park can build now and afford: the two cheapest calm ones, the cheapest medium one and the cheapest wild one, filled up with the next cheapest when a kind is missing. Then a button "See all {n} ready made coasters". Below it, under "Build your own", come the coaster types. A ready made card (190 dp wide, or 340 dp wide with the picture on the left on a screen shorter than 560 dp) has a picture of the whole coaster, its name, the ride type, one line ("Calm. Suits about 62% of guests."), its size in tiles with "About $24,000", and a 56 dp Place button. Heat is also shown with an icon, so it is never color alone.
3. Each tracked ride card (160 x 132 dp) shows the name, a drawn icon, the cost per tile, and buttons inside it: New track (120 x 48) and, when this park can build ready made coasters of that type, "Ready made ({n})" (120 x 48), which opens the Ready made chip with that type only and a button "All coaster types" to get back.
4. The Ready made chip lists every built-in coaster as cards, buildable ones first: calm, then medium, then wild, cheaper first inside each. A row of chips filters by All, Calm, Medium or Wild. Under the heading "Not buildable in this park yet" come the ones this park can't build, with the Place button off and the reason in words. Built-in coasters are never called "saved designs". The chip "My designs" holds only the designs the player saved, grouped by ride type.
5. Place closes the sheet and starts the ghost (5.10). Flat ride and stall cards (160 x 112) start placement on tap (5.7).
6. New track closes the sheet and starts station placement (4.3).

Locked items (not yet researched) are shown with a lock icon and "Needs research" in words ("Researching now" while it is the current research item), and cannot be picked. Ride types the scenario set to "Not in this scenario" (DESIGN 4.3) are hidden from the menu, because the player can never get them in this park. This is the ride type level; track features inside the builder follow 4.21.

### 4.3 Station placement

- The station ghost appears at the center of the free view on the nearest spot where it fits, facing the screen's lower right (the long axis of the view), at a starting length of 6 tiles (2 to 12 allowed, DESIGN 10.1). ROSTER sets no default station length, so this is the window's starting value, not a rule; the player changes it with the bank trio below (assumption 19.5).
- The first spot looks for room to build on: open, owned, dry land 10 tiles long in front of the station, and 6 tiles wide beside the station and that run on its left or right (TrackTool.ROOM_AHEAD, ROOM_SIDE). Only when no such spot is near does it take any spot where the station fits. So Build station is the only touch most players need here. The player can still move and turn the station first.
- Tap a tile: the station moves so it is centered on that tile. Drag on the ghost: the station moves with the finger, snapped to tiles. Drag elsewhere: pan.
- The build window controls change meaning while the station is placed:

| Control | In station placement |
|---|---|
| Direction trio (Left, Straight, Right) | Left and Right rotate the station 90 degrees; Straight flips it end for end |
| Slope ladder Up, Down | Raise or lower the station 1 m (on supports, or below ground where allowed). Below the ground the info strip says "Station, 6 tiles. 6 m below ground." and the Underground view turns on by itself; a tap or drag then finds its tile at the station's floor |
| Bank trio | Shorter, Default length (its label shows the length), Longer (2 to 12 tiles, DESIGN 10.1) |
| Build | Labelled "Build station", short enough to show under the hammer on the big button. The cost is on the strip. Places the station |
| Undo | Not shown until something is built |

- The info strip shows the cost, the length, the height above ground and any reason the spot is refused (4.9).
- After the station is built, the build point is its front end (where trains leave) and the ordinary build controls return.

### 4.4 How the selection works

The selection is what the player wants the track to do next: a direction, a slope, a bank and a modifier. It is a target, not a single piece.

- The selection stays as it is after each Build. It changes only when the player changes it, or by the two automatic rules below.
- The ghost always shows the next piece on the way from the current end to the target. If the track is flat and the target is Steep up, the first ghost is the flat to gentle transition, the next is gentle to steep, then steep pieces for as long as the player keeps building. The same goes for bank: from level to Lean right 1 the builder first shows the bank transition piece, then the banked curve. The player never picks a transition piece by hand. Which transition pieces exist is the coaster-engineer's catalog; the window shows whatever the catalog offers next.
- When no piece can move toward the target (for example a curve while climbing steeply on a type that has no steep curves), there is no ghost. The build point shows a crossed ring, Build is disabled, and the info strip says why and what to pick instead: "This coaster can't turn while climbing steeply. Pick Up or Flat to turn."
- Automatic rule 1, modifier drop: when the next piece cannot carry the active modifier (a chain lift on a downward piece, brakes on a curve), the modifier turns off by itself and the info strip says "Lift off: the track goes down here".
- Automatic rule 2, bank follows turn (a setting, on by default, 10.5): picking Left or Right sets the bank to lean that way at level 1, if that curve has a banked version for this type. Picking Straight sets Level. The bank buttons still override it at any time.
- Variants: tapping an already active button steps to its next variant, printed on the button. Curve buttons cycle the curve size (the starting size first, then larger, then smaller, only sizes the type allows). The starting size is medium where the type allows it, else small (the wild mouse, the car ride and the story ride). ROSTER sets no default size, so this is the window's rule (assumption 19.5). Lean buttons cycle level 1 and level 2 where allowed. Steep buttons cycle steep and vertical where allowed. Long press on a button with variants opens a small list of all of them (rows 48 dp) to pick one directly.
- Elements (4.14) are one shot: after an element is built, the selection returns to what it was before the element was picked.

### 4.5 Controls, sizes and positions

Right primary side shown. The left primary side is the mirror image: every x becomes (screen width minus x minus width).

Phone, 780 x 360 dp (wireframe in 16.1):

| Control | Size | Position x, y (left edge, top edge) | Group |
|---|---|---|---|
| Close builder | 48 x 48 | 40, 0 | top bar |
| Info strip, two lines (4.10); tap opens the ride stats sheet | 388 x 48 | 176, 0 | top bar |
| Pause and play | 48 x 48 | 568, 0 | top bar |
| Rotate left | 48 x 48 | 620, 0 | top bar |
| Rotate right | 48 x 48 | 672, 0 | top bar |
| Follow (recenter) | 48 x 48 | 724, 0 | top bar |
| Slope: Steep up (variant: Vertical up) | 64 x 52 | 40, 56 | left thumb, ladder |
| Slope: Up | 64 x 52 | 40, 112 | ladder |
| Slope: Flat | 64 x 52 | 40, 168 | ladder |
| Slope: Down | 64 x 52 | 40, 224 | ladder |
| Slope: Steep down (variant: Vertical down) | 64 x 52 | 40, 280 | ladder |
| Switch end (4.17) | 56 x 52 | 112, 56 | left thumb, tools |
| Elements (4.14) | 56 x 52 | 112, 112 | tools |
| Lift (4.15) | 56 x 52 | 112, 168 | tools |
| Extras: brakes, block brake, launch, photo (4.15) | 56 x 52 | 112, 224 | tools |
| Demolish last (4.13) | 56 x 52 | 112, 280 | tools |
| Context action: Close circuit, Join, Test (4.16, 4.20) | 200 x 48 | 572, 56 | right thumb |
| Bank: Lean left (variant 1, 2) | 64 x 48 | 572, 112 | right thumb |
| Bank: Level | 64 x 48 | 640, 112 | right thumb |
| Bank: Lean right (variant 1, 2) | 64 x 48 | 708, 112 | right thumb |
| Direction: Left curve (variant: size) | 64 x 64 | 572, 168 | right thumb |
| Direction: Straight | 64 x 64 | 640, 168 | right thumb |
| Direction: Right curve (variant: size) | 64 x 64 | 708, 168 | right thumb |
| Undo | 64 x 64 | 604, 268 | right thumb |
| Build (hold to repeat) | 96 x 96 | 676, 240 | right thumb |

Free view: x 176 to 564, y 48 to 344 (388 x 296 dp). The follow point is its center, (370, 196). The world is drawn under the controls too; control groups have a translucent backing so the view shows through between buttons.

Fold5 inner, 900 x 750 dp (wireframe in 16.3). Same controls and order, larger, all below the hinge band except the info strip:

| Control | Size | Position x, y |
|---|---|---|
| Info strip | 480 x 56 | 210, 12 |
| Close builder | 56 x 56 | 16, 290 |
| Pause, Rotate left, Rotate right, Follow | 56 x 56 each | 648, 708, 768, 828; y 290 |
| Slope ladder, 5 buttons | 72 x 60 each | x 16; y 414, 478, 542, 606, 670 |
| Switch end, Elements, Lift, Extras, Demolish last | 64 x 60 each | x 96; same y as the ladder |
| Context action | 224 x 56 | 660, 414 |
| Bank trio | 72 x 56 each | x 660, 736, 812; y 478 |
| Direction trio | 72 x 72 each | x 660, 736, 812; y 542 |
| Undo | 72 x 72 | 692, 658 |
| Build | 112 x 112 | 772, 618 |

Hinge band y 351 to 399: empty. Follow point: (450, 225), in the top half, clear of the crease.

Windows, 1920 x 1080 dp (wireframes in 16.5 and 16.6). The two thumb groups sit side by side in one dock at the lower right, because a mouse gains nothing from splitting them. Dock: 360 x 384 at x 1544, y 680. Inside the dock (positions relative to its corner):

| Control | Size | Position in dock |
|---|---|---|
| Close, Follow, Pause, Rotate left, Rotate right | 48 x 48 each | x 8, 140, 192, 244, 296; y 8 |
| Slope ladder | 64 x 52 each | x 8; y 64, 120, 176, 232, 288 |
| Switch end, Elements, Lift, Extras, Demolish last | 56 x 52 each | x 76; same y |
| Context action | 204 x 48 | 148, 64 |
| Bank trio | 64, 64 and 68 x 48 | x 148, 216, 284; y 120 |
| Direction trio | 64, 64 and 68 x 64 | x 148, 216, 284; y 176 |
| Undo | 64 x 64 | 148, 280 |
| Build | 112 x 96 | 240, 248 |

Info strip on Windows: 600 x 48, top center below the HUD bar (x 660, y 56). Each button shows its key in a corner at 12 sp.

### 4.6 What each control does

| Control | Tap | Long press or second tap |
|---|---|---|
| Build | Builds the ghost piece (one command), then shows the next ghost. Disabled with a reason when the ghost is refused | Hold: repeats (4.12) |
| Direction Left, Straight, Right | Sets the target direction | Tap the active curve again: next curve size. Long press: size list |
| Slope ladder | Sets the target slope | Tap active Steep again: Vertical, where allowed. Long press: list |
| Bank trio | Sets the target bank | Tap active Lean again: level 2, where allowed |
| Lift | Turns the type's lift on or off for the pieces that follow | |
| Extras | With no extra on: opens the Extras tray (4.15). With one on: turns it off | Long press: opens the tray |
| Elements | Opens the element picker (4.14) | |
| Switch end | Moves the build point to the other open end (4.17) | |
| Demolish last | Removes the piece at the build point (4.13) | Hold: repeats |
| Undo | Undoes the last action on this ride (4.13, section 6) | Long press: shows what it would undo |
| Context action | Close circuit, Join, Test, a repair after a failed test, or Make this climb a lift, whichever applies (4.15, 4.16, 4.20) | |
| Info strip | Opens the ride stats sheet: every live readout, piece count of 600, block count and maximum trains (coasters) or the vehicle limit (other tracked rides) | |
| Follow | Recenters on the build point and turns Follow on | |
| Close builder | Leaves the builder. An open circuit stays in state Building; a toast says "Big Loop isn't finished. Tap it to keep building." | |
| Tap on a built piece of this ride | Selects it and opens the piece popover (4.18) | |
| Tap elsewhere in the world | Nothing, so a stray tap never leaves the builder | Long press: name of what is there |

### 4.7 The ghost

- The ghost is the next piece drawn see-through at the build point, with its supports drawn as thin lines down to the ground.
- Chevrons along the ghost point in the direction trains will run. This matters when building backward (4.17).
- A footprint shadow: the tiles the piece covers are outlined flat on the terrain under it, so its position on the grid reads at once in an isometric view.
- Valid ghost: solid outline, light fill, a check mark icon at its end. Refused ghost: dashed outline, hatched fill, a crossed circle icon at its end, and the reason in the info strip. Color differs too, but outline, fill pattern and icon carry the meaning without it.
- The ghost outline and the build point marker are drawn over everything else, so a loop or hill already built never hides them. (How is the art-dev's choice; the requirement is that they stay visible.)
- Tapping the ghost does not build it. It expands the info strip for 3 seconds with the piece's full name, cost and height change.

### 4.8 Height marks

- A vertical height line runs from the ghost's end straight down to the terrain (or water, or the object below), with a tick every 2 m and a label at the top: "18 m" above ground. When the piece changes height, the label shows the change too: "18 m, up 2".
- A 5 by 5 tile grid is drawn on the terrain around the build point while the builder is open, so the line's foot lands on a visible tile.
- The highest point of the ride and the type's height limit are in the ride stats sheet. When the next piece would come within 4 m of the limit, the info strip says "2 m below this coaster's height limit".
- Underground: below the surface the height line is drawn as a dashed line up to the surface with the label "6 m below ground", and the Underground view turns on by itself while the build point is below the surface. The build point here is the end of the ghost (or the station being placed): it is below when it is under the lowest corner of its tile. Line 1 of the info strip says "Ends 6 m below ground" in place of "Ends at 9 m". Going down and coming up use the same slope buttons; nothing else changes.
- The same height line and label appear on the ghost of paths and scenery (5.2, 5.3).

### 4.9 Clearance preview and reasons

Before any commit, the tool calls `Park.check()` for the ghost. If the result is refused:

- each colliding tile is outlined with a crossed box at the height of the conflict;
- the object in the way gets a dashed outline of its own;
- the info strip's first line is replaced by the reason in words;
- Build is disabled and shows the crossed circle. Pressing it anyway repeats the reason with a short shake (no shake with reduce motion).

Reasons, with the text the player reads (exact strings go to the translation table):

| Reason | Text |
|---|---|
| Object in the way | "Blocked by {object} at {height} m." Example: "Blocked by Burger stall at 0 m." |
| Too little clearance | "Too close to {object}: this track needs {n} m of space, there is {m} m." |
| Own track | "The track would run into itself here. Turn the other way, or take pieces off the end." (no piece number: nobody counts pieces; the refused ghost is red where it happens) |
| Land not owned | "Not your land. Buy it with the Land tool." |
| Outside the map | "Outside the park map." |
| Too high | "Too high: this coaster can reach {max} m above its lowest point." |
| Into the terrain, in a park without underground building (track, stations, paths, gates and stalls alike) | "Terrain in the way. Underground building isn't available in this park yet." On the track while it goes down, where "higher" can't help: "The ground is in the way of a steeper drop. Pick Down, or Flat to level out." when the selection is steeper than the end, else "The ground is in the way. Undo the last piece, then pick Flat one piece sooner." |
| Below bedrock | "Too deep: track can't go below the bottom of the map." |
| Too close to water | "Too close to the water: track needs 1 m above it." |
| Not enough cash | "Costs {cost}. You have {cash}." |
| Ride not closed | "Close {ride} to change its track." with a Close ride button (56 dp) in the strip |
| Piece limit | "This ride has reached 600 pieces." |
| One photo section | "This ride already has a photo section." |
| No piece for this target | "This coaster can't {action}. Pick {suggestion}." (4.4) |
| Station length | "Stations are 2 to 12 tiles long." |
| Feature not researched (DESIGN 10.2 rule 2) | "Needs research." On a saved design: "Needs research: corkscrew." |
| Feature set to "Not in this scenario" (rule 2) | "Not available in this park." On a saved design: "Not available in this park: corkscrew." |
| Element too tall here (rule 3) | "Too tall here: 26 m loop, 14 m left." |

DESIGN 10.2 decides where each kind of failure shows, and this window follows it:

| Rule that fails | What the player sees |
|---|---|
| 1. The type can never build it | The control, variant or element tile is hidden. Its slot stays empty so nothing else moves (4.21) |
| 2. Not researched, or not available in this park | The control, variant or element tile is shown disabled with a lock icon (not researched) or a crossed circle (not available) and the reason in words under its name or on tap |
| 3. Too tall here | An element tile is shown disabled with a crossed circle and the numbers. An ordinary slope button stays enabled, because the button sets a target and a flatter piece toward it may still fit; the ghost is refused with "Too high" in the strip |
| 4. Collision, land, map edge | The ghost with the clearance preview above, the reason in the strip, Build disabled |

The check is the same command check in all four cases (ARCHITECTURE 5.4). Only the display differs.

The reason comes from the error code and data in the `CommandResult` (which object, which heights). The tool turns code and data into text; the simulation never builds UI strings.

Warnings are not refusals. They show in the info strip with a triangle icon and the word "Warning", and Build stays enabled:

- "The train may not get here. Add a lift or a steeper drop." (the energy estimate in DESIGN 10.8)
- "Tunnel: costs more underground." (the next piece is wholly under the ground, so it costs half as much again, ECONOMY 2.4. A rough ride warning or the height limit warning comes first.)
- "{n} m below this coaster's height limit."
- "Too low to level out after this piece. Pick Flat now." The ghost goes down, and after it the shortest pieces back to flat would end below the ground (TrackTool.no_room_to_level, TrackTool.level_out_drop). It comes first of all warnings, because building that piece is a dead end the player only finds one piece later. Not in a park with underground building, where the track goes on in a tunnel.

### 4.10 Info strip and live readouts

Two lines of 14 sp text, 48 dp tall (56 on the Fold5):

- Line 1, the next piece: name, cost, end height, status. "Gentle up, lift. $93. Ends at 9 m. OK." When refused, the reason replaces this line.
- Line 2, the ride: where the ride is heading, the train's estimated speed where the next piece starts (DESIGN 10.8), total cost and cash, in that order. "Heading for: a bit wild. Suits about half. About 14 m/s here. Ride $18,240. Cash $4,100." With money off: "Heading for: ... About 14 m/s here. 12 pieces." The strip cuts from the end, so where it is too narrow (200 % text) cash goes first and the heading last.
- "Heading for" is quiet: plain ink, no frame, no row of its own. It shows once the track has a drop of 4 m or more, and it changes only when a piece is built or undone, never on a ghost tap. It is the test's own rating applied to the track built so far (TrackQueries.heading: one guess per built piece, kept until the track changes, replayed into a lap record and rated like the test; a long track is judged a few pieces a frame). The words: intensity gentle, lively, thrilling, a bit wild, wild, too wild; guests suited nearly all, most, about half, some, few. Below half it adds one tip from the force that drives it: "Wider, leaning turns help.", "Gentler dips help.", "Rounder hilltops help." or "A lower drop helps." At the last piece it is within 7 points of the test's "Suits about" on 35 of the 37 built-in designs.
- Warnings take line 1's place, with a warning mark, when the estimate says the next piece would ride too rough. They never stop Build. The limits are the ratings' own (RATINGS X01 and X03), so a warned piece is one that would make the ride "too intense":
  - Sideways over 1.4 g: "Too sharp at this speed. Lean it, or use a larger curve." When the type has no more lean or no larger curve, only the one that helps is named; when neither is left: "Too sharp at this speed. Slow the train first."
  - Vertical over 4.5 g: "Too hard a dip at this speed. Change slope more gently."
  - The train may stall: "The train may not make it up here." This one comes first.
- Picking Left or Right (not tapping it again to change size) starts the curve at a size and lean that ride well at the estimated speed. It tries the size picked so far, then more lean, then each larger size, all within what the type allows. With "Bank follows turn" off, only the size changes. If nothing rides well, it picks the gentlest and the warning shows. The player can change both afterwards.

The ride stats sheet (tap the strip) adds: length, highest point, pieces used of 600, the type's limits, and for coasters the block count and maximum trains (DESIGN 10.6). Other tracked rides use spacing, not blocks, so they show "Vehicles: up to {n}" from ROSTER 2.6 instead. With money off (sandbox) every cost and the cash are hidden.

Every readout in the strip and the sheet is either part of the ghost's command check (cost, clearance, end height) or a pure calculation from the built pieces (length, highest point, piece count, blocks, the energy estimate). None of them runs the physics, fills a cache or draws a random number (DESIGN 22.9, ARCHITECTURE 5.4). The energy estimate is a simple sum with friction, so it says "About". Ratings and capacity are not estimated in the builder at all: until a test passes they are "not known yet" (8.2).

- Trees in the way: the map's own trees and plants give way to whatever the player builds (DESIGN 5.3). When the ghost would clear some, the strip adds "Clears 3 trees." after the price, in every placing tool (track, rides, stalls, paths, scenery, land, saved designs), and each of those trees gets a tile outline under the ghost. Planted scenery still refuses.
- Connect (RideLink) may lead a queue or an exit path through the map's own trees. A tree tile costs two and a half steps in the plan, so a way takes the usual step round a lone tree and goes through a wood when the way round is longer. The card's note says "Clears 3 trees." and the trees are outlined with the plan's ghost. One Undo plants them again.

### 4.11 Camera in the builder

- On opening: the zoom goes to 40 dp per tile unless the player is nearer, and Follow is on (3.2).
- After each Build the camera keeps the new build point in the middle of the free view.
- When a large ghost (a loop, a helix) does not fit in 80% of the free view, the camera zooms out just enough to fit it, and stays at that zoom.
- Pan turns Follow off; the Follow button shows an outlined icon instead of a filled one, and its label changes from "Following" to "Follow". When the ghost is off screen with Follow off, a 48 x 48 arrow at the free view edge points to it; tapping it recenters.
- Rotate buttons and twist rotate about the build point and keep Follow on.

### 4.12 Build and hold to repeat

- Tap Build: one piece.
- Press and hold Build: one piece at once, then after 400 ms one more every 250 ms (four per second) while held. The ghost and height label update between pieces so the player can release at the right height.
- Holding stops by itself, before building, when the next piece would be refused, when the next piece would leave no room to level out (the warning in 4.9), when the circuit or a gap closes, when the next piece is an element (elements never repeat), and when cash runs short.
- The hold is told once a run: on the third Build in a row with the same selection, when none of them came from a hold, the strip says "Tip: hold Build to lay several pieces." A player who has held Build once is never told.
- A held run is one action per piece on the undo stack, so one Undo removes one piece. (A held run could be one entry, but then one Undo after an overshoot would remove the whole lift.)
- Haptics: a short tick on each piece on Android, off with reduce motion.

### 4.13 Undo and Demolish last

Both remove the last piece. They are different tools for different moments.

| | Undo | Demolish last |
|---|---|---|
| What it removes | The last action on this ride, whatever it was: a piece, a list of pieces (close circuit), a demolish, a modifier change, the station | The piece at the build point, always |
| Works after a reload | No. The undo stack is per session (DESIGN 21.2) | Yes |
| Works after other actions | Only while the newest entry on the park's undo stack belongs to this ride. Otherwise disabled: "The last change was not on this ride." | Yes |
| Can bring a piece back | Yes, undoing a demolish puts it back | No |
| Money | 100% refund for a build under DESIGN 21.2; for a modifier or speed change, exactly the amount charged or refunded is reversed | The demolish refund (ECONOMY 3; 100% for a ride never opened) |
| Hold to repeat | No; one tap per step | Yes |
| Place | Right thumb, next to Build | Left thumb, bottom of the tools column, far from Build |

Demolish last on a ride that has been open asks once per builder session: a card "Demolishing refunds {percent}. Continue?" with Demolish (120 x 56) and Cancel. Undo never asks.

There is no redo (assumption 19.9). Undoing a piece by mistake costs one Build to put it back, because the selection did not change.

### 4.14 Elements picker

- Elements opens a picker over the free view, never over the thumb groups. It is a grid of element tiles, 96 x 72 dp each (112 x 88 on the Fold5), with a drawn icon and a name. No scrolling: the largest set is 6 tiles in two rows of three (the inverted, stand-up and outrider coasters allow all six families in ROSTER 2.3). The water coaster has S-bend and Helix plus its 2 water tiles.
- Tiles: Vertical loop, Corkscrew, Inline roll, Half loop, Helix, S-bend; Water trough and Splashdown on the water coaster; Splash pool on the splash boats; Station on transport rides (4.21). Each is one tile, not one per variant.
- Picking a tile closes the picker and makes the ghost that element. Its variants are chosen with the normal controls: Left and Right flip left and right versions (corkscrew, helix, S-bend); Up and Down pick rising or falling versions (helix, half loop); the curve size variant picks medium or large helixes. The info strip says "Corkscrew, right. Left or Right to flip."
- Build builds it once. The selection then returns to what it was before (4.4).
- Picking Elements again while an element is the target cancels the element.
- An element the type can never build is hidden (DESIGN 10.2 rule 1). An element the type can build but that is not researched, set to "Not in this scenario", or too tall here is shown disabled with its icon and reason under the name: "Needs research" (lock), "Not available in this park" (crossed circle), "Too tall here: 26 m loop, 14 m left" (crossed circle). Tapping it repeats the reason. The height reason is a pure calculation from the element's height and the ride's lowest point, recomputed when the build point moves.
- The picker closes on Back, Esc, a tap outside it, or Elements again.

### 4.15 Modifiers: lift, launch, brakes, block brakes, photo

Modifiers are flags on a piece (ARCHITECTURE 7.2). The window gives them two homes:

- The Lift button is the type's chain lift (the lift on the flume, rapids and splash boats). It is a toggle and stays on until turned off or dropped by rule 1 (4.4). Lift applies to upward pieces only (DESIGN 10.1). It is hidden on types with no lift: the powered rides, the go-karts and the chairlift. Lift speed is a ride setting in the ride panel (8.2).
- The first climb of a coaster gets the chain by itself. Picking Up (or Steep up) on a coaster with a chain lift, building forward, while no piece of the track has a lift or a launch yet, turns Lift on, and the strip says "Lift on for the first climb. Tap Lift to take it off." It is the climb a train leaving the station can never make alone. Later climbs ride on their speed and stay as the player set them. Boats and rafts (a current drive) get Lift on every climb, as before. The rides with their own drive (powered, launched only) are left alone.
- A lift that stops below the top: when the ghost piece still climbs without the chain and the piece before it has one (the player turned Lift off before levelling out), the strip warns "Keep the lift on until the top." Tapping Lift then keeps Flat: the piece that levels out takes the chain over the crest, and the chain turns off by itself on the first level piece after it. (Lift on flat track still picks Up as well, but not while the track still climbs.)
- A climb the train may not make: when the guess (4.10) says the train stops on a built climb, the strip shows "The train may not make it up here." and the same words come once as a notice for that spot, not on every tap. When a chain on that climb fixes it (TrackArea.lift_climb), the context button reads "Make this climb a lift" and puts the chain on every piece of that climb in one undo step. "Close circuit" wins the button when both apply, so closing is never hidden; the failed test then offers the same chain as its repair.
- After a failed test with a one tap repair (TrackArea.repair), the context button shows the repair with its price ("Make this climb a lift, $305") in place of Test. It runs as one undo step and starts a new test at once.
- The Extras button opens a tray beside the tools column: one chip per extra the type has, 128 x 48 dp each, in a column: Brakes, Block brake, Launch, Photo section. Brakes, block brakes and launch apply to flat straight pieces, photo to flat or gentle pieces (DESIGN 10.1). Picking one closes the tray and makes it active; the Extras button then shows its name, and one tap turns it off.
- Launch is an extra, not the Lift button, because the launched coaster has both a chain lift and a launch (ROSTER 2.3). Launch speed is a ride setting (8.2).
- Block brake is a coaster extra only: the other tracked rides keep vehicles apart by spacing (DESIGN 10.6). Where ROSTER 2.3 marks it R, the chip shows "Needs research" until researched; the wild mouse, spinning coaster and vertical drop coaster have it from the start. Photo is R on every coaster. A chip whose feature is "Not in this scenario" says "Not available in this park". The block count and maximum trains are in the ride stats sheet.
- On the nine other tracked rides the tray holds only what their families include (ROSTER 2.6), which is nothing on most of them, so Extras is hidden there.
- New brake pieces start at a default brake speed per type, which ROSTER does not set yet (assumption 19.5). New block brakes release at 2 m/s (DESIGN 10.1). The speed is changed per piece in the piece popover (4.18).
- A block brake too short for the train the test sent onto it (TrackRide.short_blocks) is named after the test, on a track that runs or can run two trains: line 2 of the strip says "This block is too short to stop a train at 54 km/h. Make it longer or slow the train first." (the speed in km/h, rounded). It ranks below any refusal. TrackTool.show_short_block selects that piece and brings it into view, for a tap on the strip. After a load the test is worked out again a share of each frame first, as for the rough spots.
- When such a block has stopped a train hard (TrackRide.hard_stop_g), the ride's Status tab adds, in its warning lines: "A block brake stops trains hard (2.9 g). Make it longer."

### 4.16 Finishing the coaster ("Finish it for me")

Decision of 2026-12-28: closing a coaster is hard, so the game finishes it from where the player stopped, in a style the player picks. The engine side is TrackFinisher (SIMPLE, GENTLE, WILD). The paragraphs below were written for the older Close circuit and still hold for a line ride, which keeps Close circuit and its limits (4.16 as written). For a coaster and the other tracked rides this is how it works now:

- The context button says "Finish it for me". It shows as soon as the track has 3 pieces past the station and stays, however far or high the open end is: the finisher deals with that. There is no hint about distance or height any more. A shuttle keeps "Finish the track" (4.16a). Keyboard C is the same tap, also as Cancel during a search, with the same 400 ms guard. A tap on Cancel the guard ignores gives the small refused sound; the key gives none.
- One tap looks for the Simple finish at once and shows it as the ghost. Three large chips sit at the bottom of the free view, between the two button columns on every screen (the open inner screen too, where the view gets all the room above them), each with a picture and a word: Simple (a straight run to a flag), Gentle (a low wave), Wild (a tall hill and a loop). The chosen one is yellow and has a check mark. Every tap on the button starts at Simple and it is never remembered as anything else. A tap on another chip looks for that style (the old search is dropped, the old ghost stays until the new one is found). "Another one" shows under the chips for Gentle and Wild only and steps to the next finish of that style.
- Only the styles the game has are offered (ToolText.finish_styles, from TrackFinisher.styles_ready, Simple always). With one style there is no chips card at all: Finish it for me goes straight to the Simple way, with Build and Cancel, and the view keeps the room the card would take. With two, only those two chips show. The Info page and the tutorial promise only those styles too.
- The styles (Simple, Gentle, Wild, from TrackFinisher.styles_ready()). Simple is chosen every time the strip opens, also after a Gentle or Wild finish was built or cancelled. Under the chips one line says what the chosen style is: "Simple goes straight home.", "Gentle goes on calmly.", "Wild goes on fast." A Gentle or Wild search takes seconds (a search takes 8 ms of each frame for its first 300 ms, by the UI clock, and about 22 ms after that; the finish does not depend on the share). At once the strip says "Looking for a gentle finish..." (or wild) with "Gentle goes on calmly. Tap another style, or Cancel." under it, the chip asked for is marked, the big button says "Build" and is off, and the context button is Cancel. The finish that was on screen stays drawn but cannot be built. A tap on another chip drops the search and starts the new one. Cancel (or Back) drops the search, the ghost and the chips and builds nothing. The button that starts Finish it for me turns into Cancel under the same finger, so a Cancel on it is ignored for 400 ms after the tap that started the search (the tools' clock). Back and Close work at once. Another one is drawn off while a finish is looked for. When Gentle or Wild found nothing, the finish is Simple's (TrackFinisher.plain): the strip says "No wild finish found here. This is the simple one." (shorter in a narrow strip, down to "No wild one found: Simple's."; it never says there is no room, because the game does not know why). When the finisher says the coaster is already wild (TrackFinisher.plain_why is "wild_enough"), the words are "This coaster is already as wild as guests can take. This is the simple finish.", shorter "Already as wild as guests can take: the simple one." and "Already as wild as can be: Simple's." (plain_why "not_found" keeps the words above), the Simple chip is the one marked, and there is no Another one. "Another one" asks the finisher to skip the finishes already shown in the style now chosen (TrackFinisher.shown, cleared when the style, the track or the strip changes, and never holding Simple's). When it has none left (no_more), the finish on screen stays with its price and Build, the strip says "No other one found.", and Another one is off for that style.
- The strip says what it lays before the player pays. Line 1: "12 pieces, $3,400." (no price with money off; the price is what Build really charges, the new pieces less what the pieces taken off pay back: when that is nothing, "30 pieces, paid for by the 9 taken off." (shorter in a narrow strip: "30 pieces, no charge."), and when money comes back, "30 pieces. You get $120 back." or "30 pieces, $120 back."), then, only when the finish does it, "Adds a lift on piece 4." (or "Adds a lift on pieces 2 to 6." for one run of pieces next to each other, "Adds lifts on 2 climbs." for more runs; new chains only, numbered as the player counts, the station being piece 1), "Adds brakes.", "Goes under the ground." when adds["under"] is above 0, and "Raises the launch speed." or "Lowers the launch speed." when the finish changes it (all read from TrackFinisher.adds). The launch sentence is the first to go when the strip is too narrow. When the route has brakes, the sentence about brakes on the player's own pieces is left out. After Build, the camera frames the whole finished ride in the free part of the screen, once. The big Build button always has words: "Build 20 pieces", then "Build 20", then "Build"; "Place entrance", then "Entrance", then "Entry". "Circuit closed." has the good mark while the entrance has a place to go, and the refused mark with "No room for the entrance beside this ride." when it has none. Taking pieces off is always said with its number on line 2 Both lines are left aligned. Line 2: "Passes the test. Suits about 70% of guests." or "May not pass the test." When it has to take the player's last pieces off first, line 2 starts: "Takes off your last 2 pieces first." (or "your last piece"), and a pin marks the first piece that comes off. On the cover screen the strip is never more than two short lines. The price is what the whole batch costs, less what the pieces taken off give back. Build is labelled "Build {n} pieces" with n the pieces it lays.
- The view is fitted once for each finish that is found. First the whole ride, the finish and the station together are tried inside the free view (the room the strip, the chips and both button columns leave); that is used when it fits at 6 dp or more. If it does not, the station, the open end and every new piece are fitted, and for this the camera may go below the pinch's 6 dp, down to 3 dp (CameraRig.ZOOM_FLOOR), as far as needed and no further. A pinch never goes below 6 dp, and a pinch from a lower zoom does not jump: pinching out stays put, pinching in goes up from where it is. The same floor holds for the framing after Build. On a small free view at 200% text a very large ride can still be cut off at 3 dp. When a tap on another chip finds a finish that is all in view already, the view does not move.
- While the finish shows, the context button says "Cancel" and is quiet. Only Build is orange.
- While it looks, the strip says "Looking for a way..." and Build waits. The search runs a share of each frame, so the picture never freezes. A quick tap on another chip drops the old search.
- Build lays everything as one batch and one undo step (pieces off, chains on, new pieces). Undo takes all of it back, piece for piece. Cancel (the context button, Back, or any change to the track) leaves the track as it was. After Build the next step is Test.
- When nothing works, the strip says in one sentence what to do and the chips stay so another style can be tried: "No way back yet. Turn toward the station first.", "No way back from here. Take a piece or two off, then try again.", or for Gentle and Wild "No gentle finish here. Try Simple, or take a piece or two off." When something stands in the way at the open end or behind the station, the line names it and says what to do ("The hill is in the way ..."). The same check warns on the station ghost, in amber, before anything is built: Build station stays on. While a finger drags, it waits until the ghost has rested for 250 ms. The tutorial park has no such warning.
- Each chip is at least 48 dp, and grows with the text so no word is cut. They keep clear of the other controls and of the strip, and the free view stops above them so the ghost stays in sight.

### 4.16-old Closing the circuit (a line ride, and the first text of this feature)

- When the build point is near the station's other end, the builder (coaster-engineer's builder logic, ARCHITECTURE 7.2) searches for a closing route: at most 20 pieces, using only straights, gentle slopes and curves the type allows, with no collisions, inside a fixed search budget counted in steps. The search is a pure calculation: it reads the world and checks pieces, and changes nothing (DESIGN 22.9). It can take a second on a phone, so it runs only when the player taps. The context action shows "Close circuit" when the open ends are within 35 tiles and 32 m of height of each other (what 20 pieces of gentle slope can come down). When the search finds nothing the strip says "No way back from here. Build closer to the station.", or the reason the search gives: "Too low to level out here. Take a piece off." (the end is too near the bottom of the map) or "No way fits from here. Take a piece or two off and try another way." (near the station, nothing fits).
- While Close circuit is hidden because the end is more than 32 m above or below the other end, or more than 35 tiles from it, line 2 of the strip starts with a hint: "Come down below 32 m to close the circuit." (or "Come back up near the station's height to close the circuit.") or "Come closer to the station to close the circuit." It shows only once the track has 10 pieces or more (TrackTool.HOME_PIECES), so the first pieces, which are not heading home yet, get no hint.
- When the guess says the train stops on the built track before its open end, no way home can be judged, but one is still found and offered, the shortest as it comes (TrackQueries.close_circuit). That second search also runs a share of each frame, so the game never stops for it. The test then fails where the train stops and offers its repair, a lift over the top. Close circuit never says "No way back" for a track it can close.
- Tap it: the strip says "Looking for a way back..." and Build waits. One frame is drawn with that message before the search starts, so the game never freezes with nothing on screen. More taps meanwhile do nothing. Leaving the builder, changing the selection or switching ends drops the search, and so does any change to the track. Then the whole route appears as one ghost with its cost in the strip, and Build is labelled "Build {n} pieces".
- The route ghost is judged before Build, on a planning copy of the track (TrackQueries.route_estimate): the worst a rider feels on any of its pieces, and whether the train gets over each. When it rides too rough the strip warns, in a line short enough for the narrowest strip: "This way home turns too sharply. Guests won't ride it.", "This way home dips too hard. Guests won't ride it." or "The train may not make it over this way home." Build still lays it. The player can cancel the route and take the track on further first, so the turn home has room to be wide. (The closing search sometimes falls back to a tight unbanked curve at full speed; that is reported to the coaster-engineer.)
- An Undo while the route ghost shows goes back to piece by piece. It never searches again by itself.
- Tap Build: the route is built as one batch command and one undo entry (DESIGN 21.2, ARCHITECTURE 5.4). Tap the context action again (now "Cancel route") or change the selection to go back to piece by piece.
- If the player builds piece by piece and the last piece meets the station end exactly, the circuit closes by itself and Build is labelled "Build and close" for that piece.
- After closing: the build point disappears, the ghost is gone, the context action becomes Test, and the entrance and exit spots are shown (4.19).

### 4.16a Finishing a shuttle track

A shuttle type (the twin spike, DESIGN 9.5) runs out and back on an open track and never closes. Its builder never offers Close circuit.
- The context action is "Finish the track", from the first piece after the station on.
- Line 2 of the strip says what is still missing, as the next step, until the track is ready:
  - "Add a spike at this end: Steep up, then build until it climbs steeply." while the end being built does not climb steeply (slope 2 or more on its last piece).
  - "Now the other end: tap Switch end and add a spike there." once this end has its spike.
  - "Add a launch: tap Extras, choose Launch, then build a straight." when there is no launch piece.
  - "The two ends meet. A shuttle needs two spikes that stay apart: take a piece off." when the ends join.
  - "Ready: tap Finish the track." when nothing is missing. Line 1 then says "Ready to finish." in place of a refused next piece (a spike at the height limit, say).
- Tapping Finish the track while something is missing says the same next step and changes nothing.
- When ready, the tap sends one track_finish command, one undo entry. The notice says "Track finished. Place the entrance and exit, then Test." Line 1 says "Track finished." and the entrance and exit spots show, as after closing a circuit (4.19). Undo opens the track again.
- The guess's "The train may not make it up here." is not said for a shuttle: its train is meant to stop on the spikes and roll back.
- Brakes next to the station (Extras, Brakes) stop the train coming home. Once both spikes and the launch are built, and until a test has run, line 2 says "Add brakes next to the station so the train comes in slowly." while there are fewer brake pieces in a row from the station (both sides counted) than one for each 4 m/s of launch speed (6 at the usual 24 m/s). It is a hint: Finish the track and Test still work. Without enough brakes the test fails with "The train came in too fast. Add brakes before the station."

### 4.17 Building backward and switching ends

- A station has two ends. Track can be built from either. A track with a gap (4.18) is built on only from the near end of the gap.
- Switch end moves the build point to the other open end and the camera follows it. The selection is kept.
- At the station's back end the builder builds backward: the direction and slope buttons describe the track as seen walking away from the station, against the trains. The chevrons on the ghost show that trains run toward the station, and the info strip begins "Building backward:".
- Modifier rules use the train's direction: Lift is allowed on a piece that goes down when walked backward, because trains climb it.
- Close circuit works from either end.

### 4.18 Editing a piece in the middle

Goal: change a hill in the middle of a finished coaster in at most 9 touches, plus the new pieces the player builds. The rest of the track stays standing.

**The piece popover**

- In the builder, tap any built piece of this ride. It is outlined and the piece popover opens beside it, on the side away from the thumb groups: a list of 48 dp rows, 240 wide (280 on the Fold5). On an open or testing ride the builder is not open. Edit track (8.2) closes the ride and opens the builder in one tap, so this is never a dead end.
- Rows, top to bottom:
  - The piece's number, name and the cost it was built for: "Piece 16. Large vertical loop, right. $1,850."
  - "Cut out from here to..." (primary look).
  - A toggle for each modifier its family allows (Lift, Brakes, Block brake, Launch, Photo, DESIGN 21.2). On brake and block brake pieces a speed stepper, 0 to 30 m/s in 1 m/s steps.
  - "Effects" (4.20a) on a coaster.
- Changing a modifier or a speed is one command and one undo entry (DESIGN 21.2). Each toggle row shows its cost before it is made, from the command check:
  - "+$84" when the new piece costs more (charged as construction).
  - "refund $42" when it costs less (refunded at the demolish rate: 100% on a ride never opened, else 50%).
  - A speed change is free, and the stepper says so.
  - Either change marks the ride "needs test", and the popover says "Needs a new test" under the row.

**Cut out from here to...**

1. Tap "Cut out from here to..." (TrackTool.start_cut). The popover closes. The piece it was opened for is the first piece. The strip says: "Now tap the last piece to take out, or the same one again for just that piece." Without a chosen piece the strip says "Tap the first piece to take out." first.
2. Tap a second piece. Tapping the same piece again picks just that one. A later tap moves the last piece.
3. The span is shown before anything happens:
   - The tiles under every piece from the first to the second, both included, are marked as Demolish marks them (hatched, refusal look).
   - The strip says: "9 pieces, refund $1,240. Tap Cut out." Without money: "9 pieces. Tap Cut out."
   - The Build button reads "Cut out 9 pieces" and does the cut. The hatching and the words carry the meaning, so it never rests on color alone.
   - A refused span says why on the strip, and Cut out stays disabled (the reasons below).
4. Cut out takes the span away in one command, with one undo entry. Undo puts every piece back.
   - With a mouse, the same two clicks, then Cut out or Enter.
5. Back or Cancel leaves Cut out with nothing changed, and the builder stays open.
6. Which pieces: the span is the pieces between the two taps in the train's direction from the station, so the order of the taps does not matter.
   - Station pieces are never in a span. A tap on one says: "The station stays. Pick pieces of track." and keeps what was chosen.
   - On a track that is not closed yet, a span must run to the open end: "On a track that is not closed, take pieces out from here to the open end."
   - Track built backward from the station's back end (4.17) can only be taken out up to its end: "This part was built backward from the station. Take it out from here to its end."

**The gap**

- After the cut the track has an open end on the station's side and a loose stretch beyond the gap, which stays standing as it was.
- The build point moves to the near end: the end of the piece before the gap, in the train's direction. All building happens from there. The camera brings that end and the gap into the free view (4.11), zooming out just enough to show both ends.
- What the player sees at the gap:
  - At the near end: the usual ghost of the next piece (4.7), with the current selection.
  - At the far end, where the track goes on: a join mark. It is a see-through ring round the rail end, with an arrow pointing back along the track and the label "Joins here", drawn in the build point's color with a dashed outline.
  - Height marks (4.8) at both ends.
  - The other built pieces at their normal look. No ghost of the old pieces stays behind.
- The strip says "Gap of 9 pieces. Build on, then Close circuit." when the cut is made, and keeps it on line 2 while the gap is there; after the first new piece line 2 says "Gap in the track. Build on, then Close circuit." Line 1 keeps the usual piece readout for the near end. The selection is kept from before the cut, so a player who changes one hill starts with the pieces they last used.
- There is no building from the far end. Switch end is hidden while there is a gap: the near end is the only open end to build from.
- The big button stays "Build" while there is a gap, even on a ride with no entrance yet. The entrance and exit spots come back once the circuit is closed (4.19).
- The new pieces are built as usual, with holds, warnings and refusals. A piece that ends exactly on the join mark, matching its height, slope, bank and heading, is labelled "Build and join". Building it closes the circuit. The notice says "Circuit closed. It needs a test before it opens." (or, when the entrance or exit is still missing, "Circuit closed. Place the entrance and exit, then Test."). Line 1 of the strip says "Circuit closed." and line 2 starts with "It needs a test before it opens." until a test runs.
- Close circuit (4.16) works across the gap. The search looks for a way from the build point to the join mark instead of to the station. The route shows as one ghost, and Build is labelled "Build {n} pieces", as in 4.16. The context button keeps its label "Close circuit".
- A track with a gap counts as not closed. Test and Open say "There is a gap in the track. Close it in the builder." until the gap is joined. Leaving the builder keeps the gap, and so does a save. The ride panel's Edit track comes back to the near end.
- Nothing in the cut changes the pieces that stay. Their modifiers, effects (4.20a) and paint stay as they were.

**Touch count for a hill change on an open coaster**

| Step | Touches |
|---|---|
| Tap the coaster: ride panel | 1 |
| Edit track: closes the ride, opens the builder | 1 |
| Tap the first piece of the hill | 1 |
| Cut out from here to... | 1 |
| Tap the last piece of the hill | 1 |
| Cut out | 1 |
| The new hill: Up, hold Build, Down, hold Build, Flat, hold Build | the player's own |
| Close circuit, then Build {n} pieces | 2 |
| Test | 1 |
| Total, without the new pieces | 9 |

Today the same change costs 19 touches and a 15 s hold of Demolish last (4.27a).

**What the simulation needs** (for the coaster-engineer, to this text)

- **Cut a span.** One command that takes out pieces i to j of a ride's track and leaves the rest standing. It refunds at the demolish rate, and its inverse puts the same pieces back. It is refused when the span holds a station piece, and its check prices it for the strip.
- **One open end and a loose stretch.** The rest beyond the gap stays standing as one loose stretch. Building and Undo work at the near end only. A cut inside track built backward from the station is refused unless it reaches that track's end.
- **Join check and search.** A piece that meets the start of the loose stretch exactly closes the circuit. The closing search can aim at it.
- **Saves.** A save holds the gap. Older saves load unchanged.

### 4.19 Entrance and exit

- After the circuit closes, every valid entrance spot beside the station platform is marked with a dotted tile outline and an arrow in. Tap one: the entrance is placed there, facing away from the platform (one command, undoable). The remaining valid spots then show an arrow out; tap one for the exit. As for flat rides (5.7), one spot is suggested and Build places it.
- The marks stay until both are placed. They can also be placed later from the ride panel (8.2): Place entrance, Place exit (each 120 x 48), which open the same marks.
- Moving one: tap it in the builder, then Move in its popover, then tap a new spot.
- Connect for me and walls: a wall, hedge or fence on a tile edge stops a path piece from joining the piece across it (the path command refuses it, DESIGN 18.1), so the plan reads the same rule (RideLink.walls_beside, from WorldArea.wall_between) for the queue and the exit path, on the ground and raised. It goes round a wall when the way round is shorter than ten steps more. When the only way is through, the plan takes that one piece down (a stack of pieces comes down from the top) in the same undo step, before any path is laid, and the card says so before the tap: "Opens a gap in the hedge." (or "Opens 2 gaps in the hedge and a gap in the wall."). Taking a piece down gives back its refund and costs nothing, so the price on the card is only the path, less any refund. A door (a gate piece) is never counted as a wall. A wall that may not come down (a roof stands on it, or it stands on land the park does not own) is never crossed, and when it shuts the only way the card says so and what to do: "Hedge stands in the way and can't come down. A roof stands on this wall. Take the roof down first."
- A station dug into the ground (DESIGN 5.9) gets its marks the same way, on the tiles beside the platform at its floor. With the Underground view on, a tap finds its tile at that floor. "Connect for me" then digs the queue and the exit path up to the nearest path: it goes over the ground where it can and digs only where it must, since each tunnel tile costs more.
- A test does not need them. Opening does (DESIGN 9.1); the Open button says "Needs an entrance and an exit" until both exist.

### 4.20 Test and watching the train

- Test is the context action once the circuit is closed (or the shuttle track has its ends). Tap it: the test starts (one command).
- The camera frames the whole ride in the free view and then follows the lead train when the ride is larger than the view. No extra touch is needed to watch.
- During the test the context action becomes "Stop test", and a "Ride it" button (120 x 48) is offered from Phase 5 (section 12).
- When the test ends a result card opens over the free view, 360 x 220 dp (Fold5 400 x 260):
  - Passed: excitement, intensity and nausea with their labels and numbers, up to three why lines (RATINGS 11), "Suits about {p}% of guests", and buttons Open ride, Ride panel, Keep building (120 x 56 each).
  - Failed: the reason and the piece ("Train stalled on piece 23, the vertical loop"), Show piece (moves the camera to it and outlines it), Keep building.
  - A train that rolled back or stalled inside a loop, roll or other element: a lift or a gentler climb does not help there, so the advice names the hill before it. With the engineer's cure (TrackArea.cure, how many meters higher, in half meters): "The train does not get through the loop. Start about 15 m higher before it." (ToolText.cure_words), with Show piece on the cure's segment. The player rebuilds; nothing changes by itself. Right after a load the cure waits until the test record is back (sore_pending). Without it: "Make the hill before the loop higher, or pick a smaller loop." (ToolText.element_fail_advice). Before the element is built, the strip warns the same way: "The train may not make it over this loop. Build a higher hill first, or pick a smaller loop."
- Test while paused: the test is queued (DESIGN 6.8). The card says "Test starts when the game runs" with a Play 1x button (120 x 56).
- Open after test (DESIGN 9.14): a toggle row (48 dp, off by default) in the ride stats sheet and in the ride panel's Status tab. With it on, a passed test opens the ride, and the card says "Opened" instead of showing Open ride. If the entrance or exit is missing, the ride stays Closed and the card says "Passed. Place the entrance and exit to open."
- The passed card shows the ratings the test just stored. Before a first passed test the builder never shows ratings or capacity (4.10).
- Rough spots. After a test of the track as it is now, the builder knows the pieces where riders felt too much or the train nearly stopped (TrackArea.sore_spots, worst first). The result card and the builder's context row show "Rough spots: {n}" (120 x 48, a warning mark and the count, never color alone). Each tap goes to the next one, round to the first after the last: the piece is outlined, the camera brings it into the free view, and the strip says what is wrong and the one change that helps, from the spot's cure: "2 of 3. Too sharp here: 3.4 g sideways, guests take 2.8. Lean this turn more." (TrackTool.next_rough, TrackTool.rough_words). A long press steps back. The list is worked out a share a frame after the test (TrackTool.rough_pending): until then the button says "Rough spots..." and is disabled. Changing the track forgets the list. The fix itself is the player's: lift and brakes through the piece popover (4.18), a lean, a larger curve or a longer slope by rebuilding the piece.

**One paid button for one change.** On the failed test card the park engineer's price button is the paid button. The one tap repair (TrackArea.repair, "Make this climb a lift, $305") stays only when it is not the engineer's change: it is gone when the engineer's steps are exactly the repair's commands, since two prices for the same change are a coin toss. When the engineer's price is the lower one the repair is not shown, and while he is still working out his price it waits (a dearer repair that does less helps nobody); with no plan from him it stands. When the park can pay the repair but not his plan, the repair stands, the same change or not (a grey button beside a buyable one helps nobody). The card and the ride panel read the money again while they are open: the repair comes and goes with what can be paid. When both show, the repair is the cheaper one and has a plain line under it saying what it does and nothing more ("Only puts the chain on this climb.", "Only adds the brakes by the station."), and the engineer's own lines say what he will do. "Fix it myself" and "Keep building" stay. The card reads the engineer's plan as it changes and shows or hides the repair, and fits itself to the screen again whenever its height changes and keeps its top where it stood, so the card grows downward and no button under a finger moves when the engineer's plan comes in (a card that would touch the screen's edge is centered again, as every card is). The engineer's lines run the full width under both buttons, so the second button stays where it was when his plan comes in. A card taller than the screen scrolls, with the title and X at the top of the scroll, room between the content and the scroll bar, and a tap outside still closing it.

**Short wide screens (a phone held sideways, under 480 dp tall) at 100% to 130% text** spend width to save height, so every button is in sight without a drag. The failed card puts "Test failed" as a small line above the reason in the one row with the X, shares one row between what the engineer will do and what comes of it, and starts at the top margin so growing never moves it. The passed card, after a fix too, puts its main button in the head between the title and the X. Larger text keeps one column that scrolls. The choice is made again whenever the screen changes while the card is open (the Fold folds or opens, the phone turns), both ways: the card is built again in the other layout and keeps what it shows (the engineer's plan, the repair, the rough spots button). Cards live through a change of shape (the Fold folds or opens, the phone turns): the builder keeps the result card and builds its content again at the new scale, and asks the Demolish question, the stats card and the effects card again as they were. A card the player closed on purpose has a way back: while the last test failed and the park engineer can help, the strip's second line says "The park engineer can fix it. Tap here." and a tap on the strip opens the result card again; the ride panel offers the engineer as well. On a short wide screen the card takes the whole width, so the buttons of a passed card (Open and ride, Undo the fix, Just open, Ride panel, Save design, Keep building) stand in one row. On the open Fold the card keeps its buttons off the crease (the card sits wholly below the band when it fits there with room, else above it).

**Undo the fix.** The finished test card of a ride the park engineer repaired or calmed has a quiet button, "Undo the fix", beside the other buttons (never the orange one), at least 48 dp. A line above the buttons says what it does with the money before the press: "Puts the track back as it was. You get $302 back." It takes the engineer's whole job back in one step (the job is one undo entry) and stops the test the job started. The track comes back piece for piece, with trains, name, colors, queue and exit kept. The button is there only while the job is the newest thing on the undo stack and the ride is not open. Building or undoing anything else, loading the park again or opening the ride takes it away. Every cent comes back, the fee too, like any undo. The line reads the real undo, so it says only what will happen.

**Undo is honest.** The Undo buttons (the HUD's and the builder's) are quiet (disabled) whenever a press would only be refused, and a press on a quiet one still reacts: it says in one short sentence what to do. "Stop the test first, then undo." (a test runs on that ride), "Close the ride first, then undo." (the ride is open), "The last change was on another ride. Close this builder, then undo." (the builder is on a ride the last change did not touch), "Nothing to undo.", or the cost when the undo needs money the park lacks. When the cause is gone the button is a normal button again. The answer is worked out only when the undo stack, the builder's ride or a ride's state changes (UiUndoState), not on every refresh.

### 4.20a Track effects card

- On a coaster, a tap on a built piece opens the effects card beside it (FEATURES F20), whether the ride is open or closed: in the builder from the piece tap (TrackTool.selected_segment), outside it from a tap with no tool (ToolHost.last_pick_segment, read when picked("ride", id) arrives). Outside the builder a tap still opens the ride panel (8.1). The panel then has an "Effects on this piece" button (120 x 48, 8.2) that opens the card for that piece.
- The card: a title line "Effects: {n} of 4 on this ride." (TrackFx.count_line), then five buttons of 120 x 64 dp in one row on the Fold5 inner screen and in a 3 and 2 grid on a phone: Water jets, Fog, Confetti, Light tunnel, Sound effect. Each shows its price ("$400") or "On" with a check mark, and the running cost a month on a second line (TrackFx.options).
- A greyed button keeps its place and says why under the row, from TrackFx.words: "Not on the station.", "Only on straight track, flat or gently sloped.", "Not underground.", "Four effects already. Take one off first."
- Tap a button: the effect is set, one command and one undo entry (TrackFx.command, TrackFx.label). Tap the one that is on: it comes off. On a sound effect that is on, a tap picks the next sound (Horn, Whoosh, Roar, Chimes) and says its name; a Remove button (120 x 48) below takes it off.
- No test is needed, so the card never sends the player back to the builder.

### 4.21 What changes per coaster type

The window reads the type definition (ROSTER 2.1 to 2.4 for coasters, ROSTER 2.6 for the nine other tracked rides) and changes only what it shows. No layout moves.

| Type data | Effect on the window |
|---|---|
| Bank levels allowed | Bank trio hidden when the type allows level 0 only (the suspended coaster, wild mouse, and all nine other tracked rides); level 2 variant hidden when only level 1 exists. The bobsled's bank is set by its trough (ROSTER 2.3), so its bank trio is hidden too and its curves bank by themselves (assumption 19.5) |
| Curve sizes allowed | Only those sizes in the curve variant cycle. Tight appears for the wild mouse, spinning coaster, go-karts, car ride and story ride. The wild mouse has no medium or large curves |
| Slopes allowed | Ladder buttons the type can never use are hidden; their slot stays empty so the others do not move. No Steep on the junior coaster, the bobsled, and the other tracked rides except three: the log flume and splash boats have Steep down only, and the chairlift has both |
| Vertical allowed | Vertical variant on the Steep buttons: "Needs research" on the launched and hybrid coasters until researched, there from the start on the vertical drop coaster |
| Lift | Lift button on every type with a chain lift or a channel lift; hidden on the powered rides, go-karts and chairlift |
| Extras | Only the extras the type has (4.15). Launch on the launched coaster. Block brake on coasters only |
| Elements | Only the type's elements, others hidden; Elements hidden when the type has none |
| Direction | Chairlift: Left and Right hidden (straights only, DESIGN 10.9) |
| Height limit | "Too tall here" on element tiles, "Too high" on the ghost (4.9), and the warning near the limit |
| Stations | Transport rides: "Station" is an element tile, up to 4 stations. Chairlift: exactly 2, one at each end |
| Trains | Coasters: block count and maximum trains in the stats sheet. Other tracked rides: their vehicle limit (ROSTER 2.6) |
| Research state (rule 2) | Families and elements marked R in ROSTER 2.3 show disabled with "Needs research" until researched |
| Scenario content (rule 2) | A track feature the scenario set to "Not in this scenario" shows disabled with "Not available in this park" |

Disabled controls keep their place, show a lock (needs research) or a crossed circle (not available, too tall), and say why on tap or long press. Hidden controls leave an empty slot so muscle memory holds between types. In the track designer (11.1) nothing is disabled for rule 2, because every feature is available there.

### 4.22 Building while paused

Every builder action works while paused and takes effect at once (DESIGN 6.8): ghost, check, Build, Undo, Demolish last, modifiers, close circuit, entrance and exit. Only the test needs time to run (4.20). The builder's top bar has its own Pause and play button so the player can pause without leaving.

### 4.23 Mouse and keyboard in the builder

Mouse: click any control; click a built piece for its popover; right or middle drag pans; wheel zooms; hover shows the name and key. The keys sit under the left hand so the right hand stays on the mouse.

| Action | Key |
|---|---|
| Build (hold to repeat) | Space, Enter |
| Curve left, Straight, Curve right (press the active curve again for the next size) | Q, W, E |
| Slope target one step up, one step down (Steep up again gives Vertical) | R, F |
| Lean left, Level, Lean right (press again for level 2) | A, S, D |
| Lift or Launch on and off | L |
| Extras tray; with one active, turn it off | X |
| Elements picker (arrow keys and Enter inside it) | V |
| Switch end | Tab |
| Demolish last (hold to repeat) | Backspace, Delete |
| Undo | Ctrl+Z |
| Close circuit, Join gap (when offered) | C |
| Test, Stop test | T |
| Follow and recenter | Home |
| Rotate view | comma, period |
| Pause and resume | P |
| Close the picker or popover; with none open, close the builder | Esc |

Space builds here and does nothing on the park screen (P pauses everywhere), so Space never means two things.

### 4.24 Leaving and coming back

Close, Back or Esc leave the builder. The ride stays as built. A ride in state Building shows a "Keep building" button (120 x 56) at the top of its panel, which reopens the builder at its open end with the last selection of this session (or Straight, Flat, Level after a reload).

### 4.25 The reference ride

The playtest ride from brief section 12 for a steel looping coaster: station, chain lift hill, first drop, banked turn, vertical loop, more turns, brakes, back to the station, test, watch the train.

The layout below was written before the piece catalog existed and no longer matches the real pieces. The ride the game is balanced and tested against is SCENARIOS 24.3, with its pieces in data/balance/reference_coaster.json. Those two are the truth. The table stays only as the source of the touch count in 4.26 until it is redone against them.

The type is the looping coaster (ROSTER 2.1 to 2.3): bank levels 0, 1 and 2, medium curves, the vertical loop as its signature family that comes with the type, brakes from the start, maximum height 48 m. Nothing in the ride needs research, so no control in the sequence is disabled. Rechecked against ROSTER and DESIGN 10.1 in the consistency pass: the count below stands.

Piece sizes used (assumption 19.4): straights, slopes, transitions, bank transitions, brakes 1 tile each; a transition changes slope or bank by one step; flat to gentle and gentle to flat 1 m of height; gentle 2 m per tile; gentle to steep and steep to gentle 4 m; steep 8 m per tile; medium curve 90 degrees in 3 by 3 tiles; vertical loop 4 tiles long, in line. Tiles are (x, y) with x east and y south; heights are relative to the station track.

| Pieces | What | Tiles and heights |
|---|---|---|
| Station | 6 tiles, trains leave east | x 0 to 5, y 0 |
| 1 | Flat to gentle up, lift | (6, 0), 0 to 1 m |
| 2 to 9 | Gentle up, lift, 8 pieces | x 7 to 14, up to 17 m |
| 10 | Gentle to flat, lift (crest) | (15, 0), 18 m |
| 11 to 15 | First drop: flat to gentle down, gentle to steep, steep, steep to gentle, gentle to flat | x 16 to 20, 18 m down to 0 |
| 16 | Bank transition to lean right | (21, 0) |
| 17, 18 | Banked medium curve right, twice (180 degrees) | 3 by 3 at x 22 to 24, y 0 to 2, then y 3 to 5; now heading west at (21, 5) |
| 19 | Bank transition to level | (21, 5) |
| 20 | Straight | (20, 5) |
| 21 | Vertical loop | x 16 to 19, y 5 |
| 22 | Bank transition to lean left | (15, 5) |
| 23 | Banked medium curve left | x 12 to 14, y 5 to 7; now heading south |
| 24, 25 | Bank transitions: lean left to level, level to lean right | (12, 8), (12, 9) |
| 26 | Banked medium curve right | x 10 to 12, y 10 to 12; now heading west |
| 27 | Bank transition to level | (9, 12) |
| 28, 29 | Brakes | (8, 12), (7, 12) |
| 30 to 36 | Straight, 7 pieces | x 6 to 0, y 12 |
| 37 | Medium curve right, unbanked | x -3 to -1, y 10 to 12; now heading north |
| 38 to 44 | Straight, 7 pieces | x -3, y 9 to 3 |
| 45 | Medium curve right, unbanked; meets the station's back end | x -3 to -1, y 0 to 2 |

45 pieces plus the station. The tiles were checked by hand: no piece overlaps another, and piece 45 ends at (0, 0) heading east, the station's back end.

### 4.26 Touch count, baseline

Baseline: the same window and controls, with none of the helpers in 4.27. After every Build the selection resets to Straight, Flat, Level, no modifier, with the starting curve size (medium, 4.4). The ghost still steps toward the target (4.4), so an unchanged target of Flat leads a slope back to flat by itself. The game is running at 1x. No camera gestures are counted, because the camera follows the build point; a player may still add some.

| Part | Pieces | Touches | How |
|---|---|---|---|
| Station | | 6 | Build, Coasters chip, New track, tap a tile, rotate once, Build station |
| Lift hill | 1 to 10 | 29 | Pieces 1 to 9: Up, Lift, Build (3 each, 27). Piece 10: Lift, Build (2) |
| First drop | 11 to 15 | 8 | Pieces 11 to 13: Steep down, Build (2 each). Pieces 14, 15: Build (target Flat) |
| Banked turn | 16 to 18 | 9 | Right, Lean right, Build (3 each) |
| Level out, straight | 19, 20 | 2 | Build, Build |
| Loop | 21 | 3 | Elements, Vertical loop, Build |
| Turn left | 22, 23 | 6 | Left, Lean left, Build (3 each) |
| Turn right | 24 to 26 | 9 | Right, Lean right, Build (3 each) |
| Level out | 27 | 1 | Build |
| Brakes | 28, 29 | 6 | Extras, Brakes, Build (3 each) |
| Back to station | 30 to 45 | 18 | 7 Builds; Right, Build; 7 Builds; Right, Build |
| Test and watch | | 2 | Test; Follow train |
| Total | | 99 | |

Entrance and exit, baseline: 4 more (Place entrance, tap a spot, Place exit, tap a spot). 103 in all.

### 4.27 Reductions and the final count

Each helper is part of this specification. Applied in order:

| Step | Helper | Total after |
|---|---|---|
| R0 | Baseline | 99 |
| R1 | The selection stays until changed (4.4) | 77 |
| R2 | Hold Build to repeat (4.12): the 9 Builds on the lift and both runs of 7 straight Builds become one hold each | 57 |
| R3 | The lift turns itself off on the first downward piece (4.4, rule 1) | 56 |
| R4 | Bank follows turn (4.4, rule 2). Saves 5; costs 2 because the last two curves are meant unbanked and need Level | 53 |
| R5 | Close circuit (4.16), offered after the brakes: 16 pieces in 2 touches instead of 10 | 45 |
| R6 | Test frames and follows the train by itself (4.20) | 44 |

Final sequence, 44 touches:

| Part | Touches | Touches in order |
|---|---|---|
| Station | 6 | Build, Coasters, New track, tap a tile, rotate, Build station |
| Lift hill | 5 | Up, Lift, hold Build until the strip reads 17 m (9 pieces), Flat, Build |
| First drop | 7 | Steep down (Lift turns off), Build x3, Flat, Build x2 |
| Banked turn | 4 | Right (lean right follows), Build x3 |
| Level out, straight | 3 | Straight (Level follows), Build, Build |
| Loop | 3 | Elements, Vertical loop, Build |
| Turn left | 3 | Left, Build x2 |
| Turn right | 4 | Right, Build x3 |
| Level out | 2 | Straight, Build |
| Brakes | 4 | Extras, Brakes, Build x2 |
| Back to station | 2 | Close circuit, Build 16 pieces |
| Test and watch | 1 | Test |
| Total | 44 | of which one is a hold of about 2.5 seconds |

Entrance and exit: 2 more (tap a marked spot, tap a marked spot). 46 in all, against 103.

Notes on honesty:

- Two parts got one touch worse (level out, and the straight after it), because a kept selection must be changed back to Straight by hand. The total still falls by more than half.
- The lift hold needs the player to release at the right height. An overshoot costs one Undo per extra piece.
- The count assumes no mistakes, no camera gestures, and that the station needed one rotation.
- The geometry is assumed (19.4). If the coaster-engineer's pieces differ, the number of Builds changes, but the number of shape choices does not.

### 4.27a Measured by finger, 2026-12-24

tests/tools/finger_coaster.gd builds a coaster on the Fold5 inner screen with real touches: `--ways=full` from the empty park to a tested coaster, `--ways=hill` then changes a hill in the middle. Holds are real presses of Build. First fold run that closed:

| Part | Touches | Held | Pieces |
|---|---|---|---|
| Station | 6 | | station |
| Lift | 5 | 3.2 s | 7 |
| Drop | 4 | 1.2 s | 2 |
| Turn | 4 | 2.5 s | 4 |
| Loop | 3 | | 1 |
| Brakes | 4 | 1.2 s | 2 |
| Close circuit | 2 | | 12 by the route |
| Entrance and exit, queue | 3 | | |
| Test | 2 | | |
| Price | 3 | | |
| Total | 36 | 8.1 s | 30 |

- The end of the track was never under a control or off the screen (0 of 17 pieces).
- Changing a hill after the loop took 19 touches and 21.8 s held: 8 to get into the builder (close the ride, the Operation tab, Edit track), one hold of Demolish last for 15 s to take 15 pieces off, 6 for the new hill, 2 to close, 2 to test. That hold is the worst part of building today. The fix is the piece popover with Cut out and the gap (4.18).
- The first test failed: the train rolled back in the loop after a 10 m drop. The strip had warned "The train may not make it up here." before the loop, and the test card had no repair for a loop.

### 4.28 Ideas considered and left out

| Idea | Why it is out |
|---|---|
| A general "suggested next piece" that changes the selection | Build stops being predictable for a thumb that is not looking. Close circuit and Join gap are the only suggestions, and they only appear as a context action |
| A whole lift hill or drop as one element | Saves 2 to 4 touches but hides how slopes work, which the player needs for every other hill |
| Tap the ghost to build it | A tap meant to inspect the ghost would build. Taps on the ghost show details instead (4.7) |
| Swipe on Build to pick direction | Fast for experts, hard to discover, and easy to trigger by accident during a hold |
| Holds as one undo entry | One Undo after an overshoot would remove the whole lift |

## 5. Other tools

### 5.1 The common tool frame

Every tool other than the track builder uses the same frame, so the player learns it once:

- Tool bar: a row of 48 dp chips for the tool's modes and options, docked along the top of the free view (phone y 52, under the HUD top strip; Fold5 y 76; Windows top center under the HUD bar).
- Primary action button: in the same place as Build (phone 96 x 96 at x 676, y 240; Fold5 112 x 112; Windows in the tool bar, 120 x 56). It says what it does: "Place", "Demolish 7 items, refund $35", "Done".
- Cancel: 64 x 64 in the place of Undo. Undo itself is in the HUD and stays available.
- Cost chip: while aiming or dragging, a chip 48 dp tall shows the cost (or refund) of what would be committed. During a drag it floats 72 dp above the finger so the finger never covers it; with a mouse, 24 dp right of the cursor.
- On the phone and the Fold5 the lower right tool row gives way to the primary button and Cancel while a tool is active. Undo, Park and Views at the lower left and the top strip stay.

### 5.2 Paths and queues

- Tool bar chips: Path, Queue; style (one chip showing the current style, opening a style list of 48 dp rows); height mode: Follow ground, Keep level, Ramp up, Ramp down (64 x 48 each, labelled Ground, Level, Up, Down); Underground view (112 x 48, only in a park that allows underground building).
- One finger drag paints a line of path tiles along the tiles the finger crosses (4-connected; a diagonal move fills the corner tile). The ghost shows every tile, with its deck height label at the stroke's end. Release commits the stroke as one command and one undo entry.
- A tap places a single tile.
- The stroke starts at the deck height of the tile it starts on: an existing path's deck, or the ground. Height modes:
  - Follow ground (default): each tile sits on the terrain; where the terrain rises or falls 2 m across a tile, that tile becomes a slope piece.
  - Keep level: every tile keeps the start height. Where the ground falls away the path becomes a bridge on supports; where the ground rises above it, a tunnel (if underground building is available, DESIGN 5.9; otherwise those tiles are refused: "Terrain in the way. Underground building isn't available in this park yet.").
  - Ramp up, Ramp down: each tile rises or falls 2 m in the drag direction, for stairs up to a bridge or down into a tunnel. A ramp runs straight: the stroke keeps to the line of its first step, and a finger that wanders sideways is moved back onto it.
  - Keeping level or ramping from the end of a path that is already there, the stroke goes on from that piece's edge and leaves the piece as it is.
- Underground (DESIGN 5.9), in a park that allows it:
  - Before anything is built, the strip says what the stroke digs, after the cost and deck height: "$156. Deck at 4 m. Tunnel, 6 tiles, 8 m below ground, $120 more." The depth is the deepest new tile, from the lowest corner of its tile down to the deck. The extra is the tunnel price per tile (ECONOMY 2.2). With money off, the price is left out.
  - The Underground view turns on by itself while the stroke's end is below the ground, cut round that end. It stays on after the stroke is built, so the tunnel can be carried on, and goes back to the player's switch when a stroke ends on the surface or the tool closes.
  - Keeping level or ramping, the tile under the finger is the tile whose deck is under the finger, not the ground, so the stroke stays under the finger on a bridge, on a ramp, or down in a tunnel seen through the cut. Following the ground, it is the ground under the finger as before.
  - With the view on, a drag that starts on a tunnel's end seen in the cut starts at that tunnel's deck.
  - Follow ground never digs. A player who never picks another mode builds exactly as before, and queues connect the same simple way.
- Start height stepper (minus, value, plus) in the tool bar: raise or lower the start by 1 m before dragging, to start a bridge from ground level away from any path.
- Refused tiles are hatched with a crossed icon; the stroke commits only the good tiles if the player accepts the chip "Build 12 of 14 tiles", or nothing if the player drags back or cancels.
- Queue: the same, but tiles that would give a queue more than two neighbors are refused with "A queue can only connect in a line".
- A queue stroke works out what the player meant. It may start on the ride, on the entrance, on the tile in front of it, or on the path, and run either way. An end that stops within 2 tiles of the entrance or a path is carried on to it. Drawn over an ordinary path, it turns that stretch into queue, except where another ride, stall or queue needs the path.
  - A finger that wobbles, or moves fast at a slant, still makes one line of tiles side by side: a corner tile already in the stroke is passed by the other corner, and a stroke that comes back over itself is cut back to that tile.
  - Leaving the door at a slant, the line goes straight out from the door first, then turns. A turn right at the door can't climb or drop with the ground.
  - From a ride on higher ground, the queue starts down as soon as the ground ahead lets it, even on the slope by the door, so a later turn is on the flat.
  - A ride with several stations: the stroke is for the station whose door is nearest either end of it, of those with no queue yet.
  - When the line can't be built as drawn (the ground, a stall or another ride in the way, or a drop too steep before the path), nothing half way is offered. The strip says "That queue can't be built as drawn: blocked by a path at 4 m. Tap Connect for a way that works, or draw it again." and the tool bar shows Connect with its price.
  - When a stroke is built but guests still can't get in, the strip says what is missing and the tool offers Connect: "The queue doesn't reach a path yet. Drag on from its end to a path, or tap Connect." or, for a path at the door that leads nowhere and can't become queue, "The path at the entrance leads nowhere and can't become queue, because it goes on to the side. Tap Connect for a way that works."
  - A second finger during a stroke drops the stroke and moves the camera (2.3). Nothing of it is built.
- One stroke is one ride's queue. It can't join another ride's line: "That's the queue for Carousel 1. Go around it."
- Opened for a ride, the tool shows a ready made queue and exit path with the primary button "Connect, $22". The player may take it or draw their own. When only the queue is drawn, it offers the exit path the same way.
- Long press on an existing path picks its style and kind.
- The style list (ToolHost.path_styles and queue_styles) has 12 looks: Gravel, Paved, Brick, Boardwalk, then the theme looks Fair, Western, Pirate, Space, Jungle, Castle, Spooky, Candy. Each row shows the price of a flat tile ("$12") in a park with money. Paths and queues each keep the last look picked for the rest of the session.

### 5.3 Scenery

- Opening the tool shows the scenery sheet: theme chips (General and the 8 themes, DESIGN 18.6), kind chips (Trees and plants, Gardens, Walls and fences, Roofs, Props, Fountains, Path items), and item cards 112 x 96 dp. Picking a card closes the sheet. The current item shows as a chip in the tool bar; tapping it reopens the sheet.
- Modes (tool bar chips): Paint and Place.
  - Paint (trees, plants, gardens, walls, fences, and the path items lamps, benches and bins): drag fills each tile the finger crosses, or each tile edge for walls and fences. Brush: 1 tile or 3 by 3 (chip). Trees get a random rotation picked by the tool and written into the command, so replays match.
    - The Paint switch shows only for those kinds (ToolHost.can_paint). Showpieces, props, fountains and roofs are placed one by one. The switch stays as set for the session and carries to the next item that can be painted.
    - While dragging, the strip shows the price so far: "Oak, 6 items, $240." Tiles that can't take one are counted: "2 tiles can't take one." Nothing is built until the finger lifts; one stroke is one undo. A tap paints one tile.
    - Walls, fences and hedges follow the rules under "Walls and fences" below.
    - Path items go on every path tile crossed, on the side the finger started on, and stay on that side for the whole row. A side that leads on to another path is skipped.
    - Two fingers still move the camera: a second finger drops the stroke and nothing is painted.
    - Not built yet: the 3 by 3 brush.
  - Place (props, roofs, fountains, path items, and any item by choice): a tap places one item at once, with the current rotation and height. Roofs can also be placed by dragging a rectangle.
- Rotate: a 48 dp button in the tool bar, 90 degree steps (45 for props that allow it); comma and period on Windows when a scenery tool is active.
- Height offset: stepper in the tool bar, 1 m steps, from 0 up to the item's limit, for props and roofs. The ghost shows the height line and label (4.8).
- Quarter tile items go into the quarter of the tile that was tapped. Path items go on the path tile edge nearest the tap.
- Long press on placed scenery picks that item, rotation and height.

Walls and fences (edge pieces, DESIGN 18.1a). Walls, fences, hedges, trims and doors stand on the edges between tiles, up to 4 levels high. They are always painted: no Paint switch.
- Drag: the finger draws a line along the tile edges. It snaps to the edge line nearest the finger and stays on it until the finger is three quarters of a tile off it, so a shaky finger never zigzags. A turn makes a clean corner. Going back over the line takes the end off, as with paths.
- Tap: one piece on the edge nearest the finger, on the tile the finger is in. Tap the same edge again: the next level up, up to 4. A sign on the ghost says which level comes next: "Level 2 of 4". On a full edge it says "This edge is full."
- Building up: a drag along standing walls builds the next level on every edge it covers, so a second storey is one stroke. The strip says it: "Brick Wall, 10 pieces, level 2, $500." Where the edges stand at different heights it says "each on its next level".
- Swapping: with a wall, door or window of a set chosen, a tap on a standing wall of the same set swaps that piece in place, at its level: "Swapped for Tent Door Wall. Cost $20." One tap, one undo, and the strip says the price difference. Top trims are never swapped; they are built on top. Pieces above it and a roof on it stay where they are (WorldArea.scenery_swap_edge): the swap costs the new piece's price less what the old one would pay back.
- Which way the front faces: the side with the doors and windows belongs to the park, as if the player is building a house or fencing a garden.
  - A bent line or a loop: the fronts face out of the bend.
  - A straight line: the fronts face the viewer, the side of the line toward the camera at its current turn.
  - A line that carries on from walls that stand already, or bends from them, faces as they do: it counts their far corners as part of its shape.
  - The Turn button (the Rotate button, 48 dp, also comma and period on Windows) flips the whole row. The choice stays for the session.
- Price and ghost: while dragging the strip shows the whole row's price: "Brick wall, 7 pieces, $350." The ghost marks each edge. Nothing is built before the finger lifts. One drag is one undo.
- Refused edges are skipped and the rest is built. The strip says what to do there, for the first one: "A path goes through here. Use a door." (a path link), "Something is built on top of this. Take the top piece down first.", "This edge is already built as high as it goes."
- A door piece (role "gate") may stand where a path crosses or in front of a ride's entrance or a stall's counter.
- One hand on the cover screen: the drag needs no second button; Turn, Undo and Build sit in the bottom bar within thumb reach, each at least 48 dp.
- Demolish takes the top piece of an edge first, one level a tap. A demolish drag marks one piece of each wall it crosses, the top one not marked yet, so a second drag along the same walls marks the level under it. Two drags and one Demolish take down a two storey house.
- The set row: while a wall, door, trim or roof of a themed set is chosen, the tool bar shows the set's pieces as chips, 48 dp tall with the name and the price under a small picture: the walls, the door, the trim, the roofs (ToolHost.set_pieces, then switch_piece on a tap). One tap changes the piece without closing the tool or opening the sheet. The current piece is outlined and says "Chosen". Turn is kept. On the cover screen the row scrolls sideways in the bar. Not built yet: the ui-dev builds the chips.

A house in one minute (the touch count, tests/tools/finger_house.gd). With today's screens a 3 by 2 fairground house with two storeys, a door, two windows and a trim takes the touches the ux-designer's latest report gives; picking a piece costs a close, the Scenery button, a swipe or two and Place. With the set row each change of piece is one tap.

Roofs (DESIGN 18.1b, 18.3). A tap moves the ghost and Place builds one, as for props. A drag lays a rectangle, up to 12 by 12 tiles, from the tile where it began to the tile under the finger. Each roof stands on the highest level its walls carry, else on posts. Walls carry a roof on a tile that lies between two walls along its row or its column, up to 12 tiles from wall to wall, so a whole house is roofed with one drag. The strip shows the price of the whole rectangle before the finger lifts: "Canopy, 6 roofs, $900." Tiles that can't take one are skipped and the first reason is said; when walls are missing it says so: "A roof needs a wall on both sides of it, along its row or its column, at most 12 tiles apart." One drag is one undo.

Ghosts for rows and roofs. While a row of walls or a rectangle of roofs is dragged, every piece shows at once in its place, on its edge's slope or at its roof height (ParkView.show_ghost_edges and show_ghost_roofs). A piece that would be refused shows hatched in red with a cross, so the shape and its problems read before the finger lifts; the strip says the reason in words. After building, only the next piece shows.

On a wall (FEATURES F26). Posters, the awning and neon signs hang on one side of a wall, fence or gate piece, at one level (FaceTool). They have no set row and no Paint switch.
- The ghost shows on the wall as soon as the finger or the left button is down, with the price on the strip ("Neon Star, $45."), before anything is built. With a mouse it also follows the pointer with no button held (ParkTool.hover), so the player sees where a click goes.
- A tap on a wall hangs the piece at the level the finger is on, on the side the camera sees. When that side is taken and the other is free, it goes on the other side, so a second tap on the same wall fills both. Turn (the Rotate button) swaps which side comes first, for the next pieces.
- A drag along a row of walls hangs one on each wall the finger crosses, when it lifts, as one undo. The strip shows the price of the row first: "Wall Awning, 5 pieces, $250." A wall that can't take one is skipped and the first reason is said.
- Where there is no wall: "Needs a wall. Build one first, then hang it on." Both sides taken: "This side of the wall is taken by the Neon Star. Tap the other side, or Turn."
- A long press on a piece on a wall copies it. It never copies the wall.
- Demolish: a tap on a poster marks the poster, by its name ("Demolish Neon Star?"), not the wall. A tap on a wall that has a piece on the side we see marks that piece first; the next tap marks the wall. A marked wall that carries pieces says so on the card: "The Neon Star on it goes too." or "The 3 pieces on the walls go too." The refund counts them once. The wall tool never builds on a poster or swaps one.
- A signpost (F24) is placed like other scenery. Away from paths the strip adds: "No path within 2 tiles: guests won't see it. Put it beside a path." (Signposts.REACH.)

Look inside. A toggle button, 48 dp tall, labeled "Look inside", with an eye icon.
- Where: in the tool bar's strip while any scenery tool is open (walls, roofs and everything else on the Scenery sheet: ToolHost.can_see_inside), and as a row in the Views popover at all times.
- What it does: walls toward the camera drop to a low stub and roofs hide, everywhere on screen, so the player sees guests and things inside buildings. Tapping again turns it off. The state is kept for the session (ToolHost.see_inside, set_see_inside, which hold it in the view).
- On or off is never shown by color alone: when on, the button is filled, shows a check mark beside the eye, and its tooltip and spoken label say "Look inside, on".
- Without the button, seeing inside happens by itself near the build point while placing something inside a room. It does not happen by itself while walls or roofs are drawn, because the player needs to see them; there the button decides.

### 5.4 Terrain

- Tool bar chips: Raise and lower (default), Level, Smooth, Paint surface (with a surface chip); selection size: 1 x 1, 3 x 3, 5 x 5, Drag.
- Selecting: with a fixed size, a tap selects that square of tiles centered on the tapped tile. With Drag, a one finger drag draws a rectangle of tiles. The selection is outlined with corner handles drawn but not draggable.
- Raising and lowering: a one finger drag that starts inside the selection moves it up or down, 1 m per 24 dp of vertical finger travel. During the drag a label above the selection shows "up 3 m, $144" (a 3 by 3 selection: 16 corners, 3 m, $3 per corner per meter, ECONOMY 2.3) and the ghost terrain shows the result, including neighbors pushed by the 4 m rule (DESIGN 5.3). Release commits as one command. If any step would be refused, the label shows the reason and stops at the last good step.
- A drag that starts outside the selection makes a new selection (Drag size) or moves the square (fixed sizes).
- Level: a tap on the selection sets it to the height of the first corner touched; Smooth: each tap smooths one step. Both show cost first in the primary button ("Level, $120") and commit on its tap.
- Paint surface (DESIGN 5.2): the Paint chip shows a row of five surface chips, each 48 tall with its name (Grass, Short grass, Sand, Dirt, Rock) and a swatch, so the name, not the color, is the signal. The size chip (1, 3 or 5) sets the brush. A one finger drag paints a stroke of brush squares along the finger; a tap paints one square. Only the park's own tiles are painted; others in the stroke are skipped. Unlike the other land modes there is no waiting button: lifting the finger paints, and the whole stroke is one command group and one undo entry ("Paint sand"). While the finger is down the strip says "Sand: 24 tiles, $48" ($2 for each owned tile whose paint changes, ECONOMY 2.3). Tiles that already have the surface are left out, so they cost nothing; a stroke over nothing but such tiles says "That ground is sand already." Two fingers still move the camera. Each row of the stroke is one `LandArea.paint(rect, surface)` command. The tool is LandTool.Mode.PAINT with `surface` and `set_surface(i)`; the ui-dev adds "Paint" to the land bar's mode chips and the surface chips.

### 5.5 Water

The same selection as terrain. A vertical drag inside the selection raises or lowers the water level of the selected tiles, 1 m per 24 dp, with cost shown, committing on release. Tool bar shows "Water level {w} m".

### 5.6 Land

Tiles for sale are shown with a dashed outline and a coin icon; not available tiles with cross hatching (15.1). One finger drag marks tiles to buy; tap marks one. The primary button says "Buy 24 tiles, $1,200" (at $50 a tile) and commits. Not undoable once something is built on them (DESIGN 21.2). In the scenario editor the same tool sets ownership instead (11.2).

### 5.7 Rides, stalls, shops and facilities

- Picked from the build menu (4.2). The ghost appears at the free view center on the nearest place it fits.
- Tap a tile: the ghost moves there. Drag on the ghost: it moves with the finger. Drag elsewhere: pan.
- Rotate: 64 x 64 button in the position of the direction trio's Straight, 90 degree steps.
- Stalls, shops and facilities have one serving side, drawn as an arrow on the ghost. When the ghost touches exactly one path tile at the same deck height, it turns to face it by itself; Rotate overrides.
- Primary button "Place, $3,200" commits the body.
- Below the ground (DESIGN 5.9, a park that allows it): with the Underground view on, a stall, shop or facility tapped or dragged beside a level tunnel path goes in beside it, at the path's height, facing it. The finger's tile is found at the tunnel's deck. The button says "Dig in, $1,100" (the full price, the dig included) and the strip says why: "$1,100. Dug in beside the tunnel, 8 m below ground, $300 more." A spot that can't be dug in level with the tunnel says "It can't be dug in level with the tunnel here." Restrooms along a long tunnel are the case this is for. Flat ride bodies never go below the ground.
- After a ride or a stall is placed the tool closes. Scenery and path items stay in the tool so the player can place the next one.
- Right after a flat ride is placed, when the one tap can join it (RideLink.plan places the gates, lays the queue and the exit path), the card "Connect Carousel 1" comes at once, with the price. "Connect for me" does all of it in one tap and one undo step. The second button reads "Place them myself" and opens the gate tool below; after both gates the card comes back with "Draw it myself". A ride the plan cannot join, and the tutorial park (which teaches the gates), go straight to the gate tool. So a ride beside a path is Build, Gentle, Place, a tap on the grass, Place, Connect for me, Open it. A saved design placed with its gates gets the same card at once when those gates touch no path and the one tap can join them, so the queue is laid before the test and the test card's Open works.
- Flat rides placing their gates by hand show their valid entrance and exit spots as in 4.19 (dotted outlines, arrows in and out). Tap one for the entrance, then one for the exit. Each is its own command and undo entry. The entrance direction is set by the spot: it faces away from the ride.
- One spot is already suggested and drawn as a ghost: the spot whose outside tile is nearest a path (counted in rings of tiles, up to 8). For the exit, among equally near spots, the one farther from the entrance wins. The primary button "Place entrance" (then "Place exit") takes the suggestion, so a ride beside a path needs two taps for both gates.
- When both gates are placed, a card says "Connect Carousel 1" with the price. "Connect for me" builds the queue and the exit path in one tap. "Draw it myself" opens the queue tool. Once the ride is connected, a card offers to open it. A coaster gets the same card.
- A far way: Connect for me lays 12 queue tiles from the entrance and goes on as ordinary path. The queue tool's ghost shows the first part as queue and the rest as path, and a tap on either is a tap on the plan. The ghost is drawn from the same plan Connect for me builds, each way on its own; the tool never looks for a way of its own. The card reads the plan's note, then the price: "Places the entrance and the exit. Lays 12 queue tiles and 42 path tiles. It costs $874."
- Too little money: the card says it as the plan does, "Costs $874. You have $500, $374 short.", and its button is grey with the no sign and that sentence. The card looks at the cash again when it changes (at most four times a second), with the same plan, so the numbers stay true, and the button turns blue once there is enough. The line after a ready made Place: "Joining it to the paths costs $874. You have $500, $374 short."
- Two refusals say what to do in the plan's own words: "Water lies beside {name} wherever a gate could go, and a gate needs land. Move it so one side of its station is on land." (button Move) and "Only one tile beside {name} is free for a gate, and it needs two: one for the entrance and one for the exit. Clear another tile next to it." Checked on the cover at 150% text and the open Fold at 100%: every line shows, the card stays inside the screen.
- A long look (a far ride on a big map can take seconds): after 1 s a small bar under the words has a block sliding to and fro, with no percent. "Not now" always works and drops the look. When the plan comes the card changes in place, button included.
- No tap waits for a long look. A move or a ready made Place whose way is still looked for after the tap keeps the move (or the Place), and the join its button showed comes by itself once the plan is there, in the same Undo step (one Undo takes back the ride and its queue together). It is built when the whole costs no more than the button showed, the park can pay, and nothing changed since: no Undo, no other change to the park, and the player did not start the gate, queue or move tool on that ride or close the card. Until then the Connect card says "Connecting {name} to the paths..." with its sliding bar at once and no button to press, and it goes when the join is done, saying "{name} is joined to the paths." (and "It is open again." after a move of an open ride). Only when the join would cost more, no way is found, the cash is short or something changed does the card ask, with the price. When the button showed no join price, nothing is joined by itself: the card asks. A ready made coaster's join price on its button counts a long queue as the planner lays it, queue tiles then path. Connect with a card's plan builds that plan; when the park changed since and the way must be looked for again, nothing is built, the words say "The park changed. Looking for the way again; its price comes in a moment." and the card comes back looking.
- "Connect and open" is one Undo entry. While nobody is aboard or in the line, one Undo closes the ride, takes the queue and the exit path away and gives the money back: "Undone: {name} queue and exit path. Refunded $270. {name} is closed again." With guests aboard or in the line it is refused and nothing changes: "Can't undo: Guests are on {name}. Close it first, then Undo." The same on a flat ride and on a coaster.
- No Undo leaves an open ride with no way in or out: an Undo that would (the queue drawn by hand, or a Connect for me whose ride was opened after it) goes back whole and says "Can't undo: It would leave {name} open with no way in or out. Close it first, then Undo." The step stays. Taking a path away on purpose with the path tool is not an Undo and is not stopped.
- When the gates are placed by something else while the gate tool is open (the Connect card's one tap), the gate step ends: the tool closes when the ride is joined, or goes on as after a placed exit. When one gate comes or goes, it asks for the one still missing.
- Until a ride is connected its panel says what is missing (no queue to a path, no path from the exit, or a path that doesn't lead to the park gate) and has the button "Connect for me".
- A plan that takes more than 5 ms (a hillside, the ground by a gate to level, a big park: 95 to 307 ms on the dev PC) is worked out a slice a frame, so nothing waits for it. Until it ends there is no price and no Connect for me to tap, and nothing says the ride can't be joined. A look of 250 ms or less changes no words: the Connect card stays unseen until the plan comes, the queue tool keeps its line and offers Connect when it comes, and a ride just placed opens nothing until the plan says whether the card or the gate tool comes. A longer look shows the card saying "Looking for a way to the paths." (or "over the ground") with a grey button, and the queue tool says "Looking for a way to the paths. Connect comes when it is found."; both change in place when it ends. The line after a move says "Its queue isn't joined yet. The card shows what joining it costs." (from the builder: "Connect for me on its page joins it."), and after a ready made Place "Still looking for a way to the paths. The next card has the price." A change to the park starts the look anew. A tap on a plan shown while it looked builds nothing and says it is still looking, never that the park changed. Ground is never levelled unseen: a Connect for me that comes with no card shown (a next step's button, say) opens the Connect card with the price and builds nothing yet.
- Saved designs (5.10) use the same frame.

### 5.8 Demolish

- Tap an object: it is outlined with its refund label. Drag: marks every path, queue, path item and scenery item the finger crosses. Rides and stalls are marked by tap only.
- Small things (paths, queues, path items, scenery): the primary button "Demolish {n}, refund {amount}" commits. One tap more than the marking, and undoable.
- Rides, stalls, shops, facilities: a confirm card with the name and the refund ("Demolish Big Loop? Refund $4,200."). Buttons Demolish (120 x 56) and Cancel. An open ride can't be demolished: the strip says "Close Big Loop first." and the button is off until it is closed.
- After Demolish, what was refused stays marked with the reason. A mark whose object is gone (removed by Undo, say) drops out.
- The park gate and the path on it can't be demolished: "The park gate has to stay."
- Warnings on the confirm card or the primary button when the check result reports them, limited to what the check can see on the tiles involved: "Big Loop's exit will no longer touch a path", "This is the only path tile next to the park entrance". The check does not search the path network to count guests who would be cut off, because that would be route work in a preview (DESIGN 22.9).
- Terrain is never demolished; track pieces are removed in the track builder. Tapping a coaster with the Demolish tool marks the whole ride.

### 5.9 Patrol zones

- Opened from a staff member's panel (8.4) or the staff screen (9.4): Edit zone.
- The map shows zone cells (4 by 4 tiles, DESIGN 12.7) as a grid. This staff member's cells are hatched and carry their initials (15.1). Other staff of the same kind show as a faint outline.
- Tool bar chips: Add, Erase, Clear all, Copy to others.
- One finger drag paints cells (Add) or clears them (Erase). Nothing is sent while painting.
- Done (primary button) sends one command. Cancel discards. Zones are settings, not undoable (DESIGN 21.2), which is why they commit only on Done.
- Copy to others: a list of staff of the same kind with checkboxes (48 dp rows) and Copy.

### 5.10 Placing a ready made coaster or a saved design

From a Place button in the build menu (4.2): the whole layout is a ghost with the clearance preview (4.9) on every piece. The sheet closes at once and the bar says "Looking for a good spot..." while the game looks, a few milliseconds a frame (Place waits for a spot, and Cancel works at once. A tap on the map stops the search and puts the ghost on that tile, with every turn and height change asked for so far. A drag moves the view. Turn, Higher and Lower wait: the card says "Looking for a good spot. Your change follows it." and they apply when the ghost has its spot). It looks for a spot first: on the player's land, away from paths, near the middle of the view, with level ground for the entrance and exit near a path, turned to the side that joins best. The best spots that fit are looked at with the planner's own way search from each gate (no copy of the park, nothing placed), and the first where every gate has a way to a path that leads to the park gate wins. Only when none has one does the best spot that fits win, and the sentence after the placing says what to do (see below). The first view shows the whole ghost in the part of the screen no row, strip or button covers: at large text the goal, date and weather row steps aside while the ghost is up, and a message line waits, unseen, while it would lie under the bar or the chip rows. The size is shown as "shorter by longer tiles" on the card and on the ghost, the same numbers however it is turned. If the ground is hilly it raises the station. If nothing fits, the strip says why in words: "There is no free room for {name}. It needs {w} by {h} tiles of your land with no paths on them. Buy land, clear a space, or pick a smaller coaster." The bar shows Turn, Cancel and "Place, $24,000" (the price at this spot), and a quiet second button, "Place and edit", at the end of the text strip, so it lies over no speed button, height chip or other control on any device or text size (at large text it leads the strip's row). Drag moves it, Turn turns it. Of two spots near the view, the one whose gates are fewer steps from the path wins. When the ghost fits but the game sees no sure way to join it, the card says so before the player pays, in the place of the hint about dragging: "Steep ground by its entrance: it may not join a path.", "Something blocks its entrance: it may not join a path." (or "its exit", or "its gates" for both) or "It may not join a path from here." Each of these ends with "The price is for the ride only." While a finger drags the ghost the hint stays, and the look runs when the ghost has rested for 150 ms or the finger is up. The words are never those of another tile, and they follow when the paths change. The look stands where the ride will stand and counts only the tiles its track really takes up (where a box of the track meets a path at the platform's or the ground's height, and the gate tiles), not the rectangle round it, because the gates stand beside the station inside that rectangle. Each way keeps off the step in front of the other gate, the gates are tried in both orders, and a gate with a path that leads home on its front step counts as joined at no price, all as the planner does it. A gate the check of the design leaves out (steep ground, a wall on its front edge, another ride's queue in front of it, or something in the way) is not looked for; the card says why: "Steep ground by its exit...", "A wall blocks its entrance...", "Another queue blocks its entrance...", else "Something blocks its gates...", each with "it may not join a path." and the price sentence. The start search keeps such spots for last. Measured against Connect for me (tests/tools/warn_table.gd): at the opening view, over every park and every design, a card that said no way for a ride that joined went from 40 of 321 to 0, and no card without a warning failed to join. On spots tapped at random in the open parks it went from 36 to 24 of 203: what is left is the planner moving a gate to another tile beside the station, which the look does not try. The price on the button is the ride's own. The queue and paths are paid after it, so the card says what they add, always true: once the look has found a way for every gate it reads "Queue and path add about $34." (the sum of the planner's own prices for the new pieces, found in the same look, no new search); before the look has ended, "Queue and path cost extra."; when no way is found, "It may not join a path from here. The price is for the ride only." Nothing is added when the ride needs nothing more or when money is off. The card stays three lines on the Fold, so the sentences stay short. Place pressed before the look has ended shows a warning first, if there is one, and places nothing.

The easy way (a ready made coaster, which joins its queue by itself after Place) never charges more than its button shows. Once the look has found a way for every gate, the button shows the whole sum, the ride and its queue and paths ("Place, $24,340"), and the card says "With its queue joined to the paths." The join is then made at once, in the same undo step, by the planner, for that price or less. Where the planner finds it would cost more, or finds a way the look did not (or none where the look found one), nothing is placed and no money changes: the button shows the true sum and the card says so ("With its queue joined it costs $24,520 here, not $24,340. Tap Place again." or "No way to a path was found from here after all. Place now shows $24,000, for the ride alone. Tap it again."). When it cost less than shown, the line after Place says so ("It cost $24,210, less than shown."), and it says "Joined to the paths." when Place joined it. Measured over 4 designs and 12 spots each in the sandbox (tests/tools/test_move_price.gd): 48 placed, 39 at the button's number, 9 for less, none taken back.

One tap on "Place, $24,000" commits it and everything after it goes by itself, with a toast at each step: the ride is built; its entrance, exit and queue are joined to the nearest path (one more undo entry is merged into the placing); the test starts at 1x if the game was paused; "Testing {name}. It opens by itself when it passes." sits on the hint line while it runs; and when it passes the ride opens, with "{name} passed its test and is open. Guests can ride it now." and its panel on the side. If the game can't do a step, it says the one thing the player must do and shows its button: the Connect card when no path can be reached, the result card with the park engineer when the test fails.

The whole placing (ride, gates, queue, exit path) is one Undo entry. While the ride is testing or open and nobody has ridden it, the Undo button closes it first and then takes the whole placing back. If the undo is refused (a train is out, the builder is open on another ride) the ride is put back as it was: open again, or testing again. After the first rider the ride must be closed by hand first: "Close the ride first, then undo." (6).

When the ride can't be joined to a path, the toast and the Connect card say it in one plain sentence with the next step, not the planner's words: "No path reaches it yet, so guests can't ride it. No path from the park gate can reach its entrance. Lay a path toward it, or clear what is in the way, then tap Connect for me." Other sentences: too steep ground ("Level it with the Land tool"), no free tile beside the ride ("Clear a tile next to the ride"), and the price when the park can't pay.

"Place and edit" places the ride, shows no panel, starts no test, and goes straight into the track builder on it. The way into the builder later is the "Edit track" button on the ride's panel, with the sentence under it: "Edit track closes the ride. Take pieces off the end, build on, then tap Finish it for me and test again." A closed ready made track can be changed like any other: Demolish last takes pieces off the end, the arrows build on, "Finish it for me" closes the circuit again (4.16), and a new test is run.

A design the player saved is placed the same way, from the My designs chip. A design that uses a feature not researched or not in this scenario shows its card with the Place button off and the reason ("Needs research: corkscrew", "Not available in this park: corkscrew", DESIGN 4.4). The placed ride needs a test; until then its ratings are "not known yet" (8.2).

### 5.11 Moving a ride

A whole ride moves in one action, a coaster with all its track (DESIGN 9.3). The tool is the ghost of 5.10, made from the ride itself (src/tools/move_tool.gd).

Where it starts:

- Both Move buttons wear the move icon: four arrows crossing.
- The ride page's Status tab has Move (120 x 48 dp, under Edit track) for flat rides and tracked rides, open, closed or half built. A boat hire has none. A ride that is broken, crashed, overhauled or waiting to be demolished has Move off, with the reason on a long press or hover ("The ride is broken down. Wait for the mechanic first.").
- The track builder's Extras tray has Move (150 x 48 dp, under Cut out) for the coaster in the making.
- An open ride asks one question first, as a card: "Move {name}?" with the line "It closes first, and its guests leave." and the buttons "Close and move" and "Not now". "Close and move" closes the ride and opens the tool. The tool opens it again after the move (see After Move), and when it is left without a move, if it can open.
- A ride testing with "open when it passes" set: the move clears that. When the test passes and the ride opens, the tool closes it again at once and says nothing more.
- While riders are still aboard or in line, or a test runs, the tool is open with no ghost and the strip says what it waits for: "Waiting for the riders to get off. Then you can move it.", "Riders are still on. They get off when the game runs." (paused) or "Waiting for the test to end. Then you can move it." The ghost comes by itself once the ride is empty. Cancel works all the time.

The ghost:

- It starts where the ride stands, at its turn and height, with its gates. The ride itself stays where it is until Move, drawn faint. It is drawn as usual again on Move, Cancel, or whenever the tool ends.
- Drag it or tap a tile to move it, Turn turns it a quarter, Higher and Lower move a coaster's platform a meter (a flat ride has no Higher or Lower; it stands on the ground). The ghost's middle goes exactly on the tapped tile. Where it does not fit it stays there, red, with its reason. Nothing is looked for by itself.
- Then the primary button says "Nearest place". It looks for the nearest place that fits, never more than 5 tiles from the ghost, over frames ("Looking for the nearest place it fits...", then "Moved to the nearest place it fits." or "Moved and turned to the nearest place it fits."). It checks every spot and turn in order of distance: every one within 5 tiles for a flat ride, the nearest 120 for a coaster. Spots where both gates fit come first. Nothing within 5 tiles: the ghost stays, the strip says "No place within 5 tiles of here fits it." and the reason, and the button is "Move", off, until the ghost moves. A tap or Cancel while it looks stops the look; a tap puts the ghost where it was tapped, Cancel leaves it where it was.
- After the look moved the ghost, Move waits half a second, so a quick second tap on the same button does not pay for a place the player has not seen.
- Why: the old look after a tap went up to 20 tiles, and spread its 24 checks 4 tiles apart, one turn per spot. In a full park it skipped the small gaps near the tap and put a flat ride 17 tiles away (QA tenth round).
- The button is "Nearest place" only for a reason another place could mend. For money, for the ride's own place ("It is there already.") and for a ride that can't move now, it is "Move", off.
- Each gate's ghost stands where the gate will go. A gate that does not fit at the new place shows refused. While a finger is down the gates' ghosts wait; they come when it lifts.
- A drag starts on the ghost's footprint (as in 5.10). Where something covers the ghost, a tap on the new place moves it there.
- While a ghost is up (this tool and 5.10) the message line at the top keeps to one line, and the part of the screen the ghost starts in leaves it out.
- The check runs only when the tile, the turn or the height changed. While a finger drags, a frame does one thing at most: the check of the tile under the finger, the pieces of a place that does not fit, or the drawing of the ghost of the place last checked (the old ghost faint until then). A finger that crosses several tiles in a frame costs one check. Measured on the dev PC with the longest coaster that fits the sandbox map (103 pieces, tests/tools/finger_move.gd): the check takes up to 23 ms and the pieces up to 13 ms. The drawing (ParkView) takes up to 22 ms in most frames, and up to 37 ms in one frame of some drags.

The strip, one or two lines:

| State | Words |
|---|---|
| At the start | "Drag it to its new place, or tap Turn." |
| Fits, never opened | "Free to move." |
| Fits, opened before | "Moving it costs $1,200." (a tenth of what the ride cost, and the change in its supports) |
| Fits, and supports get shorter | "Free to move. $40 comes back for shorter supports." |
| A gate does not fit there | adds "Its exit doesn't fit here. Place it again after." (or entrance, or "Its entrance and exit don't fit here. Place them again after.") |
| Gates fit, the look still runs | adds "Looking for a way to join it..." |
| Gates fit, a way found | the price includes the queue and paths, and adds "With its queue joined again." |
| Gates fit, no way found | adds "It may not join a path from here." |
| Raised | adds "Station at 14 m." |
| Does not fit | the first thing in the way, led by where it is: "Station: Blocked by Meadow Hopper.", "Piece 31, Left turn: Not your land. Buy it with the Land tool.", "Piece 12, Straight: Jets and confetti need open air. That piece would be under the ground here." |
| Past the map's edge | the part that is out, and what to do: "Its station would be past the edge of the map. Move it away from the edge.", "Piece 12, Left turn, would be past the edge of the map. ...", or for a flat ride "Part of it would be past the edge of the map. ..." The ghost's middle is on the tapped tile, and a coaster's station often lies far from its middle, so the part is named. |

The bar shows Turn, Cancel and Move. Move is on only where it fits, and says the whole price: "Move, $577", "Move, free", "Move, $40 back", or "Move" with money off. Where it does not fit, the same button is "Nearest place" (above). Cancel changes nothing: the ride stays as it was, and from the builder it goes back to the builder.

The price never goes above the button:

- A whole ride with both gates: once the look for a way (5.10) has found one, the button includes the queue and paths and the strip says "Moving it costs $577. With its queue joined again." The join is made with the move, by the planner, for that price or less; a lower price is said after ("It cost $463, less than shown."). Where it would cost more, or the planner finds no way after all, nothing moves and no money changes: the button shows the true price and the strip says so, as in 5.10.
- While the look still runs (a finger just lifted), the button shows the move alone and the strip adds "Looking for a way to join it..." Move tapped then charges the move alone, and the join waits as its own offer with its own price: the next step's Connect, or Connect for me.
- No way found, a gate that does not fit, a flat ride, or a ride in the making: the move alone, and the join is its own offer after.
- Measured over 3 rides and 12 places each in the sandbox (tests/tools/test_move_price.gd): 36 moves, 19 at the button's number, 17 for less, none taken back. The look prices new pieces only and does not see that the planner can reuse the ride's old queue, so it often guesses high.

After Move:

- One toast: "Moved {name}." and then:
  - Joined (by the move's own price, or its gates landed on the paths): "Its queue is joined again." A ride closed for the move adds "It is open again." when it opens, or one sentence that it stays closed and what opens it: "It stays closed until it passes a test. Tap Test on its page." or "It stays closed: {reason} Then tap Open on its page."
  - Not joined, and the game's plan can join it: "Connect for me joins its queue for $40." (or "Connect for me puts back its entrance and exit and joins them for $40." when a gate did not fit). Then the Connect card of placing (10d) comes, with Connect for me, or Connect and open for a ride that needs no test. A ride closed for the move opens with that tap.
  - Not joined, and the plan is still looking: "Looking for a way to the path..." The Connect card says the rest.
  - Not joined, and the plan can't: "Its queue isn't joined to a path.", or what did not fit ("Its exit doesn't fit here. Place it again after."). The Connect card comes with its reason and Draw it.
  - From the builder, no card: the builder's own test card has Connect.
  - A tap on Undo while the Connect card is up puts the card away and undoes, in one tap, here and after placing a ride. Only the Connect card lets that tap through: a card that asks a question keeps a tap beside it, which only closes it.
- From the builder it goes back to the builder on the ride where it stands now. A gate that did not fit is placed there by hand, as after a design (5.10).
- The ride keeps its test. A ride that was closed before the move stays closed: Open on its page, or the next step's Open, opens it with one tap.

Undo: the move, with the queue it joined, is one Undo entry. It puts the ride back exactly, money too. A ride the tool opened again after the move is closed for the Undo and opened again where it then stands, as it was before Close and move. When the Undo is refused, it opens again where it is. With guests aboard or in its line: "Can't undo: Guests are on {name}. Close it first, then Undo.", and the step stays. A guest who boarded after the move counts as a rider since, so that Undo goes for good, as any move's does (DESIGN 21.2). After guests have ridden it, the undo is refused, and Undo goes to the change before it: "Can't undo Move {name}: Guests have ridden it since it moved, so it stays. Undo now goes to the change before it." After it has moved again or its track changed: "It has changed since it moved, so it can't go back."

## 6. Undo as the player sees it

- One Undo button on the park screen (HUD, 7.2) and one in the track builder (4.5). Same stack.
- It undoes the last build action of this play session in this park, up to 30 actions back (DESIGN 21.2). Loading a park starts an empty stack.
- One gesture is one action: a path stroke, a scenery stroke, a terrain drag, a demolish confirm, a placement. In the track builder one piece, one closed route or joined gap, or one change to a built piece's modifier or speed is one action. A placed saved design is one action.
- What it says: the button is an icon with the label "Undo". Long press (hover on Windows) shows "Undo: Path, 7 tiles (refund $84)". After undoing, a toast says "Undone: Path, 7 tiles. Refunded $84."
- Empty stack: the button is disabled and says "Nothing to undo" on tap.
- Blocked: if the newest action cannot be undone (DESIGN 21.2: guests have paid, something was built on the land, not enough cash to undo a demolish), the button stays enabled-looking with a small lock badge, and a tap shows the reason in words: "Can't undo: guests have paid to ride Big Loop since." While the reason can pass (not enough cash, a guest on the tile), older actions wait behind it. When it never can (the thing is gone, guests have used it, it has changed since), a tap drops that action and says "Can't undo Path, 7 tiles: That isn't there any more. Undo now goes to the change before it." The long press says so before: "... Undo skips it."
- An action of many commands is undone as a whole or not at all. Every command is checked first. If one still fails while running, the ones already run are put back.
- Not on the stack: prices, ride settings (lift and launch speeds, loading rules, modes), opening and closing, tests, staff, loans, research, marketing, fireworks shows, patrol zones. These are changed back where they were set. Piece modifiers and brake speeds are on the stack (4.18).
- No redo (19.9).

## 7. Park screen HUD

### 7.1 Always on screen

Cash (one tap opens Finance, DESIGN 13.4; hidden with money off), guests in park (opens Guests), park rating (from Phase 3; opens Rating), date, light phase and weather in one chip (weather from Phase 3, light phase from Phase 5; opens the date popover below), speed controls (pause, 1x, 2x, 4x), the objective tracker (objective and next milestone; opens Objective), the news bell with an unread count (opens News), and the main tool buttons. The Park button opens the management screens (section 9).

The date chip (DESIGN 6.2, 16.6, 22.8):

- Line 1: the light phase icon, then the short date ("Apr 3 Y2"; the full form "Day 3 of April, Year 2" is in the popover). There is no clock and no time of day anywhere on screen.
- The light phase icon is one of four shapes: a sun (day), a half sun on a line (dusk), a moon (night), a half sun with an up arrow (dawn). The shapes differ, so the phase never depends on color. It appears from Phase 5; before that there is no light cycle and no icon.
- Line 2: the weather icon and temperature ("20 °C"), from Phase 3.
- Why fewer guests come (`UiSeasonWords`). The date popover has one row for the season when this month's season factor (f_season) is at or under 85% of a usual month (the mean of the twelve), or at or over 115%: "Winter: about 35% fewer guests come than in a usual month. They are back by March." The percent is in steps of 5 and comes from the sim's own factor; the month named is the first whose factor is back to 95% of usual. A second row names today's weather when f_weather is under 1000: "Heavy rain: about 65% fewer guests come today." It names a cold or hot day only when it is the cold or heat that takes the share. A park with no climate (the tutorial) has no such rows, and nothing here is a pop up or a bell item. The Graphs page has an Arrivals series (guests who came through the gate each month, `ParkHistory` "arrived"). A save from before it has fewer points: they line up from the end and earlier months show nothing, never a zero. Its "now" line puts last month first and the count so far after it: "Last month 130 guests came, 40 fewer than the month before. This month so far: 12." (Profit reads the same way.) A point of a quiet month adds the date's reason, from the same words.
- The Rating page names dirt in the Cleanliness row when it takes 20 or more of its 150 points, from the part the sim scored: "Dirt on the paths takes 62 points off: about 0.41 dirt for each path piece. Handymen and bins clear it." Each award or warning held says what it moves (about 10% more or fewer guests arrive, until the next judging at the end of the year). The Litter Warning also says how it ends: the year's average dirt at 0.10 or less for each path piece, with the year so far.
- Tap: a popover (rows 48 tall, 240 wide) with the full date, the light phase as a word ("Night"), the weather in words ("Light rain, 14 °C"), in the last part of a day tomorrow's weather (the chip shows it too, but not above 130% text, where a third line would push the row into the tools below), and an Objective row that opens the objective screen with its deadline. So the phase word is one tap away, and the objective is still reachable from here, though the tracker is its main door.

### 7.2 Phone (wireframe 16.2)

| Element | Size | Position x, y |
|---|---|---|
| Menu (opens Pause) | 48 x 48 | 40, 0 |
| Cash | 120 x 48 | 92, 0 |
| Guests | 88 x 48 | 216, 0 |
| Park rating | 80 x 48 | 308, 0 |
| Date chip: light phase icon and date, weather; two lines | 112 x 48 | 392, 0 |
| News bell | 48 x 48 | 524, 0 |
| Speed: Pause, 1x, 2x, 4x | 48 x 48 each, joined | 580, 628, 676, 724; y 0 |
| Objective tracker, two lines; a 48 dp end part collapses it to a flag with "2 of 5" | 232 x 48 (48 x 48 collapsed) | 40, 52 |
| Toast area | up to 288 x 48 | 296, 52 |
| Undo | 56 x 56 | 40, 288 |
| Park | 56 x 56 | 100, 288 |
| Views | 56 x 56 | 160, 288 |
| Build (rides and stalls) | 56 x 56 | 476, 288 |
| Paths | 56 x 56 | 536, 288 |
| Scenery | 56 x 56 | 596, 288 |
| Land | 56 x 56 | 656, 288 |
| Demolish | 56 x 56 | 716, 288 |

Screen cost on the phone: the top strip chips cover about 33,000 dp², the tracker 11,100, the two bottom groups about 25,100. In all about 69,200 dp², 25% of the 280,800 dp² screen, or 22% with the tracker collapsed. The cost sits at the edges and corners. The middle of the screen, x 280 to 600 and y 100 to 288, is always clear. The chips are separate shapes with the view visible between them.

### 7.3 Fold5 (wireframe 16.4)

- Top strip, 56 tall: Menu 56, Cash 140, Guests 100, Rating 100, Date chip 156 (two lines: light phase icon and date, weather), Bell 56 at the right end. These are read often and tapped rarely, so they can sit at the top.
- Objective tracker: 300 x 64 under the top strip, left.
- Speed control: 4 x 56 x 56 at the lower right, above the tool row (x 660, y 600), within reach of the right thumb.
- Lower left: Undo, Park, Views, 64 x 64 each (x 16, y 666).
- Lower right: Build, Paths, Scenery, Land, Demolish, 64 x 64 each (x 544, y 666).
- Rotate buttons are in Views, as on the phone.
- Screen cost: about 98,600 dp², 15% of 675,000 dp². Almost all of it is at the top edge and in the two lower corners.

### 7.4 Windows (wireframe 16.5)

- Top bar, full width, 48 tall: Menu, Cash, Guests, Rating, Date chip (light phase icon, date, weather), the objective tracker (360 wide, two lines at 12 sp, or one line at larger text), Bell, Rotate left and right, Speed (4 x 48).
- Tool bar, bottom center, 64 tall: Build, Paths, Scenery, Land, Demolish, Undo, Park, Views, each 64 x 64 with a label and its key.
- Screen cost: about 128,000 dp², 6% of the window.

### 7.5 Messages and alerts

- News (DESIGN 21.3): each new notice shows as a toast in the toast area for 4 seconds (8 for warnings). A toast is 48 dp tall with an icon, one line of text, and the whole toast is the target: tap moves the camera to the subject. Swipe up or wait to dismiss. Toasts queue; at most one shows at a time on the phone, two on Fold5 and Windows.
- The bell counts unread notices. Its list (a sheet) shows date, icon, text, 56 dp rows; tap a row to go to the subject.
- Objective won or lost, and a crash with riders, pause the game and open a card in the middle of the screen with the outcome and its buttons (DESIGN 20.5).
- A ride that no mechanic can reach adds a warning badge to the bell until fixed.
- Month closed: the toast "April closed: profit $1,234" opens the statement (DESIGN 13.4). This keeps the statement one tap from a toast and two from the HUD.
- Fireworks (Phase 5, DESIGN 19.5). When a show starts at 2x or 4x, a toast says "Fireworks starting. Watch at 1x". Tapping it sets the speed to 1x and moves the camera to the launch pads. At 1x the toast says "Fireworks starting" and tapping it only moves the camera. While a show runs above 1x, a label (not a target, 32 dp tall) sits at the top of the free view under the toast area: "Fireworks: play at 1x for music". It goes away at 1x or when the show ends. The setting "Slow to 1x for fireworks" (10.5, off by default) sets 1x by itself at the show's start. Speed is not park state, so none of this changes the park.

### 7.6 Views popover

Opened by Views. Rows 48 tall, 240 wide: Underground (toggle, only in a park that allows underground building, 3.3), Ride heights (toggle), then one overlay at a time (None, Guest happiness, Litter and vomit, Queue waits, Patrol zones, Scenery value, Land ownership, Lit paths from Phase 5), and on phone and Fold5 a row with Rotate left and Rotate right (48 x 48 each). The active overlay's legend shows as a chip at the bottom of the free view, with its second signal explained in words ("Faces show mood").

### 7.7 The next step line

A first-time player can build a whole park that never moves: a ride with no way in, a coaster never closed, months of guests standing about, and nothing says why. The next step line is the game noticing that. It says the one next useful thing, short, with a button that does it. It is not a second message system. News stays the record of what happened (7.5). The line is the one thing to do now.

The rules live in src/tools/next_step.gd (`NextStep`, a pure read of the park) and src/tools/next_step_watch.gd (`NextStepWatch`, the calm rules). The ui-dev draws the line and wires its button to `NextStep.act`.

**What it can say, most useful first.** Only the first one shows.

| Order | When | Text | Button | What the button does |
|---|---|---|---|---|
| 1 | A ride broke down and there is no mechanic | "Carousel 1 broke down. Hire a mechanic to fix it." | Hire | Hires a mechanic |
| 1 | A ride is joined and tested and only waits to be opened | "Spinning Cups 1 is ready." | Open | Opens it |
| 2 | A ride has no way in, no way out, or its path does not reach the gate | "Spinning Cups 1: no way in." / "...: no way out." / "... has no way in or out." / "...: its path doesn't reach the park gate." | Connect | Connect for me (4.19): places or moves gates, lays the queue and the exit path, one undo step |
| 3 | A closed coaster never tested, whose first climb (before any lift or drop) has no chain, on a type that has a lift | "Big Loop has no lift on its first climb. The train won't get up it." | Add lift | Puts the chain on that climb (TrackArea.lift_climb), one undo step |
| 3 | A closed coaster has never passed a test | "Big Loop needs a test run." | Test | Opens the builder on it and starts the test. Sets 1x if the game is paused |
| 4 | Any other reason the game refuses to open a ride | "Swinging Ship 1: " and the refusal in words (ToolText) | Show | Opens the ride panel |
| 5 | No ride at all (and, before it, money is short for the cheapest flat ride) | "Guests come to ride. Your park has no rides yet." ("Money is short. A loan can help.") | Build (Finance) | Opens the Build sheet (Finance) |
| 6 | A ride is open but the park is closed | "The park is closed. Guests can't come in." | Open park | Opens the park |
| 7 | A ride is open and nobody fixes rides. With only one ride open and nothing broken, row 10 comes first: the first minutes are about fun | "Rides break down, and nobody can fix them." | Hire | Hires a mechanic |
| 8 | An open ride costs nothing in a pay per ride park, and the player never set that price | "Carousel 1 is free. Guests pay nothing." | Set price | Opens the ride panel |
| 9 | A coaster is not closed and its end is near enough to its station to close (TrackQueries.may_close) | "Big Loop is near its station." | Close circuit | Opens the builder on it with the way back shown as one ghost and its price. The player's Build lays it |
| 9 | A coaster is not closed | "Big Loop: its track doesn't reach the station yet." | Keep building | Opens the builder on it |
| 9 | A coaster failed its test | "Big Loop: the train rolled back on piece 9." (the first sentence of the test result; the advice is on the button) | The repair's own label and price when TrackArea.repair() has one ("Make this climb a lift, $305", "Add brakes before the station, $42"); else Fix track | Runs the repair as one action and one undo step, then opens the builder and starts a new test at once. A test that fails again gives the next repair, or Fix track with the plain reason. Fix track opens the builder |
| 10 | Fewer than 3 rides are open and no ride waits on the player | "Guests want more to ride." | Build | Opens the Build sheet |
| 11 | 15 or more guests and no restroom | "Guests need a restroom." | Build one | Opens the place tool with the cheapest restroom the park may build |
| 12 | 15 or more guests and no food stall | "Guests are hungry. There is nothing to eat." | Build one | The place tool with the cheapest food stall |
| 13 | 15 or more guests and no handyman, and the park can carry the wage (below) | "Paths need sweeping." | Hire | Hires a handyman |
| 14 | 15 or more guests, litter thoughts (litter, sick, full bins) in the last 10 days at least a quarter of the guests in the park, and a food or drink stall with no bin on a path within 4 tiles | "Guests mind the litter. Put a bin by {stall}." | Bins | Brings that stall into view and opens the place tool with the cheapest bin the park may build |
| 15 | The same litter thoughts, every food and drink stall has a bin near, a handyman is hired, fewer handymen than the paths call for, none hired in the last 7 game days, and the park can carry the wage | "Guests mind the litter. The sweepers can't keep up." | Hire | Hires a handyman |
| 16 | 15 or more guests and crowded thoughts in the last 10 days at least a quarter of the guests | "The paths are too crowded." | Paths | Returns "paths": the screen opens the paths menu |

| 17 | 30 or more guests, and an open ride, open at least half a month, with riders fewer than 5% of the guests over the last half month or more. At most one such line, the first ride by id | The main reason from the guests' read (GuestStore.why_not): "Few guests know Wooden Coaster 1." / "Most guests find it too wild." / "... makes most guests feel sick." / "The price of ... is too high for most guests." / "Many guests can't get to ..." | Info kiosk (only when the park has it; else Ride panel and "Rides by busy paths get noticed."), Build, "Set $4.00" (the suggested price, never in a sandbox), Connect | Opens the place tool with the info kiosk, the build menu, sets the price, or Connect for me. The X keeps it away until the ride is ridden again |

**Rows that cost money, and the pay rules.** A row that spends cash never stays lit when the park could not carry the cost. "Can carry a wage" means the hiring fee plus 3 months of that wage is in cash (always true without money or in a sandbox). The mechanic and handyman rows, and the "broken ride, hire a mechanic" row, follow it. The handymen the paths call for are one for every 60 path tiles, at least 1 and at most 8 (`NextStep.PATHS_PER_HANDYMAN`, `MAX_HANDYMEN`). After a hire, row 15 stays away 7 game days (`HIRE_QUIET_DAYS`). Past the number the paths call for, bins are what helps (row 14) or nothing. Every other money row ends by itself (a stall or bin built, a price set, a ride opened). A test taps every lit row once a game day for a game year in a dirty park and checks the cash (tests/tools/test_next_step_money.gd).

**Price over the line (row 9b).** An open ride priced over the fair price the ride page names (the line where guests start to refuse), in a park that charges per ride, is listed as "{ride} costs more than guests will pay." with the button "Set $2.90" (the price guests like). It ends when the price is set. Nothing in a sandbox or in an entrance fee park.

**The quiet stretch (rows 10a to 10e).** When the list above is empty and a ride is open, a short ladder keeps something worth doing lit, while the player has money. Each row ends by itself, so a player who builds on their own hears nothing.

| Row | When | Text | Button | Does |
|---|---|---|---|---|
| 10a | Fewer than 6 rides, and a flat ride of a kind the park has not built, that the cash less $2,000 can pay for and that has room near the gate | "Guests like variety. Try the {ride}." Row 10 names the same ride | Build | Opens the place tool on that ride (never a kind the park has) |
| 10b | 6 or more guests, no food stall | "Guests will be hungry soon. A snack stall helps." | Build one | The place tool with the cheapest food stall |
| 10c | 10 or more guests, no restroom | "Guests will want a restroom soon." | Build one | The place tool with the cheapest restroom |
| 10c2 | The goal line (below) | One line for the goal, for the first milestone not done that has something to do, else for the objective | One button that goes there | See the goal line |
| 10d | 2 or more rides open, no coaster, a ready made coaster the park may build and can pay for, and the goal line does not already point to the ready made list | "Your first coaster: pick a ready made one." | Pick one | Opens the ready made list |
| 10e | The park is under 30 game days old, and the speed is 1x (not shown at 2x or faster, nor while paused) | "Nothing to do? Try 2x." | 2x | Sets speed 2x. Not shown when the speed is already 2x or more |

**The goal line (row 10c2, `GoalStep`).** When nothing else is lit and the goal is not reached, the line follows the goal. It is one line at a time: the first milestone not done that has something to do, else the objective. It is quiet in a sandbox, in a park with no goal and while any coaster is being tested. The words are worked out from the park (what helps most now), never a fixed tip, and are kept for two game days or until something changes (a ride, a stall, a path, a price, an ad campaign, the loan, a coarse step of cash, the rating of a coaster), so they do not flicker. Every line carries the facts it claims (the price, the queue, the cash, the ads, the loan) and is worked out again the moment one of them stops being true: a button that has done its work leaves at once (after "Set $3" the price line is gone). Nothing is kept while the room search for a ride is still running (`NextStep.fit_pending`). The words never hold a live number that could go stale. The X closes a goal line for 30 game days (it is not in the bell). A read costs a dictionary lookup. A test (`test_goal_claims`) plays all 20 parks with a bot and recomputes every claim of every line shown. The shared "counts for the goal" functions are `GoalStep.excitement_wanted(park)`, `GoalStep.reaches(wanted, excitement)` and `GoalStep.design_counts(park, design)`. What each kind of goal says and does:

| Goal | Line (examples) | Button |
|---|---|---|
| Coasters at an excitement | "Your best coaster is 2.8. The goal needs 4.0." | See why: opens that coaster's page, where the goal note adds "To get to 4.0: a drop 10 m taller (+0.4), one more loop (+0.3)." as ideas for what raises it (a taller drop, one more loop, softer turns about +0.9, hills that lift riders from their seats), with no promised sizes except the exact force idea, said "about". "This type cannot reach 4.0." is said only when every term of the type at its top still falls short (`CoasterRaise.type_bound`); otherwise "Hard to reach 4.0 with this type." The ready made pointer is shown only when a ready made design of the park counts. | Pick one: the ready made list, where the coasters that reach the goal come first (cards say "Counts for your goal") |
| Coasters too short, or one of each type | "{ride} is too short for the goal." / "2 of 3 count. Each needs a different type." | See why / Pick one |
| Tickets in a month, profit in a month | "Tickets $120 of $800. Carousel 1 is $1.00. Guests like $2.90." The one thing that brings most: a price under what guests like, a long queue at a used coaster ("Add a train"), a park nearly full ("Add one"), idle cash ("Add a ride"), a loan for a ride the cash cannot pay (named with the monthly cost of the new loan, only when the park earns three times the interest), advertising (only when its month cost fits the spare cash and none is running) | Set $2.90 / Open / Build / Advertise |
| Guests | A gate that turns guests back (entry price), a park full for its rides, a rating that holds guests back (the rating line), advertising, more rides | Finance / Build / the rating action / Advertise |
| Park rating | The part of the rating furthest from its top that something can fix: dirty paths (handyman or a bin), variety (a new kind of ride), breakdowns (a mechanic), lost guests (paths) | Hire / Bins / Build / Paths |
| Park value | "A {ride} adds about $4,000", the dearest ride the cash and the gap allow | Build |
| Loan | "Repay the loan: you owe $5,000. You have the cash." | Repay (opens Finance) |
| Open rides, a ride type or category, a stall type, hire a role, buy land, a path over water, join two places, cleaner paths, repair a ride, coaster trains, ride intensity, lost guests, cash at month end | The thing named, with the park's own number | The place tool, the ready made list, Build, Hire, Paths, Land, Finance, or the ride's page |
| An award, a VIP's praise | Nothing: no button can do it, so the line stays quiet | |

A stall or an item that came from a step line ends the tool when it is placed ("Placed Restrooms."), and the next step comes back by itself. A stall, scenery or item taken from the Build sheet stays for more: the ghost hides until the next tap, the strip says "Placed {thing}. Tap another spot, or Done.", and Cancel is called Done.

Rows 14 to 16 read the thought summary the sim already keeps (DESIGN 8.3, the last 10 days). The bar is a share of the guests in the park, not a fixed number, so a big park needs more such thoughts than a small one. The shares are `NextStep.LITTER_SHARE` and `NextStep.CROWD_SHARE`, both 0.25 for now, to be tuned with the guest numbers.

In a sandbox there are no money steps: no "Money is short" and no "is free". Everything else is the same.

Rides in rows 1 to 4 sort by how close they are to running (ready first, then connect, then test), then by ride id, so a player with four broken rides fixes the nearest one first. A ride that is testing, crashed or being demolished says nothing. Every text names the thing, so color is never the signal.

**The calm rules.**

- At most one line at a time.
- A new line waits until the same step has stood for 6 seconds of real time with the park idle (1.5 seconds for "is ready"), so a player in the middle of a job is not nagged about the job.
- Never during a gesture, with a tool open, with a card, sheet or menu up, or in the tutorial park. The screen passes `busy` for all of these. A line already showing hides while busy and comes back after, without a new wait.
- Gone the moment it is solved: the watch reads the park every half second and drops a solved step at once. The next step then waits its own turn.
- The X closes the line. That step stays away until it is solved; if the same problem comes back later, it counts as new. "Not yet" on the "Open it?" card snoozes the "is ready" step for 30 seconds (`snooze("ready:<id>", now)`), so the line does not repeat at once a question the player just answered, but a ride left closed is still named later. Saying no once is not asking never to hear of it. The bell lists the closed steps that still stand, each with its button: `NextStepWatch.dismissed_steps(park)` (ids alone: `dismissed_ids()`).
- Settings, Notices: "Show next steps", on by default (10.5). Off hides the line for good. It is a player setting, not park state, and is kept in the settings file.
- It never pauses the game and never moves the camera by itself.

**Where it sits.** One chip, 48 tall (64 with two lines of text), in the free view and clear of every HUD control:

| Screen | Place | Width |
|---|---|---|
| Phone (780 x 360 dp) | Right aligned above the right tool group: x 476 to 772, y 232 | 296 dp, text wraps to two lines (chip 64 tall, y 216) |
| Fold5 cover (about 890 x 348 dp) | The same as the phone, right aligned above the right tool group | 296 to 360 dp |
| Fold5 open | Right aligned above the speed control: right edge 16 dp in, bottom 8 dp above the speed row | up to 420 dp |
| Windows | Bottom center, 8 dp above the tool bar | up to 480 dp |

Inside, left to right: an arrow icon (a shape, 24 dp), the text at 14 sp (two lines at most, then cut with an ellipsis; at 200% text the chip grows to 3 lines), the action button (PRIMARY look, at least 48 x 48, its label from the step: "Connect", "Open"), and the X (48 x 48, label "Close" for screen readers). A tap on the text moves the camera to the ride the step names (it has a target id); a step about the park only does nothing on a text tap. The chip is named `NextStepLine` and its button `NextStepButton`, so the finger scripts find them.

**What the button returns.** `NextStep.act(step, tools)` does the work through the tools and returns "" when done. It returns "build", "finance" or "panel" for the screen to open the Build sheet, the Finance page or the ride panel (target id), "speed" when time must run for a test, or a sentence when it failed ("No room for a queue here."). The screen shows a sentence as a toast and the line stays: the problem is not solved. A Connect that fails also moves the camera to the spot in the way (4.19).

**The bell.** The bell's list (7.5) shows the current step as its first row, "Next: Spinning Cups 1: no way in." with the same button, even while the line waits or was closed. So the player who closed it can still find it.

**What it does not repeat.** The ride panel keeps its own problem lines (8.2), and the test card keeps its advice on how to make a ride better. The line names the one problem and the button; the panel says the rest. The "Connect" and "Open it?" cards after a ride is placed stay, because they answer the player's own action at once. While they are up the line waits.

**The Clover Meadow walk (2026-12-23).** tests/tools/finger_clover.gd plays a fresh Clover Meadow by finger on the Fold5 cover screen (2316 x 904) and the open Fold, at 100% text. It ends when three rides are open and each has had riders. Two ways: "cards" takes the main button of every card, "hints" says no to every card and follows only this line. All four runs pass.

- From the first Build to the first open ride: 8 or 9 touches with the cards (Build, Gentle, Place, a tap on the grass, Build, Place entrance, Place exit, Connect for me, Open it), 11 with the line alone. The first guest rides about one game minute later, because guests walk in from the gate.
- No dead tap: every touch changed the screen or the park.
- What was not obvious: Build opened on Coasters, the hardest first ride (4.2 now opens it on Gentle in a new park). After "Your park is open" nothing said to build. After "Draw it myself" or "Not yet" nothing ever came back to the ride. A coaster that failed or never ran its test said nothing on the park screen. These are the silent faults the line now names.

## 8. Info panels

### 8.1 Docking and count

- A panel never hides the thing it describes. It docks on the side of the screen away from the object. If the object would still be under the panel, the camera eases so the object sits in the middle of the uncovered view. Moving things (guests, staff, trains) are kept in view the same way while the panel is open.
- Phone: one panel at a time, 320 dp wide (380 at text 150% and above), full height. Opening another replaces it; a Back arrow in the title bar (48 x 48) returns to the previous one, up to 5 back.
- Fold5: up to two panels, 360 dp wide, in one side column. One panel uses the full height. Two panels split at the hinge band: one above, one below. A third replaces the older.
- Windows: up to three panels, 400 dp wide, stacked in the right column. A panel can be pinned (48 dp pin button) and dragged by its title bar anywhere. A fourth replaces the oldest unpinned.
- Title bar (56 tall): the object's icon, its name (rides, stalls and staff can be renamed by tapping the name), Locate (48 x 48: centers the camera on it), Close (48 x 48). Tabs below (48 tall). Content scrolls.
- A tap on a guest aboard a ride, or inside a walk-through such as the hedge maze, opens the ride's panel: the guest is part of the ride then (ToolHost._select). A guest in a queue or on a path opens the guest panel.

### 8.2 Ride panel

Title bar adds Ride it (Phase 5, 48 x 48) for tracked rides and flat rides with seats.

| Tab | Contents |
|---|---|
| Status | State in words with an icon (Open, Closed, Testing, Broken, Crashed, Building), and "Needs test" when set. Open, Close, Test buttons as they apply; the Open after test toggle (4.20). Keep building (Building state). Edit track (tracked rides, 120 x 48): on an open ride it closes the ride first, as Close does, waits for the riders to get off with the strip saying "Closing: riders getting off", then opens the builder at the open end, or at the near end of a gap (4.18). "Effects on this piece" (120 x 48) when the panel was opened by a tap on a piece of coaster track (ToolHost.last_pick_segment): it opens the effects card for that piece (4.20a). The price row (below). Queue length and expected wait in game minutes and seconds ("Wait about 2 min"). Riders this month next to capacity per month ("Riders 88 of 144 a month", DESIGN 9.15), riders last month. Income and profit this month. "Suits about {p}% of guests". Needs an entrance and an exit, when missing, with Place entrance and Place exit |
| Ratings | Excitement, intensity, nausea: number, label and a bar each. Appeal line ("Guests see 5.90, ride age 2 years", RATINGS 13). Why lines with good and warning icons (RATINGS 11). The measurements (RATINGS 2) for tracked rides |
| Operation | Mode, loading rules (DESIGN 9.4), minimum and maximum wait, trains and cars (coasters, limited by blocks) or vehicles (other tracked rides, limited by ROSTER 2.6), laps, lift and launch speed |
| Upkeep | Reliability, condition (bar with number), days since inspection, inspection interval, breakdowns this year, running cost this month, age in months |

The price row (DESIGN 9.7, ECONOMY 4):

- A stepper: minus (48 x 48), the price, plus (48 x 48), $0.00 to $40.00 in $0.10 steps. Hold minus or plus to repeat. Tap the price for a number pad.
- Beside it a Suggest button (96 x 48) labelled with its value: "Suggest $8.10". It sets the price to 90% of the current fair price, rounded down to the step (ECONOMY 4.5). It is the only way back to a good price after the ride ages, so it stays on screen, not in a menu.
- Under it the hint: "Fair price $9.06. Guests may refuse above that." Example numbers: the Big Loop with appeal 5.90 in a "Rides only" park, F = $0.80 + $1.40 × 5.90 = $9.06 (ECONOMY 4.2). In a "Both" park the same ride shows $4.53 and suggests $4.00.
- A new ride starts at its suggested price, flat rides when placed and tracked rides when they first pass a test (DESIGN 9.7). The row says "Starts at the suggested price" until then.
- In an "Entrance only" park ride prices are fixed at $0.00 and the row is hidden (DESIGN 9.7).

What the panel shows before it is known (DESIGN 22.9). Every value is kept by the simulation or is a pure calculation from kept values; nothing is computed by opening the panel. A value that is not known yet shows as a dash, and a tap on the dash says why:

| Value | Not known yet when | Text on tap |
|---|---|---|
| Excitement, intensity, nausea, appeal, why lines, measurements | A tracked ride has never passed a test | "Not known yet: run a test." After a change that needs a test, the old ratings stay, greyed, with "From the last test" |
| Capacity per month | A tracked ride has not passed a test | "Not known yet: run a test." |
| Fair price and Suggest | The ratings are not known | "Not known yet: run a test." Suggest is disabled with the same reason |
| "Suits about p% of guests" | The ratings are not known | "Not known yet: run a test." |
| Scenery bonus in the why lines (RATINGS 9.6) | Nearby scenery changed and the bonus is marked dirty | The old value with "updating" beside it |

Flat rides take their ratings from their definition (DESIGN 9.14), so their values are known as soon as they are placed.

Demolish (120 x 48) sits at the bottom of the Status tab and goes through the confirm card (5.8).

### 8.3 Guest panel

| Tab | Contents |
|---|---|
| Overview | Name, what they are doing ("Walking to Burger stall", "Queuing for Big Loop, about 2 min"), happiness (bar, number and a face icon), cash, time in park in game minutes, Follow toggle. All from the guest's record (DESIGN 7.1); the panel never asks for a walking distance, which may need a route field that is not built yet (DESIGN 22.9) |
| Needs | Hunger, thirst, restroom, energy, nausea: bar with number and a word (Fine, Wants, Urgent) |
| Thoughts | The last 5 thoughts, newest first, each with its good, neutral or bad icon and word, and how long ago |
| Visit | Items carried (icon and name), rides ridden with counts, likes ("Likes medium to high intensity"), voucher, VIP demands from Phase 5 |

### 8.4 Staff panel

| Tab | Contents |
|---|---|
| Overview | Name, kind, level, wage, what they are doing now, Follow toggle, Fire (confirm card) |
| Duties | Handymen: a toggle per duty (DESIGN 12.2). Entertainers: costume list. Mechanics and security: a line saying what they do |
| Zone | Zone size in cells, Edit zone (5.9), Copy zone to others |
| Training | Level, what the next level gives, Train to level n (cost and "1 day off duty") |

### 8.5 Stall, shop, facility and path item panels

- Stall or shop: one tab. Open or Close; one price row per item, the same as the ride's (8.2: stepper, Suggest, fair price hint), $0.00 to $40.00 in $0.10 steps. The fair price of food and drink moves with the weather (ECONOMY 4.4), so the hint and the Suggest value change on hot and cold days while the price itself stays where the player set it. A new stall starts each item at its suggested price (ECONOMY 4.5). Then sales today and this month, income, stock cost, running cost, profit. Demolish.
- Facility: the same frame. Restrooms have a fee row, $0.00 to $10.00 in $0.10 steps, with the hint "Fair fee $1.00. Above that, guests use it but grow unhappy." and Suggest ($0.90) (ECONOMY 4.4, 4.5).
- Photo booth: linked ride and Link to ride (tap a ride).
- Path item (bench, bin, lamp, queue screen): working or broken, bin fill (bar with number), Demolish.

## 9. Management screens

### 9.1 Frame

- Opened from the Park button, or straight to one screen from its HUD element (cash to Finance, guests to Guests, rating to Rating, tracker to Objective).
- Phone: full screen. A rail of screen buttons on the primary side's opposite edge, 120 x 48 each with an icon and name: Finance, Research, Staff, Rides, Guests, Rating, Objective, News (8 x 48 = 384 dp: the rail scrolls on the phone, where the first seven fit). The game view is hidden; the game keeps its speed. A Close button 48 x 48 at the top right.
- Fold5: the same, with the rail showing all eight.
- Windows: a large panel, 1200 x 800, centered over the view, with the rail inside it. Esc closes.
- Tabs inside a screen: 48 tall. Tables scroll with the first column fixed.

### 9.2 Finance

| Tab | Contents |
|---|---|
| Statement | DESIGN 13.4: one column per month this year plus a year column, one row per ledger category with income and expense subtotals and profit; loan, cash and park value at each month end. The current month column is in view on opening. A Last year toggle |
| Loan | Balance, maximum, rate, interest this month. Borrow $1,000 and Repay $1,000 buttons (120 x 56). Hidden before Phase 3 |
| Marketing | Running campaigns with time left; Start a campaign: type, target, length, cost per month, Start (DESIGN 14) |
| Graphs | Series chips (cash, loan, park value, company value, guests, rating, profit, ride income); range chips (last 96 days, by month). Axes with numbers. Drag a finger along the graph for a readout (DESIGN 13.8) |
| Admission | Admission mode as read-only text. Entrance fee row (hidden when the mode is "Rides only"): a stepper $0.00 to $100.00 in $0.50 steps, Suggest (90% of the fair entrance value, rounded down to $0.50, ECONOMY 4.5), and the hint "Fair entrance $31.00" from the kept F_entry (ECONOMY 4.3). Example: an empty "Both" park shows $5.00 and suggests $4.50; an empty "Entrance only" park shows $10.00 and suggests $9.00 |

The whole Finance screen is hidden with money off.

### 9.3 Research

Funding (segmented: None, Low, Normal, High, with the monthly cost under each), category toggles (7 rows, DESIGN 15.2), the current item (name, category, progress bar with percent, days left), recently researched items with "New" marks.

### 9.4 Staff

Kind filter chips (All, Handymen, Mechanics, Security, Entertainers). Rows: name, kind, level, wage, current job, Locate. A Hire button per kind with its cost (120 x 56). Tap a row for the staff panel.

### 9.5 Rides

Tabs: Rides, Stalls and shops, Facilities. Rows: name, state icon and word, excitement, riders this month and capacity per month ("88 of 144"), profit this month. A tracked ride that has never passed a test shows a dash for excitement and capacity (8.2) and sorts last. Sort chips: Name, Profit, Excitement, Riders, Age. Tap a row for its panel and the camera goes to it.

### 9.6 Guests

Summary numbers (DESIGN 7.20). The top 10 thoughts (DESIGN 8.3), each with its icon and word, count and text; tap one for the list of guests with that thought. A guest list sortable by happiness, cash and time in park.

### 9.7 Rating and awards

The park rating number, then the seven parts (DESIGN 17.1) as rows with points out of maximum and a bar. Awards and warnings held, each with its rule and the month it expires.

### 9.8 Objective

The objective in words, the deadline, the progress values against the targets ("412 of 600 guests", "rating 640 of 600"), and the milestones checklist (done marked with a check icon and the word "Done"). Won or lost state.

### 9.9 News

The notice list from 7.5, with mute settings one tap away (10.5).

## 10. App shell

These screens follow the Play, Inc. standard the ui-dev receives. Only the game specific parts are set here. All buttons 56 dp tall unless stated.

### 10.1 Front door

Game name at the top. Play (240 x 64), Info, About (240 x 56 each) in a centered column. Settings gear (48 x 48) top right. A quiet "Buy me a coffee" text button (48 tall) at the bottom center.

### 10.2 Mode screen

- A Continue card at the top when a park is saved (full width up to 640, 96 tall): park name, scenario, game date, last played. Tap to load (DESIGN 21.1).
- Four mode cards below (each at least 200 x 120): Campaign, Sandbox, Scenario editor, Track designer. On the phone they sit in one row of four under the Continue card; on the Fold5 two rows of two.
- Back arrow top left.
- A Saved parks card under Continue when anything is saved: it opens the list of 10.4a (Open and Delete).
- The Sandbox card opens the setup page of 10.2a. It never starts a park by itself.

### 10.2a Sandbox setup

One screen, no steps. Title bar with Back. Below it two sides and a footer.

- Left, 220 dp wide: the picture of the map from above (UiMapArt, drawn a few milliseconds a frame, never on a thread), and one line under it (land, size, seed). The picture follows size, land and seed. It starts 0.15 s after the last change, and the old picture stays until the new one is ready.
- Right, scrolling: a Saved sandbox parks card (only when some exist), a Ready-made Wide Meadow card (the fixed park of before, one tap), then cards of large chips (48 tall, wrapping): Size (Tiny 32, Small 48, Medium 64, Large 80, Big 96, Huge 128), Land (Flat, Hills, Lake, River valley, Island, Mountain), Weather (Mild, Warm coast, Highland, Dry heat), Money (on or off; with money on, steppers for starting cash and the most the bank lends), Guests pay (Ride prices, Entrance fee, Both; hidden with money off), Research (Everything open, Research). Each card has one line under the chips about the chosen value.
- Footer: a dice button "New map" (56 tall, rolls a six digit seed) and Start (56 tall, takes the rest of the width). The defaults make a park: Medium 64, Hills, Mild, money on with $200,000 and a $50,000 loan, Ride prices, Everything open, a random seed. The seed is rolled again after each start.
- The page keeps its choices while the text size or window changes. Phone and cover keep Start in view on every size of text: the left side scrolls before the footer does.
- A new sandbox park gets its own save name and is named after its land and size ("Hills sandbox 64"). It never replaces another sandbox park.

### 10.3 Scenario list

- The tutorial card first. Then groups A to D as sections. Each scenario card (240 x 140): name, difficulty as a number and five pips, objective in one line, milestones done ("3 of 5"), "Won in March, Year 2" when won.
- Locked groups show their cards dimmed with a lock icon and the rule in words: "Win 3 scenarios in group A to open."
- Tap a card: a details sheet with the objective, deadline, map size and Play.

### 10.4 Pause

Opened by Menu, Esc or Back. The game pauses. Resume, Save, Save as, Load, Settings, Info, Quit to menu. Quit saves first (DESIGN 21.1). Save as and Load are not offered in a test play, the editor or the track designer.

### 10.4a Save lists

One card (560 dp wide, up to 520 dp tall, the list scrolls). Used by Save as and Load in the pause menu, and by the Saved parks card on the mode screen.

- Save as: a line "Sandbox 3 of 10 saves used." (the park's mode, ten places each). New save (56 tall, first free place) opens the name sheet, which starts with the park's name, holds 32 characters and sits above the keyboard. Used places are rows with the name, the park, the date and the guests, and a Replace button. Replace asks first and names the save ("This replaces "Lake test" (Hills sandbox 64, Day 3 of June, Year 1). The old save is gone for good."), then the name sheet, and only its Save writes. With all ten used there is no New save and the card says so.
- A refused or failed write stays in the name sheet, in plain words with "Your saves were not changed." Nothing is lost: the old save is kept as it was.
- Load: "Parks in progress" (one row per park: its newest save, the date, the guests, how many saves it has) then "Saves you named". Each row has Open and Delete. The park that is open has no Delete. A save is read once before it is offered to open; a damaged one is said in words and nothing changes.
- Delete always asks and names the save or the park, its date and how many saves go with it. A park's Delete takes its main save and autosaves. Saves the player named stay.
- Opening a save while another park is open and has changes since its last save asks: Save it, then open; Open without saving; Stay here. A park with nothing new opens without a question. When saving first fails, nothing opens and the card says so.
- A named save never writes over another park. When the park it came from still exists, the opened one is a park of its own (a new save key) and the screen says "Loaded as its own park. Your other park stays as it is."

### 10.5 Settings

| Section | Settings |
|---|---|
| Sound | Music, Effects, Crowd: three sliders 0 to 100% (DESIGN 21.5). Slow to 1x for fireworks (off by default; from Phase 5, DESIGN 19.5) |
| Display | Text size (100, 125, 150, 175, 200%), Overlay palette (Default, High contrast), Reduce motion |
| Controls | Controls side (Right, Left), Bank follows turn (on), Edge scroll (Windows), Key bindings (Windows: a list of actions with their keys, tap a row then press a key) |
| Notices | A mute toggle per notice kind, except objective and crash (DESIGN 21.3), including "Fireworks starting" (7.5), Pause on breakdown, Show next steps (on by default, 7.7) |

### 10.6 Info and 10.7 About

Info holds short how-to pages (build a coaster, paths and queues, money, staff), each a scrolling page with text and drawn diagrams. About follows the company standard: brand block, the four sections, source link, Send feedback, freeplayinc.org, and the coffee row.

### 10.8 Saving and coming back

- A small save icon (not a target, 24 dp) blinks in the top strip during a save.
- Returning to the app after it was paused: the game is paused, the camera and any open tool or panel are as they were (2.6).

## 11. Track designer mode and scenario editor

### 11.1 Track designer

What differs from building inside a park (DESIGN 4.4):

- A flat 48 by 48 field, no guests, no money: costs and cash are hidden in the info strip (the stats sheet shows "Cost in a park: {amount}" for reference).
- Every coaster type, tracked ride and track feature is available; nothing is locked.
- The HUD is reduced to: Menu, speed controls, Undo, the Build button (opens only tracked rides), Land (terrain and water only), Views.
- After a passed test the context action offers Save design: a sheet with a name field and Save. Saved designs are listed on the mode's start screen (New design, then rows with name, type, ratings, Edit, Copy, Delete; built-in designs show "Built-in" and no Delete).
- Time runs only for tests; the game starts paused and the test runs at 4x by default to show results fast.

### 11.2 Scenario editor

- A step rail (5 steps, 120 x 56 each) replaces the Park button: Map, Park, Content, Rules, Name and test (DESIGN 4.3). Each step can be revisited.
- Map: terrain, water, surface paint, trees and scenery tools free of cost; the Land tool sets ownership (Owned, For sale with a price stepper, Not available) by painting; Park entrance placement (ghost 3 by 1, rotate, Place); road drawing (path tool with a Road style, outside the park only); arrival points (tap a map edge tile).
- Park: all normal tools, with no cost. Panels gain a Start tab with the settings of DESIGN 4.3 step 2:
  - ride: state (Open, Closed, Broken, Needs test, as segmented chips), age in months (stepper), condition (stepper 0 to 100), price as an amount or as a multiple of the fair price at load (a two chip choice, then a stepper: $0.10 steps, or 0.1 steps of the multiple);
  - stall or shop: price per item, amount or multiple, the same way;
  - path item: Working or Broken;
  - staff: kind, level, duties and zone use the normal staff panel; they start at the entrance.
  - A Park start sheet in the step rail holds the rest: litter count and seed, guests at start and the share that start lost, and the entrance fee as an amount or a multiple of the fair entrance value at load.
- Content: one list per kind with a three segment control per item (Available, Researchable, Not in scenario). Researchable items show a handle (48 x 48) to drag them into order.
- Rules: a form of steppers and choices (DESIGN 4.3 step 4) and the objective builder: type chips, then its parameters, deadline month and year, up to 5 milestones.
- Name and test: name, description (text fields), difficulty 1 to 5, Test play (opens the scenario as a player would; Back returns to the editor), Save.
- No time runs in steps 1 to 4. Nothing here imports or exports files.

## 12. Ride camera (Phase 5)

- Enter: Ride it in the ride panel's title bar, or the Ride it button during a test.
- The view switches to the perspective camera in the front seat of the first train (DESIGN 22.6). All HUD and panels hide.
- On screen: Exit (56 x 56, in the top corner away from the primary side), and a speed readout chip (not a target). Back and Esc also exit.
- Look around: one finger drag (or mouse drag, or arrow keys) turns the view up to 60 degrees left or right and 30 degrees up or down. On release it turns back to forward over 300 ms.
- Exit returns to the park view framed on the ride, at the zoom and rotation the player had before.
- The first time, a card says "Riding can make some people feel unwell. Reduce motion softens it." with Ride and Settings buttons.
- Reduce motion (DESIGN 21.5): roll limited to 30 degrees, no shake, slower field of view changes, horizon held level on flat rides, and the look around return is a cut instead of a turn.

## 13. Fireworks show editor (Phase 5, first layout)

- Opened from a launch pad's panel or Park, Fireworks. The game pauses.
- Phone: top 40% shows the park view centered on the launch pads, each with a numbered label. Bottom 60% is the timeline: one row per launch pad used (48 tall, scrolls vertically past 3 rows), time running left to right with beat lines and bar numbers. Pinch on the timeline zooms time; one finger drag on empty timeline scrolls it.
- Brush bar (48 dp chips) above the timeline: Effect (8 drawn icons, DESIGN 19.2), Color (6 swatches, each with its first letter printed, so color is not the only signal), Height (Ground, Low, Mid, High), Snap (Half beat, 0.1 s).
- Tap an empty spot on a pad row: adds a cue with the current brush at the snapped time. Cues are drawn 48 x 48 at every time zoom; cues closer together than that stack into one marker with a count, which opens a list of them. Drag a cue: moves it. Tap a cue: selects it (outline) and the brush bar edits it. Long press: Copy, Paste, Delete.
- Transport: Play from playhead (56 x 56), Stop (48 x 48), the music track chip, cue count of 200. Preview plays in the view and changes nothing in the park. It always plays at normal speed with music, whatever the park's speed (DESIGN 19.5).
- Show bar: the cost per run (the sum of the cue costs, ECONOMY 12, a pure calculation: "Each run $180"), and the schedule as chips: Off, Every night, Every 2nd night, Every 4th night (DESIGN 19.4). The bar says when it runs in plain words: "Starts 15 s after dark" (DESIGN 19.4).
- In the park, the show plays by the speed rules of DESIGN 19.5: music only at 1x, with the "Watch at 1x" toast and the "Fireworks: play at 1x for music" label of 7.5.
- Fold5: the view takes the top half above the hinge, the timeline the bottom half. Windows: view on the left two thirds, timeline along the bottom, brush bar on the right.

## 14. Tutorial flow

SCENARIOS 2 ("First Gates") and this section describe the same 19 steps with the same numbers. This section owns what the screen shows; SCENARIOS 2 owns the map, the starting park, the marks and the check that ends each step. The steps and their checks are data in src/tools/tutorial.gd; the card is src/ui/ui_tutorial.gd.

Changed on 2026-12-23 after a play through with a player's eyes. The first version kept time stopped until step 7 and taught the path tool, facilities and three camera moves before the first ride, so the first guest rode at about 4 minutes. Now the park is open and time runs from the start (as SCENARIOS 24.2 found for the slice), the carousel comes second, the queue is one tap, and the first guest rides at about 2 minutes. The path tool moved to step 10, where it has a reason: it leads to the coaster. Turning the view is no longer a check, only mentioned by the builder. The coaster section ends with riding it, the treat. Nothing is locked any more.

Getting there. On a fresh install (no saved park, and the offer never answered) Play opens the mode screen with a big first card, "New here? Start with First Gates", above Campaign and Sandbox. It is offered once: picking any of the three answers it. The campaign page always has a Tutorial card first, above the groups ("Done. Play it again any time." once finished). It opens the usual details sheet, so Continue and Start over work as for any park. First Gates is not one of the 20 campaign parks and opens no group.

How a step looks.
- A card, at most 360 dp wide at 100% text (460 dp from 150%), never over the target. It tries, in order, the top middle of the free view under the HUD rows, the bottom middle above the tool row, the four corners, the two sides, and last over the HUD rows; it never covers the target and covers as few HUD or builder buttons as it can. It shows the title, two or three short sentences (mouse words on Windows), a list of parts with a tick or an empty box when a step has more than one, and a bottom row with "Step n of 19" and Skip (48 dp).
- The short card: title and the bottom row only. Used while a game dialog the step points into is open (the dialog says the same thing, and the card stays off it), and when the full card cannot fit beside the target or on the screen (a phone in the builder, the folded cover screen at large text).
- When the target is a control: a soft dim over the rest of the screen with a cut-out around the control, and a pulsing outline on it (a still, thick outline with reduce motion). The dim takes no touches.
- A fingertip shows the gesture at the target: tap (a press and a ripple), hold (a ring that fills), drag (the finger slides along a dashed line with an arrow), pinch (two fingers spread). With reduce motion it stands still, with arrows for the way to move.
- Marks on the ground for spots: a dashed outline and a light fill per tile, an arrow along the station's way, dots along the suggested coaster route, a thick dash on a path edge for bins and benches. Each mark has a shape, not only a color. Marks draw under the game's buttons.
- When the target is in the world and off screen, the camera brings it into the middle of the free view once, when the step or part starts, zooming out just enough for a drag to fit. After that the player can pan away freely, except that a spot hidden under a button is brought back into the open.
- Nothing is locked. Every tap reaches the game. A step done another way (a different spot, the ride panel instead of the card, a queue drawn by hand) ends the same way, because each step ends on the park state. A step already done is passed over. Undoing or demolishing something sends the card back to the step that built it.
- The finger never points at a button that is off, in any step (UiTutorial.is_dead, tests/tools/test_tutorial_pointer.gd). It goes to the step's next target instead. In the builder, when Build is off because the next piece is refused, it points at Undo and the card says why in one short sentence: "Not your land. Tap Undo, then try another way." It stays on Undo until a piece fits again.
- After Place, while the next stall or item is still in hand and the finger points at Cancel, the card says "Tap Cancel to put it away."
- The card also stays off the controls of the step: the buttons of a page on top (the hire buttons beside the marked one), its text (the goal title), the path looks and an open side panel.
- When the last steps (money, goal) begin, a ride panel left open from the coaster steps closes, so the top bar and the speed buttons show.
- When a card, page or tool that the step does not need is open, the card points at its Back, Close or Cancel button and adds "First, close this with the marked button." A side panel over the target, or open while the target is on the ground, gets the same treatment. The step's own ride keeps its panel. While the player rides in the ride camera the card is hidden. The last card shows over any page.
- When what the step speaks of is closed (the builder, a card, a panel), the finger goes to the ride on the map and the card says how to get back in its own words: "Tap your carousel, then tap Connect.", "Tap your coaster's station, then tap Keep building.", "Tap your coaster's station, then tap Test." The usual words come back when the panel opens. A ride under test has no pointer. The words are in the step's data (gone, gone_mouse).
- "Your first coaster" has two ways. By hand is the default. The card's Ready to ride button opens Build on the Coasters chip, and the finger goes to Place on the first ready made card, then to Place in the tool bar. Steps that the ready made coaster did are passed over.
- The card keeps off every button of the park screen up to 150% text: the full card, then without its parts list, then its title only. While the builder searches for a way the finger points at nothing.
- After 20 seconds on the same part, a more direct line appears in bold under the text, and the fingertip grows.
- Skip asks first: Skip this step, End the tutorial, or Keep going. Skipping a step also passes over the steps that need it (skipping the carousel passes over connecting and opening it). Ended is ended for that park; the park plays on.
- After the last step: "That's the basics!" with Play on. The scenario goes on with its objective; the card reads the number of guests from the scenario's goal, so it is never written in the code.
- A player who reaches the goal before the last card wins at once: the win counts and is saved straight away, and is never lost, even if the game closes in between. Only the win card waits, until the last card is closed with Play on or the tutorial is skipped.

Progress is kept in its own small file next to the settings (tutorial.json, src/tools/tutorial_record.gd), not in the park save, so leaving and coming back, or a phone call, lands on the same step.

| Step | The player is asked to | Target, in order (the first that applies) |
|---|---|---|
| 1 | Look around: drag to move, pinch to zoom (two parts) | A drag, then a pinch, in the middle of the view |
| 2 | Build a carousel on the marked spot, then its entrance and exit (three parts) | Build, the Gentle chip, Place on the carousel card, the spot until the ghost is on it, Place; then Place for the entrance and the exit |
| 3 | Connect it: one tap on Connect for me, or a drag from the entrance to the path | The card's Connect for me, the ride panel's Connect for me, a drag from the entrance to the nearest path while drawing by hand, the tool's Build, the carousel (opens its panel) |
| 4 | Open the carousel | The card's Open it, the panel's Open, the carousel |
| 5 | Watch the first guest get on; 2x hurries them | 2x while at 1x, play while paused |
| 6 | Tap a guest and see what they are doing and how they feel | The guest nearest the middle of the view |
| 7 | Place a burger stall and a drink stall (two parts). They start at a price guests accept | Build, the Food and drink chip, the card, the marked tile until the ghost is on it, Place; Cancel when still holding the burger |
| 8 | Put a bin and a bench beside the path (two parts) | Scenery, the Path items chip, the card, the marked path edge, Place; Cancel when still holding the bin |
| 9 | Hire a handyman and a mechanic (two parts) | Guests, the Staff chip, the Handyman and Mechanic buttons |
| 10 | Lay a path to the coaster site along the marked tiles | Paths, Path, a drag along the marks |
| 11 | Place the junior coaster's station on the marked spot, pointing the way of the arrow | Build, the Coasters chip, New track, the spot, the turn arrows until it points the right way, Build station |
| 12 | Up and Lift, hold Build to about 10 m (the part ticks from 6 m), then flat and build once (two parts) | Up, Lift, Build (held); flat, Build |
| 13 | Right until the track points back, then Straight, Down to the ground, flat (two parts) | Right, Build; Straight, Down, flat near the ground, Build |
| 14 | Close circuit, then Build | Close circuit, Build |
| 15 | Test | Test, or play when paused |
| 16 | Place the entrance and exit, connect, open (three parts). It starts at the suggested price | Build (Place entrance, Place exit) or the tool's Place, Connect for me, Open it, or leave the builder and use the ride panel |
| 17 | Ride it: Ride it in its panel | Ride it, the coaster |
| 18 | Tap the cash and see this month's profit | Cash |
| 19 | Tap the goal | The goal tracker, or the Goal chip |

## 15. Accessibility

### 15.1 Color is never the only signal

| Where | Color signal | Second signal |
|---|---|---|
| Ghost valid or refused | Light or warning fill | Solid or dashed outline, plain or hatched fill, check or crossed icon, reason text |
| Clearance conflicts | Warning color | Crossed box at the tile, dashed outline on the object in the way |
| Guest happiness overlay | Color per guest | A face icon over each guest (smile, flat, frown) at 24 dp per tile and nearer; per tile average number farther out |
| Litter and vomit overlay | Tile tint | Count badge on each dirty tile; vomit has its own icon |
| Queue waits overlay | Queue tint | Minutes label at each queue's entrance end |
| Patrol zones overlay | Zone tint per staff member | A different hatch angle per staff member and their initials in every cell |
| Scenery value overlay | Tile shading | The value number on each tile at 32 dp per tile and nearer; dot density farther out |
| Land ownership | Tile tint | Owned: plain. For sale: dashed outline and coin icon. Not available: cross hatching |
| Lit paths (Phase 5) | Light or dark tint | Lamp icon dot on lit tiles, hatching on unlit ones |
| Ride state | Icon color | Icon shape and the state word |
| Thoughts and the thought summary | Marker color | Icon (plus, dot, minus) and the word Good, Neutral, Bad (DESIGN 8.3) |
| Graphs | Line color | A different dash pattern per series and a label at each line's end |
| Needs bars | Bar color | Number and word (Fine, Wants, Urgent) |
| Rating labels | | Always a number and a word (RATINGS 1) |
| Fireworks colors | Swatch color | The color's letter on each swatch and cue |
| Light phase (Phase 5) | Sky and lighting in the view, icon tint | Four icon shapes (sun, half sun on a line, moon, half sun with an up arrow) and the word in the date popover (7.1) |
| Disabled builder controls | Greyed | Lock icon (needs research) or crossed circle (not available, too tall), and the reason in words (4.9, 4.21) |
| Values not known yet | Greyed | A dash, with "Not known yet" and the reason on tap (8.2) |

The High contrast palette (10.5) swaps the overlay colors; the second signals stay the same.

### 15.2 Text scaling

- Text size 100 to 200% scales text only. Buttons keep their size; icons do not grow.
- Labels that no longer fit inside a button hide and the icon stays; the name shows on long press. This applies to the build window's buttons from 150% on the phone and from 175% on the Fold5.
- The info strip grows to three lines (72 dp) at 175% and above. The free view shrinks to match; the follow point moves with it.
- HUD on the phone at 150% and above: guests, rating, and the date chip (date, light phase, weather) fold into one Stats chip (96 x 48) that opens a popover with all of them. The light phase icon stays on the Stats chip itself so the phase is still always on screen. Cash and speed stay. The tracker starts collapsed.
- Panels: 380 dp wide on the phone at 150% and above; on the Fold5 two stacked panels become one at 200%.
- Tables in management screens scroll sideways rather than shrink text. Nothing is clipped or cut with an ellipsis where the text is a number.
- Tested at 200% on all three reference screens before each stop.

### 15.3 Reduce motion

On: camera follow and rotation cut instead of easing; no fling; UI slides become fades of 100 ms or less; tutorial pulses become static outlines; no button shake; no haptics; the ride camera softening in 12; fireworks strobe softened and slow day and night changes (DESIGN 21.5).

### 15.4 Sound

Music, Effects and Crowd volumes are separate sliders (10.5). No information is given by sound alone: every sound cue (breakdown, crash, money) has a notice or a visible change.

## 16. Reference layouts

Each wireframe is drawn to scale from the positions in this file by a script. Legend for the builder: StUp Steep up, Up, Flat, Down, StDn Steep down, End Switch end, Elem Elements, Lift, Xtra Extras, DmL Demolish last, LnL Lean left, Lvl Level, LnR Lean right, Str Straight, Fol Follow, `||` Pause, `<R` and `R>` rotate. In the HUD wireframes, Lt is the light phase icon (from Phase 5, 7.1). Colons are screen insets. Tildes are the Fold5 hinge band.

### 16.1 Phone, track builder (780 x 360 dp, 1 character = 8 dp, 1 line = 16 dp)

```
+--------------------------------------------------------------------------------------------------+
|:::: +----+           +-----------------------------------------------++----++-----++----++-----+ |
|:::: | X  |           |            Info strip: next piece             || || || <R  || R> || Fol | |
|:::: +----+           +-----------------------------------------------++----++-----++----++-----+ |
|:::: +------+ +-----+                                                  +------------------------+ |
|:::: | StUp | | End |                                                  |     Close circuit      | |
|:::: |      | |     |                                                  |                        | |
|:::: +------+ +-----+                                                  +------------------------+ |
|:::: +------+ +-----+                                                  +-------++------++-------+ |
|:::: |  Up  | |Elem |                                                  |  LnL  || Lvl  ||  LnR  | |
|:::: |      | |     |                                                  +-------++------++-------+ |
|:::: +------+ +-----+                                                  +-------++------++-------+ |
|:::: | Flat | |Lift |                      [ghost]                     |       ||      ||       | |
|:::: |      | |     |                                                  | Left  || Str  || Right | |
|:::: +------+ +-----+                free view 388 x 296               |       ||      ||       | |
|:::: +------+ +-----+                                                  +-------++------++-------+ |
|:::: | Down | |Xtra |                                                               +-----------+ |
|:::: |      | |     |                                                      +-------+|           | |
|:::: +------+ +-----+                                                      |       ||   BUILD   | |
|:::: | StDn | | DmL |                                                      | Undo  ||           | |
|:::: |      | |     |                                                      |       ||           | |
|:::: +------+ +-----+                                                      +-------++-----------+ |
|::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::|
|::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::|
+--------------------------------------------------------------------------------------------------+
```

### 16.2 Phone, park screen HUD (780 x 360 dp, same scale)

```
+--------------------------------------------------------------------------------------------------+
|:::: +----++--------------++---------++---------++------------+  +-----++-----+-----+-----+-----+ |
|:::: |Menu||   $12,430    || Gst 412 || Rt 640  ||  Lt Apr 3  |  |Bell || ||  | 1x  | 2x  | 4x  | |
|:::: +----++--------------++---------++---------++------------+  +-----++-----+-----+-----+-----+ |
|:::: +---------------------------+   +----------------------------------+                         |
|:::: |      Goal 600 guests      |   |       Toast: April closed        |                         |
|:::: |    Next: open 3 rides     |   |                                  |                         |
|:::: +---------------------------+   +----------------------------------+                         |
|::::                                                                                              |
|::::                                                                                              |
|::::                                                                                              |
|::::                                                                                              |
|::::                                          park view                                           |
|::::                                                                                              |
|::::                                                                                              |
|::::                                                                                              |
|::::                                                                                              |
|::::                                                                                              |
|::::                                                                                              |
|:::: +-----++------++-----+                                +------++-----++------++-----++------+ |
|:::: |Undo || Park ||View |                                |Build ||Path || Scen ||Land || Dem  | |
|:::: |     ||      ||     |                                |      ||     ||      ||     ||      | |
|:::::+-----++------++-----+::::::::::::::::::::::::::::::::+------++-----++------++-----++------+:|
|::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::|
+--------------------------------------------------------------------------------------------------+
```

### 16.3 Fold5 inner, track builder (900 x 750 dp, 1 character = 9 dp, 1 line = 18 dp)

```
+----------------------------------------------------------------------------------------------------+
|                       +----------------------------------------------------+                       |
|                       |               Info strip: next piece               |                       |
|                       |                    ride totals                     |                       |
|                       +----------------------------------------------------+                       |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                  [ghost]  follow point (450, 225)                                  |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
| +-----+                                                                +-----+-----++-----++-----+ |
| |  X  |                                                                | ||  | <R  || R>  || Fol | |
| |     |                                                                |     |     ||     ||     | |
|~+-----+~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~+-----+-----++-----++-----+~|
|~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ hinge band, no controls ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~|
|~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~|
|~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~|
| +-------++------+                                                       +------------------------+ |
| | StUp  || End  |                                                       |     Close circuit      | |
| |       ||      |                                                       |                        | |
| +-------++------+                                                       +-------+-------++-------+ |
| |  Up   || Elem |                                                       |  LnL  |  Lvl  ||  LnR  | |
| |       ||      |                                                       |       |       ||       | |
| +-------++------+                                                       +-------+-------++-------+ |
| +-------++------+                                                       +-------+-------++-------+ |
| | Flat  || Lift |                                                       |       |       ||       | |
| |       ||      |                                                       | Left  |  Str  || Right | |
| +-------++------+                                                       |       |       ||       | |
| | Down  || Xtra |                                                       +-------+---+------------+ |
| |       ||      |                                                                   |            | |
| +-------++------+                                                          +-------+|            | |
| +-------++------+                                                          |       ||   BUILD    | |
| | StDn  || DmL  |                                                          | Undo  ||            | |
| |       ||      |                                                          |       ||            | |
|:+-------++------+::::::::::::::::::::::::::::::::::::::::::::::::::::::::::+-------++------------+:|
|::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::|
+----------------------------------------------------------------------------------------------------+
```

### 16.4 Fold5 inner, park screen HUD (900 x 750 dp, same scale)

```
+----------------------------------------------------------------------------------------------------+
| +-----++--------------++----------++----------+----------------+                           +-----+ |
| |Menu ||   $12,430    || Gst 412  ||  Rt 640  |  Lt Apr 3 Y2   |                           |Bell | |
| |     ||              ||          ||          |    Sun 21C     |                           |     | |
| +-----++--------------++----------++----------+----------------+                           +-----+ |
| +---------------------------------+ +---------------------------------------+                      |
| |    Goal: 600 guests, rt 600     | |                 Toast                 |                      |
| |   Next: open 3 rides, 2 of 3    | |                                       |                      |
| +---------------------------------+ +---------------------------------------+                      |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                              park view                                             |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~|
|~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ hinge band ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~|
|~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~|
|~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~|
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                                                    |
|                                                                         +-----+-----+-----++-----+ |
|                                                                         | ||  | 1x  | 2x  || 4x  | |
|                                                                         |     |     |     ||     | |
|                                                                         +-----+-----+-----++-----+ |
| +------++------+------+                                    +------++------+------++------+------+  |
| | Undo || Park | View |                                    |Build || Path | Scen || Land | Dem  |  |
| |      ||      |      |                                    |      ||      |      ||      |      |  |
|:+------++------+------+::::::::::::::::::::::::::::::::::::+------++------+------++------+------+::|
|::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::::|
+----------------------------------------------------------------------------------------------------+
```

### 16.5 Windows, 1920 x 1080 window with mouse (1 character = 20 dp, 1 line = 24 dp; bars drawn taller than scale so their labels fit)

```
+------------------------------------------------------------------------------------------------+
|+----------------------------------------------------------------------------------------------+|
|| Top bar 48 tall: Menu, cash, guests, rating, date, light, weather, goal, bell, || 1x 2x 4x   ||
|+----------------------------------------------------------------------------------------------+|
|                                 +----------------------------+                                 |
|                                 |    Info strip, 48 tall     |            +-------------------+|
|                                 |       (builder open)       |            |                   ||
|                                 +----------------------------+            |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |    Info panels    ||
|                                                                           | up to 3, stacked  ||
|                                                                           |     400 wide      ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                          park view, mouse and keys                        |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           |                   ||
|                                                                           +-------------------+|
|                                                                             +-----------------+|
|                                                                             |                 ||
|                                                                             |                 ||
|                                                                             |                 ||
|                                                                             |                 ||
|                                                                             |                 ||
|                                                                             |                 ||
|                                                                             |  Track builder  ||
|                                                                             |      dock       ||
|                                                                             |    360 x 384    ||
|                                                                             |                 ||
|                                                                             |                 ||
|                                                                             |                 ||
|                    +--------------------------------------------------+     |                 ||
|                    |                Tool bar, 64 tall                 |     |                 ||
|                    | Build Path Scenery Land Demolish Undo Park Views |     |                 ||
|                    +--------------------------------------------------+     +-----------------+|
+------------------------------------------------------------------------------------------------+
```

### 16.6 Windows, track builder dock (360 x 384 dp, 1 character = 6 dp, 1 line = 12 dp; keys shown on the buttons)

```
+------------------------------------------------------------+
| +-------+             +-------++------++-------++-------+  |
| |       |             |       ||      ||       ||       |  |
| |   X   |             |  Fol  ||  ||  ||  <R   ||  R>   |  |
| |       |             |       ||      ||       ||       |  |
| +-------+             +-------++------++-------++-------+  |
| +---------++--------+  +---------------------------------+ |
| |         ||        |  |                                 | |
| | StUp R  ||End Tab |  |         Close circuit C         | |
| |         ||        |  |                                 | |
| +---------++--------+  +---------------------------------+ |
| +---------++--------+  +----------++---------++----------+ |
| |         ||        |  |  LnL A   ||  Lvl S  ||  LnR D   | |
| |   Up    || Elem V |  |          ||         ||          | |
| |         ||        |  +----------++---------++----------+ |
| +---------++--------+  +----------++---------++----------+ |
| |         ||        |  |          ||         ||          | |
| |  Flat   || Lift L |  |  Left Q  ||  Str W  ||  Rgt E   | |
| |         ||        |  |          ||         ||          | |
| +---------++--------+  |          ||         ||          | |
| +---------++--------+  +----------++---------++----------+ |
| |         ||        |                  +-----------------+ |
| |  Down   || Xtra X |                  |                 | |
| |         ||        |                  |                 | |
| +---------++--------+  +----------+    |      BUILD      | |
| +---------++--------+  |          |    |      Space      | |
| |         ||        |  |   Undo   |    |                 | |
| | StDn F  || DmL Bk |  |    ^Z    |    |                 | |
| |         ||        |  |          |    |                 | |
| +---------++--------+  +----------+    +-----------------+ |
|                                                            |
|                                                            |
|                                                            |
+------------------------------------------------------------+
```

## 17. Phase 1 track builder prototype

The first playtest must test the real risk: building a full circuit by thumb on a foldable phone, unfolded and folded.

Must be real:

1. The build window at the sizes and positions of 4.5 for the phone and the Fold5, with the right and left mirror setting, and the layout switching when the phone folds or unfolds (2.6).
2. The selection model: kept selection, steps toward the target, modifier drop, bank follows turn, variants by second tap (4.4).
3. Build with hold to repeat, Undo and Demolish last, with their different rules (4.12, 4.13).
4. The ghost with its outline styles, footprint shadow, chevrons and always visible outline (4.7); height marks (4.8).
5. The clearance check through `Park.check()` with the reason text for at least: object in the way, own track, too high, terrain in the way, not enough cash (4.9). The test map needs a few obstacles: trees, a path, a small hill.
6. Station placement (4.3), Switch end and building backward (4.17), tapping a middle piece to change its modifier or brake speed (with the cost shown first and one undo entry) or demolish it, and joining the gap as one batch (4.18).
7. Elements picker for the looping coaster: the vertical loop, the S-bend and the helix (Left and Right flip them, Up and Down pick the helix direction), with the inline roll shown disabled as "Needs research" so the disabled state is seen once (4.14, 4.21). The corkscrew is not offered: the looping coaster can never build one (ROSTER 2.3). Lift and Extras with brakes (4.15).
8. Close circuit with its route search (4.16).
9. Test, with real train physics, the camera framing and following the train, and the result card (4.20).
10. Camera: pan, pinch, twist with the thresholds of 2.2, rotate buttons, Follow and its override (3.2, 4.11).
11. Building while paused (4.22).
12. A touch logger: counts every touch by control and records the time per piece and the total time to close the circuit, written to a log file in the app's own storage, so the playtest gives numbers to compare with 4.27.
13. Windows mouse and the builder key map (4.23), since it costs little and helps the lead test.

May be faked or left out:

- The park: a flat 48 by 48 field with a few obstacles, no guests, no paths beyond the test obstacles.
- Money: a fixed cash value and placeholder prices, enough to show costs and the "not enough cash" reason.
- One coaster type (the looping coaster). Other types' hidden controls can wait.
- The build menu: the prototype opens straight into station placement.
- Entrance and exit placement, the ride panel, ratings and why lines (the result card can show raw measurements).
- Art: placeholder materials, no supports beyond lines.
- HUD: only Pause, speed and Undo.
- Saving, research, block brakes, photo, launch, tunnels and underground.
- The left side mirror on Windows.

## 18. Coverage

### 18.1 Brief section 9, touch controls

| Brief bullet | Covered in |
|---|---|
| Track building on a touchscreen is the first risk | 4 (all), 17 |
| Build window: large buttons for direction, slope, bank and special pieces | 4.5, 4.6, 4.14, 1.3 |
| A ghost preview of the next piece | 4.7 |
| Build, Undo, and a demolish-last button | 4.12, 4.13 |
| Minimum touch target 48 dp | 1.3, every size table |
| The camera follows the build point | 3.2, 4.11 |
| One-finger drag pans, pinch zooms, two-finger twist or buttons rotate | 2.2, 2.3, 3.1 |
| Height marks and a clearance preview show collisions before the player commits | 4.8, 4.9, 5.2, 5.3 |
| Paths and scenery paint by dragging | 5.2, 5.3 |
| Terrain tools raise and lower by dragging up and down on a selected area | 5.4, 5.5 |
| Every ride, guest, staff member and stall opens an info panel on tap | 2.1, 8 |
| The Windows build supports mouse and keyboard with the same windows | 2.4, 2.7, 4.5, 4.23, 16.5, 16.6 |

### 18.2 Brief section 7, player comfort

| Brief bullet | Covered in |
|---|---|
| Autosave, and a save on every app pause; a phone call must never cost the player a park | 2.6, 10.4, 10.8 (the saving rules themselves are DESIGN 21.1 and ARCHITECTURE 11) |
| Undo for building actions | 4.13, 6 |
| A playable tutorial scenario | 14 |
| Accessibility: colorblind-safe overlays | 15.1 |
| Accessibility: text scaling | 15.2 |
| Accessibility: reduce motion that also softens the ride camera | 15.3, 12 |
| Accessibility: separate music and effects volume | 15.4, 10.5 |

### 18.3 DESIGN section 22, interface requirements

| DESIGN | Covered in |
|---|---|
| 22.1 Camera and views | 3, 7.6, 15.1 |
| 22.2 Track build window (hidden, disabled with reason, ghost refusal; tap a built piece for modifier or brake speed) | 4, 4.9, 4.14, 4.15, 4.18, 4.21 |
| 22.3 Height marks and clearance | 4.8, 4.9 |
| 22.4 Painting by dragging | 5.2 to 5.6, 5.9 |
| 22.5 Info panels | 8 |
| 22.6 Ride camera | 12 |
| 22.7 Windows | 2.4, 2.7, 4.23 |
| 22.8 Always on screen, with the light phase icon | 7.1 to 7.4, 15.1 |
| 22.9 What panels and previews may show | 4.10, 4.14, 4.16, 5.8, 5.10, 8.2, 8.3, 9.5, 13 |

### 18.4 Other design rules the interface shows

| Rule | Covered in |
|---|---|
| DESIGN 6.2: no clock, durations in game minutes, capacity per month | 7.1, 8.2, 8.3, 9.5 |
| DESIGN 9.7 and ECONOMY 4.1, 4.5: price limits, Suggest, starting prices | 8.2, 8.5, 9.2, 14 (steps 9 and 16) |
| DESIGN 9.14: Open after test | 4.20, 8.2 |
| DESIGN 9.15: capacity next to riders this month | 8.2, 9.5 |
| DESIGN 10.2: the four ways a piece can fail | 4.9, 4.14, 4.15, 4.21 |
| DESIGN 10.6: blocks on coasters, spacing on other tracked rides | 4.10, 4.15, 4.21, 8.2 |
| DESIGN 16.6: light phase icon with a word on tap | 7.1, 15.1, 16.2, 16.4 |
| DESIGN 19.4, 19.5: show schedule, "Watch at 1x", the 1x music label, "Slow to 1x for fireworks" | 7.5, 10.5, 13 |
| DESIGN 21.2: batches and piece modifier changes as one undo entry each | 4.13, 4.16, 4.18, 5.10, 6 |
| DESIGN 4.3: scenario editor start settings | 11.2 |
| SCENARIOS 2: the tutorial | 14 |

## 19. Assumptions

1. Densities: the phone at 3.0 (780 x 360 dp), the Fold5 inner screen at 2.4 (about 900 x 750 dp), Windows at 1 dp per pixel at 100% OS scale. Insets of 32 dp on the cutout side and 16 dp at the bottom on phones.
2. On the Fold5 inner screen in landscape the hinge runs across the middle. Godot cannot detect it or the posture without a plugin, so the hinge band is placed by screen shape (2.6).
3. When the app returns from a system pause, the game comes back paused.
4. Piece geometry used for the reference ride and its count (4.25). Checked against DESIGN 10.1 as now written: steep 8 m per tile, gentle 2 m per tile (fixed by the lead) and the medium curve in 3 by 3 tiles match. Still assumed, because DESIGN 10.1 leaves them to the coaster-engineer: transitions and bank transitions are separate 1 tile pieces that change one step; flat to gentle 1 m and gentle to steep 4 m; the vertical loop 4 tiles long in line. If the catalog differs, the number of Builds in 4.25 changes but the shape choices, and so most of the touches, do not.
5. Window defaults that ROSTER does not set, so this file sets them as starting values the player can change: station length 6 tiles (4.3); starting curve size medium, else small (4.4); bank follows turn at level 1 (4.4). Two values belong to other owners and are not in ROSTER yet: the default trim brake speed per type (4.15), for the coaster-engineer or game-designer; and how the bobsled's "bank set by the trough" works, read here as curves that bank by themselves with no bank buttons (4.21).
6. ROSTER, ECONOMY and SCENARIOS now exist. Money figures in examples follow ECONOMY 2 to 4 (path, land, terrain and track costs, fair and suggested prices). Figures for things ECONOMY leaves to each scenario, such as land price, use a typical value and say so.
7. In the track builder, Undo acts only while the newest undo entry belongs to this ride.
8. A test can run without an entrance and exit. Opening needs them (DESIGN 9.1).
9. There is no redo.
10. Space builds in the track builder and does nothing on the park screen; P pauses everywhere.
11. Panels open at once: one on the phone, two on the Fold5, three on Windows.
12. Patrol zone edits commit once on Done, since zones are not undoable.
13. Track designer tests run at 4x by default.
14. Launch is an Extras chip, not the Lift button, because the launched coaster has both (ROSTER 2.3). The touch count does not change, since the reference ride has no launch.
15. The date chip opens a date popover with the light phase word and an Objective row, instead of opening the objective straight away, so that DESIGN 16.6's "word on tap" needs no separate small target. The objective tracker stays the main door to the objective.
16. A demolish preview warns only about what the command check sees on the tiles involved. It never counts guests who would be cut off, since that needs a path search (DESIGN 22.9).

Settled since the first version and removed from this list: hidden against disabled pieces (now DESIGN 10.2), piece modifier and speed changes as undoable actions (DESIGN 21.2), close circuit and join gap as batches with a bounded route search (DESIGN 21.2, ARCHITECTURE 5.4 and 7.2), and the tutorial (SCENARIOS 2). No request from this file to another owner is still open except the two values in item 5.

## 20. Open questions for Bart

Each question has my recommendation, which this file uses until you answer.

1. Which hand holds Build? This file puts Build and direction under the right thumb and slope under the left, with a setting to mirror. Is right the right default for you? Recommendation: right by default, with the mirror setting in Controls.
2. One hand or two? The phone builder is laid out for two thumbs in landscape. A one thumb layout is possible but costs view space and more taps. Is two handed play fine for 1.0? Recommendation: two thumbs for 1.0, and judge it on a foldable in the first playtest.
3. Should opening the track builder pause the game by itself? This file leaves the speed as it was, with a Pause button in the builder. Recommendation: leave the speed alone, since every builder action works while running or paused.
4. On the Fold5 inner screen, landscape puts the hinge crease across the middle of the screen. Do you want the app locked to landscape there, as now, or should it also allow holding the unfolded phone like a book (nearly square, crease running down the middle)? Recommendation: landscape only for 1.0, since Godot cannot see the hinge and every layout keeps the crease band empty.
