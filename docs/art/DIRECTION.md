# Art direction: Bright day at the fair

Decided by the lead on 2026-12-23, after a playtest found the graphics weak, old and outdated and called for sharper, more creative, more interesting and more fun art. This replaces direction B (Inked poster). Where STYLE.md disagrees with this file, this file wins. The art-dev brings STYLE.md in line.

## The feeling

The first sunny Saturday of summer. Saturated candy color on lush green, glossy paint, brass and glass, strings of bulbs, water that sparkles, flags that move. A modern premium mobile game, not a retro one. When the player zooms in on any ride there is something to find. When the player zooms out the park glows with color.

## What was wrong

1. One olive green everywhere, brown shadows with a dot screen, beige sky and beige panels. Everything looked faded.
2. Hard black outlines and jagged edges. They read as old, and on a phone they shimmer.
3. Bare ground with nothing on it. A thick brown slab for a map edge.
4. Rides stood on plain flat disks with little detail. Stalls were all the same box.
5. Crowds were a dark brown mass.

## Rules

- No ink outlines on models. Shape comes from light: smooth shading on round things, small bevels on boxes, a soft rim light, darkening toward the ground and under roofs.
- Shading: warm sun, sky blue fill from above, soft green bounce from below. Shade is a cooler, still colorful version of the surface. Never grey, never brown, never dotted. Soft shadow edges.
- Color: strong and clean. Each ride picks a palette of three colors plus white and gold, and no two neighbors in the build menu share one. White trim makes color look brighter. Dark colors only as small accents.
- Finish: five surface finishes, below. Every ride uses at least gloss, metal and glow.
- Detail in three sizes: a silhouette you know from far away, medium parts (rims, panels, stairs, railings, a control booth, signs), and small trim (bulbs, stars, stripes, rivets, bunting).
- One big idea per model. A burger stall is a burger. A donut stall has a giant donut. A pirate ship has a figurehead and sails.
- Motion: flags, bulbs that chase, water that ripples, trees that sway a little. All in shaders, no cost per object. Reduce motion turns it down.
- Original designs only. Nothing copied from any game, film or brand.

## Palette (sRGB)

| Use | Hex |
|---|---|
| Grass, light and dark mowing stripes | #62BA4A, #53AB43 |
| Grass outside the park | #3D8842 |
| Leaf greens | #3FA34D, #63BF4B, #2E8B57, #A4D65E |
| Blossom | #FF8FB8, #FFC2D9, #FFD166 |
| Paving, light and joint | #F4E3C3, #DCC49A |
| Queue carpet | #B03C6E with white edge, yellow rails |
| Water shallow, deep, foam | #4FD6E0, #1488C8, #FFFFFF |
| Red, coral | #F0353F, #FF6B57 |
| Orange, sun yellow, gold | #FF9326, #FFD02E, #F2B134 |
| Mint, teal, sky, royal blue | #4EDBA6, #12B5B0, #38B6FF, #2B5BE3 |
| Violet, magenta, pink | #8450E6, #E83E9C, #FF8FC4 |
| White, warm white, navy (the darkest color) | #FFFFFF, #FFF6E5, #22305C |
| Sky top, horizon | #4DB7F5, #D9F3FF |
| Night sky top, horizon | #131A4A, #5B3B8C |

## Finishes: one shared material, chosen by vertex color alpha

Colors passed to MeshKit carry the finish in alpha. The solid shader reads it. So a model stays one mesh and one material.

| Call | Alpha | Look |
|---|---|---|
| `ModelStyle.matte(c)` or a plain color | 1.0 | cloth, stone, plaster, leaves |
| `ModelStyle.gloss(c)` | 0.8 | painted and lacquered parts, with a clean highlight |
| `ModelStyle.metal(c)` | 0.6 | chrome, brass and steel, with a sky reflection |
| `ModelStyle.glass(c)` | 0.4 | windows and domes: opaque, sky reflection, lit from inside at night |
| `ModelStyle.glow(c)` | 0.2 | bulbs and neon: bright by day, glowing at night, chasing gently |

Use the exact values, on whole faces. Never blend two finishes across a face.

## Budgets

A stall under 5,000 triangles, a flat ride under 20,000, a tree under 700, a small scenery item under 1,200, a coaster car under 2,500. Models with moving parts keep the parts few (under 12 unless the ride needs seats that move on their own). Repeated things (guests, trees, tufts) are MultiMesh. The frame targets in the brief still hold: 60 on the Fold5 with 2,000 guests and 40 rides.

## How to judge your own work

Render it, open the PNG and look. Ask: would this picture make someone install the game? Is it clear at phone size? Is there one thing on it that makes you smile? If not, go again. Do at least two rounds of look and improve on every model.
