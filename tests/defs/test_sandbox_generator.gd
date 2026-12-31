# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Pins what sandbox map generator 1 makes (ScenarioDef.SANDBOX_GENERATOR):
## the map recipe and the land a park builds from it, for every kind of
## land and two sizes, at one seed.
##
## A saved sandbox names its generator, so the same choices must always make
## the same map. If one of these hashes changes, do not write the new hash
## here. Keep generator 1 as it is, add generator 2 for the new map
## (SANDBOX_GENERATOR = 2, chosen by the "generator" choice), and pin that
## one in a table of its own.

const SEED: int = 4242
## [size, terrain, md5 of the recipe, md5 of the land: corners, water, gate].
const PINNED: Array = [
	[32, "flat", "9bd95c3ad17fa93222b27b0276cc7094", "c154580a949a60c62aaed91b5001d5ff"],
	[32, "hills", "17441a9885c2f4cfd90cb2a75fa8a391", "8f18464c818770738317f2fffaab3b51"],
	[32, "lake", "eb66c7511cb9447bc31da98be0e1063e", "0732dec6e058e0b36dfd9f9d2d9381ad"],
	[32, "valley", "eb5e4931f997915eec5fbd7c55dd384a", "634f314059774f5853397c092a4abfd6"],
	[32, "island", "051d96f1390d0a9e7495495393978ec6", "ea3922e46be9ca4fe19a8eb1a2e56fbc"],
	[32, "mountain", "49bd8fbddb7d09e0c4a3aab029ab9c99", "5a0c5aba6c6ccc22798edb1784844e06"],
	[96, "flat", "dd958df36ea06e469d5a4551eacdcd92", "2fb9e883d8bea01f79d230beb582cca4"],
	[96, "hills", "a59864fac6025be062cb5e35b68741bc", "590cc868c4a8e1246c10379c54e96590"],
	[96, "lake", "4efcb2c9fa37bdecfd1075dfafda4d65", "ba4ea31b25d0683ac20ecd8e1d441061"],
	[96, "valley", "c023efbc9a7cabc2c154706a7e6aabec", "80f9686d19080eb3288b0ec6df371f9d"],
	[96, "island", "75ae8d62ee38d0a33885fffbffd49f92", "068c91d0989f934f304abeff580410a5"],
	[96, "mountain", "550018bc5253067996b563a45c9fade8", "645bc782c2b4a9d59ea6858923d14f37"],
]


func test_generator_1_makes_the_same_maps_as_always() -> void:
	assert_eq(ScenarioDef.SANDBOX_GENERATOR, 1, "a new generator gets its own table here")
	var lib: DefLibrary = DefLoader.new().load_all()
	var kinds: Dictionary = {}
	for row: Array in PINNED:
		var n: int = int(row[0])
		var terrain: String = str(row[1])
		kinds[terrain] = true
		var recipe: String = JSON.stringify(ScenarioDef.sandbox_map(n, terrain, SEED)).md5_text()
		assert_eq(recipe, str(row[2]), "recipe %d %s: a changed map needs a new generator number" % [n, terrain])
		var p: Park = Park.new(lib, 9)
		p.scenario.start(p, ScenarioDef.make_sandbox({"size": n, "terrain": terrain, "seed": SEED}))
		var w: World = p.world
		var land: String = JSON.stringify([Array(w.corners), Array(w.water), w.gate_tile.x, w.gate_tile.y, w.gate_dir]).md5_text()
		assert_eq(land, str(row[3]), "land %d %s: a changed map needs a new generator number" % [n, terrain])
	assert_eq(kinds.size(), ScenarioDef.SANDBOX_TERRAINS.size(), "every kind of land is pinned")
