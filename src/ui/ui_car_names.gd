# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiCarNames
extends RefCounted
## The short plain names of the train looks a coaster can choose for its cars
## (the ids in data/coasters under train_styles). One table.

const NAMES: Dictionary[String, String] = {
	"sleek": "Sleek",
	"hyper": "Hyper",
	"bobsled": "Bobsled",
	"launch_rocket": "Rocket",
	"classic_wood": "Classic wood",
	"inverted": "Inverted",
	"suspended": "Hanging",
	"junior_animal": "Animals",
	"mine_cart": "Mine cart",
	"steam_train": "Steam train",
	"wing": "Wing",
	"stand_up": "Stand up",
	"vertical_drop": "Drop",
	"water_boat": "Boat",
	"log": "Log",
	"moonwalk_car": "Moon car",
	"cloud_car": "Cloud car",
	"skyline_car": "Skyline",
	"storm_car": "Storm car",
	"giant_car": "Giant",
	"bamboo_raft": "Bamboo raft",
	"blade_car": "Blade",
	"dragon": "Dragon",
	"floorless_car": "Floorless",
	"flying": "Flying",
	"longboat": "Longboat",
	"mouse_car": "Mouse car",
	"pipeline_car": "Pipeline",
	"sidecar": "Sidecar",
	"soapbox": "Soapbox",
	"somersault_car": "Somersault",
	"spinning": "Spinning",
	"steeple_horses": "Horses",
	"superbike": "Bike",
	"toboggan": "Toboggan",
	"trapdoor_car": "Trapdoor",
	"treetop_cycle": "Treetop cycle",
	"twin_spike_car": "Twin spike",
}


## The name of a look, or the id made readable when the table has none.
static func name_of(id: String) -> String:
	if NAMES.has(id):
		return NAMES[id]
	return id.replace("_", " ").capitalize()
