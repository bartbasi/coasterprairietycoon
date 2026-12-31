# Art direction pitches

Three looks for the game, shown on one small park built entirely in code. Pick one. It sets the look of every model, the lighting and the colors.

## What the screenshots show

Each direction draws the same diorama with the same layout. Only shapes, colors, shading and lighting change.

- A 24 by 24 tile patch (96 m square) on corner heights in 1 m steps: a hill in the near left corner, a flat park, and a pond on the right.
- Paths, a three lane queue with railings, and a station.
- A steel coaster of 244 m: station, chain lift to 20 m, crest turn, first drop, vertical loop, banked turn and brake run. Rails, spine and ties are swept along the track. Supports reach the ground. A four car train with riders waits in the station.
- A carousel, a food stall with a counter and a round sign, benches, lamps, bins and flower beds.
- About 97 guests drawn with one MultiMesh, in the queue, on the platform, in the train and on the paths.
- About 64 trees of three kinds and 72 bushes.

The camera is orthographic, yaw 45 degrees, pitch 33 degrees down.

Files in docs/art/pitches/, per direction (`a_toybox_`, `b_inked_`, `c_miniature_`):

- `*_day_wide.png`: the whole diorama in daylight, 2176 by 1812 (the Fold5 inner screen).
- `*_day_close.png`: the station, queue, stall and carousel, 2176 by 1812.
- `*_dusk_wide.png`: the wide view at night with lamps and ride lights on, 2176 by 1812.
- `*_phone.png`: the wide view at 2340 by 1080.
- `compare_day_wide.png`: the three day wide shots side by side, labeled.

To regenerate every image, run this from the repo root (it needs a real window, not headless):

```
timeout 600 godot --path . -s res://prototypes/art_pitch/capture.gd
```

Options after `--`: `--styles=a,b,c`, `--shots=day_wide,day_close,dusk_wide,phone`, `--no-measure`, `--no-sheet`. Each shot renders in a SubViewport at the target size with 4x MSAA, so the window size does not matter.

## How every direction is built

These parts are shared, so they apply to whichever direction is picked.

- Every model is merged into a few meshes per object group (terrain, track, supports, station, train, carousel, stall, furniture, plants, lights). One shared material per kind of surface: solid, detail, water, bulb, light pool, guest. No object has its own material. Color comes from vertex colors.
- Guests are one MultiMesh. Each guest's shirt, trousers, skin and hair colors are four palette indices in its instance data. The vertex colors of the figure mark which part is which, and the guest shader picks the colors. One draw call for any number of guests.
- Night uses no real lights. Lamp heads and ride bulbs are an emissive material that turns on at night. Glows round lamp heads are camera facing quads in one MultiMesh. Pools of light on the ground are flat discs with an additive shader. All three scale to thousands of lamps with no per light cost in the renderer. Real omni lights in the Mobile renderer are limited per mesh and would not survive merged meshes.
- Water color comes from the distance to the shore, baked into the vertex data. No depth texture read and no transparency.
- One directional light with shadows. A and C add a second light with no shadows as a cool fill.
- No post processing: no glow, no SSAO, no screen space effects, linear tone mapping.

## A. Toybox

The park as a set of painted wooden toys on a play mat. Everything is soft and rounded. The ground is a pastel checker, like a board. The rides are the strongest colors in the picture.

Palette:

| Use | Hex |
|---|---|
| Grass (two checker tones) | #AAD480, #A0CC78 |
| Hill top | #C4E09A |
| Path tiles | #F6DFB0 |
| Clay sides, board | #E3A273, #C98B5E |
| Water deep, shallow, foam | #5DB4E0, #9BDCF2, #F4FBFF |
| Toy red (track, fences) | #E5484D |
| Toy blue (supports, posts) | #3D7DD8 |
| Toy yellow (roof, train) | #F7C548 |
| Pink (carousel, blossom) | #F27BA6 |
| Green (stall, trees) | #4DB36B, #6CC07A |
| Cream trim | #FFF3DF |
| Backdrop | #F9EBD7 to #F2D2C2 |
| Dusk sky | #2C2752 to #6A4F86 |

Shading and light: a custom light function with wrapped diffuse light, so the dark side never goes black. Shadows are soft (PCF blur) and only dim the surface to 30 percent. A warm sun from the left, a lilac ambient and a cool fill. No specular. Every box has rounded edges and every post a rounded cap.

Guests: peg dolls. A rounded body, a ball head and a cap of hair, 18 percent larger than life so they read at a distance. 200 triangles each.

Track and terrain: thick red tube rails on a red spine, cream bar ties, fat blue columns on round feet. The terrain uses smooth normals. The diorama sits on a rounded wooden board.

Night: a purple sky, moonlight in blue lilac, warm lamp globes with soft round pools. Guests get a small lift in brightness so the crowd stays visible.

Cost in the diorama:

| Measure | Value |
|---|---|
| Static triangles | 174,180 |
| Guest figure | 200 triangles (19,400 for 97 guests) |
| Draw calls (from the viewport render info) | 22, plus 19 in the shadow pass |
| Primitives drawn | 193,604, plus 192,096 in the shadow pass |
| GPU time, wide day view, 2176 by 1812, 4x MSAA, this PC | 1.9 to 2.2 ms |
| CPU render time | 0.2 ms |
| Shader features | custom light(), vertex colors, emission at night |

Risks on mobile: rounded shapes cost triangles. The rounded boxes, smooth spheres and lathes make A the heaviest of the three, three and a half times B. At full scale (40 rides, 2,000 guests at 400,000 guest triangles) it will need lower detail meshes at the far zoom and fewer bevel steps on small parts. Soft PCF shadows cost more than hard ones. The pastel colors rely on linear tone mapping and could look washed out on a dim phone screen.

Fit for a roster built in code: good. A small kit (rounded box, lathe, ball) covers most rides and scenery. Rounded joins hide where parts meet. Themes are palette swaps on the same shapes. The look is friendly and broad, but it is also the most familiar of the three; the board and checker help it feel like our own.

## B. Inked poster

The park as a printed fairground poster. Flat color in three bands, dark ink outlines, a fixed palette of about ten colors, and a fine printed dot screen in the shade.

Palette (every surface uses one of these):

| Use | Hex |
|---|---|
| Ink (outlines, ties, path edges) | #2B2233 |
| Paper cream | #F1E4C8 |
| Poster red | #C8452F |
| Mustard | #E3A833 |
| Teal | #2F7F7A |
| Deep blue | #2D4B73 |
| Grass sage | #A9B86A |
| Tree olive, dark pine | #5E7744, #3F5E3E |
| Path | #EBDDBE |
| Earth sides | #B5683F |
| Water deep, shallow | #2F7F7A, #4E9E92 |
| Backdrop | #EFE2C4 to #E6D3AC |
| Dusk sky | #1A1E36 to #3A3358 |

Shading and light: a custom light function does all the lighting. Three hard bands (shade, half and full light) with hard shadows. The shade color is a cool violet, so shadows shift hue instead of going grey. In the shade band a screen space dot pattern darkens the color slightly, like halftone printing. Outlines are an inverted hull: a second pass of the same mesh, drawn back faces only, pushed out along a smoothed normal by a fixed 1.6 pixels. The kit stores the smoothed normal in a spare vertex channel, so any mesh gets an outline for free. Small dense parts (ties, chain, railings, terrain, paths) are not outlined, to keep the picture clean.

Guests: blocky figures with a square torso, a low poly head and flat hair. With the outline they read as clear silhouettes even at the far zoom. 72 triangles each.

Track and terrain: red tube rails with six sides, a square spine, ink ties, cream columns on ink footings. The terrain is flat shaded per tile. Paths have an ink border where they meet the grass. Water is two flat tones with cream wave strokes and a cream shore line.

Night: the same bands under a cool blue moon. Lamps get hard edged two step pools and glows, like printed light. Ink stays dark.

Cost in the diorama:

| Measure | Value |
|---|---|
| Static triangles | 49,834, of which 28,252 are outlined (drawn twice) |
| Guest figure | 72 triangles (6,984 for 97 guests, doubled by the outline) |
| Draw calls (from the viewport render info) | 22, plus 19 in the shadow pass |
| Primitives drawn | 92,078 (includes the outline pass), plus 90,570 in the shadow pass |
| GPU time, wide day view, 2176 by 1812, 4x MSAA, this PC | 1.2 to 1.7 ms |
| CPU render time | 0.15 ms |
| Shader features | custom light() with bands and dot screen, inverted hull outline pass, vertex colors |

The draw call count is the same as A even though the outline pass draws the outlined meshes again. The primitive count includes that pass. It looks like the counter does not count the second pass, so expect about ten more real draw calls.

Risks on mobile: the outline pass doubles vertex work on outlined meshes and adds a draw per outlined mesh. It is still the cheapest of the three. A fixed pixel outline gets dense at the far zoom in a crowd of 2,000; the fix is to drop guest outlines past a zoom level. Hard shadow edges show stair steps if the shadow map is small on a phone. The faceted terrain shows the tile diagonals as flat patches on steep slopes, which is part of the look but visible on the hill.

Fit for a roster built in code: the best of the three. Flat boxes and low sided lathes are the simplest shapes to write. The fixed palette keeps 60 rides from different hands looking like one game. Themes become palette sets in the same ink family. The risk is sameness: every theme has to work within a limited palette.

## C. Crisp miniature

The park as an architect's model or a model railway layout. Finer proportions, thin steel, soft shadows, natural greens with mowing stripes, and visible structure on supports and track.

Palette:

| Use | Hex |
|---|---|
| Grass, light stripe, hill | #5C8743, #6A934C, #7C9E57 |
| Slope earth | #7A7350 |
| Path, curbs | #D3CBBB, #A59D8F |
| Soil sides | #7A5B40, #5E4532 |
| Water deep, shallow | #427A8A, #62A0A6 |
| Rails and spine | #2E7FA0 |
| Supports | #ECEAE3 |
| Train | #D9412F, #F2F0EA |
| Roof zinc, trim | #7E8B94, #B5483A |
| Carousel | #B83A3A, #F1ECE2, #C9A24A |
| Trees | #3F6B3A, #5D8C3E, #86A64C |
| Backdrop | #E3E9EC to #C3CED3 |
| Dusk sky | #151C28 to #2E3A4D |

Shading and light: the standard Godot lighting (diffuse plus a weak specular) on vertex colors. Soft shadows from a sun with a 1.2 degree angular size. Trees and bushes are jittered faceted clusters with a vertex color gradient, darker at the base and lighter at the crown. The lawn has mowing stripes per tile row. Water has a low roughness and reflects the sky.

Guests: slim figures with two legs, two arms, a torso and a round head, close to real proportions. They read by their bright shirts. 252 triangles each.

Track and terrain: thin tube rails on a round spine with triangular tie frames every meter. Tall supports become braced towers with two splayed legs, cross bars and diagonals on concrete footings. The lift has a catwalk and a hand rail. The loop has side towers and a goal post frame over the top. The diorama sides show topsoil, soil and subsoil bands.

Night: a dark blue night, soft warm lamp pools, bulbs on the lift and loop, and the carousel lit from inside. It is the most realistic night and the darkest.

Cost in the diorama:

| Measure | Value |
|---|---|
| Static triangles | 119,184 |
| Guest figure | 252 triangles (24,696 for 98 guests) |
| Draw calls (from the viewport render info) | 24, plus 21 in the shadow pass |
| Primitives drawn | 143,904, plus 142,396 in the shadow pass |
| GPU time, wide day view, 2176 by 1812, 4x MSAA, this PC | 2.1 to 2.4 ms |
| CPU render time | 0.2 ms |
| Shader features | standard lighting, soft (PCSS) shadows, sky reflection on water, vertex colors |

Risks on mobile: thin parts (3 to 5 cm braces and rails) shimmer at the far zoom without MSAA. Soft shadows from an angular sun size are the most expensive shadow filter; on phones it should drop to plain PCF. Guests are the heaviest of the three (504,000 triangles for 2,000) and need a lower detail version at the far zoom. Realism invites comparison with real photos, so weak models stand out more.

Fit for a roster built in code: the hardest. Each ride needs real structure (towers, braces, frames) to look right, which means more code and more review per ride. The supports, towers and catwalk shown here are already procedural, so the coaster family is in good shape. Themes need believable materials, which vertex colors alone only partly give.

## Side by side

| | A Toybox | B Inked poster | C Crisp miniature |
|---|---|---|---|
| Static triangles | 174,180 | 49,834 | 119,184 |
| Guest triangles | 200 | 72 (x2 with outline) | 252 |
| GPU ms on this PC | 1.9 to 2.2 | 1.2 to 1.7 | 2.1 to 2.4 |
| Reads at far zoom | good (big, round, bright) | best (outlines) | fair (thin) |
| Night | soft and warm | graphic | realistic, darkest |
| Effort per ride | low | lowest | highest |

## What these numbers do not prove

- They were measured on a GTX 1650 Ti at 2176 by 1812 with 4x MSAA. Nothing was run on the Fold5 or a mid-range phone. A phone GPU is several times slower than this one.
- The diorama is about 1/28 of a 128 by 128 map with one ride. Triangle counts at full scale need lower detail meshes at the far zoom in every direction. Phase 1 should measure that.
- Rides are not animated and the camera was not rotated through the four steps.

## Recommendation

I recommend B, Inked poster.

- It looks the most like our own game. Flat bands, ink and a printed dot screen come from fairground posters, not from other games.
- It is the cheapest to draw: about two thirds of the GPU time of the others, and well under half their triangles.
- Outlines keep guests and rides readable at the far zoom, which matters most on a phone.
- It is the easiest to build in code for 60 rides and 8 themes. Simple shapes plus a fixed palette keep work from different agents consistent.
- Night works as a style choice, not only a darker picture.

The risks to watch are outline clutter in big crowds and a palette that must stretch across eight themes. A is a good second choice if a softer, friendlier look is wanted. It costs more triangles but is just as easy to build. I would not pick C for a phone game of this size. It looks good, but it costs the most to draw and to build, and it hides problems the least.
