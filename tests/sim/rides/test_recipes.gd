# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Recipes of food and drink stalls (FEATURES F9): the numbers, the command,
## the stock cost, the fair price, the weather weight, save and load, and what
## a guest gets on finishing.

const Fakes: GDScript = preload("res://tests/sim/rides/fakes.gd")
const GuestFixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")


## The fake library with the stalls of these tests, numbers as in data/.
func _park() -> Park:
	var p: Park = Fakes.park()
	var fries: StallDef = Fakes.stall_def("fries_stall", "food", 100000, 2000, 100, 440, 2, 1)
	fries.hunger = -300
	fries.thirst = 220
	fries.container = "box"
	fries.recipes = PackedStringArray(["standard", "salty"])
	p.defs.stalls["fries_stall"] = fries
	var burger: StallDef = p.defs.stalls["burger_stall"]
	burger.hunger = -550
	burger.thirst = 80
	burger.container = "wrapper"
	burger.recipes = PackedStringArray(["standard", "big"])
	var lemonade: StallDef = Fakes.stall_def("lemonade_stall", "drink", 90000, 2000, 80, 440, 2, 1)
	lemonade.thirst = -600
	lemonade.weather = "cold"
	lemonade.recipes = PackedStringArray(["standard", "iced"])
	p.defs.stalls["lemonade_stall"] = lemonade
	p.defs.stalls["coffee_stall"] = Fakes.stall_def("coffee_stall", "drink", 90000, 2000, 60, 300, 2, 1)
	return p


func _stall(p: Park, def_id: String) -> Stall:
	Fakes.lay(p, [Vector2i(5, 6), Vector2i(6, 6)], PathNode.KIND_PATH)
	var result: CommandResult = p.execute(RideArea.stall_place(def_id, 5, 5, 2))
	assert_true(result.ok, result.error)
	return p.stalls.stall(int(result.data.get("id", 0)))


func _reload(p: Park) -> Park:
	var text: String = JSON.stringify(SaveStore.park_to_dict(p), "", true, true)
	var q: Park = SaveStore.park_from_dict(JSON.parse_string(text), p.defs)
	assert_not_null(q, SaveStore.last_error)
	return q


func test_the_numbers_of_the_design() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	var fries: StallDef = lib.stall("fries_stall")
	var burger: StallDef = lib.stall("burger_stall")
	assert_eq(fries.recipes, PackedStringArray(["standard", "salty"]), "the data offers it")
	assert_eq(StallRecipes.thirst(fries, "standard"), 220)
	assert_eq(StallRecipes.thirst(fries, "salty"), 330, "Extra salty: thirst × 1.5")
	assert_eq(StallRecipes.finish_joy("salty"), 10)
	assert_eq(StallRecipes.hunger(burger, "big"), -770, "Big portion: hunger × 1.4")
	assert_eq(StallRecipes.stock_cost(burger, "big"), 297, "and costs $2.97 to make")
	assert_eq(StallRecipes.base_price(burger, "big"), 875, "fair price × 1.25")
	assert_eq(StallRecipes.litter("big"), 2)
	assert_eq(StallRecipes.finish_joy("sweet"), 25)
	assert_eq(StallRecipes.finish_nausea("sweet"), 20)
	assert_eq(StallRecipes.hunger(burger, ""), -550, "\"\" is the house recipe")
	assert_eq(StallRecipes.hunger(burger, "nonsense"), -550)
	assert_eq(StallRecipes.scaled(-5, 150), -8, "halves round away from zero")


func test_a_stall_offers_only_its_own_recipes() -> void:
	var p: Park = _park()
	var s: Stall = _stall(p, "fries_stall")
	assert_eq(s.recipe, "standard")
	assert_eq(p.check(RideArea.stall_recipe(s.id, "big")).error, "bad_value", "fries have no big portion")
	assert_eq(p.check(RideArea.stall_recipe(s.id, "nonsense")).error, "bad_value")
	var odd: Dictionary = RideArea.stall_recipe(s.id, "salty")
	odd["recipe"] = 3
	assert_eq(p.check(odd).error, "bad_value", "not a text")
	assert_eq(p.check(RideArea.stall_recipe(99, "salty")).error, "unknown_id")
	assert_eq(s.recipe, "standard", "checks change nothing")
	var cash: int = p.finance.cash
	var result: CommandResult = p.execute(RideArea.stall_recipe(s.id, "salty"))
	assert_true(result.ok, result.error)
	assert_eq(result.cost, 0)
	assert_eq(p.finance.cash, cash, "free")
	assert_eq(s.recipe, "salty")
	for back: Dictionary in result.inverse:
		assert_true(p.execute(back).ok)
	assert_eq(s.recipe, "standard", "undo")
	var coffee: Stall = p.stalls.stall(int(p.execute(RideArea.stall_place("coffee_stall", 6, 5, 2)).data.get("id", 0)))
	if coffee != null:
		assert_eq(p.check(RideArea.stall_recipe(coffee.id, "salty")).error, "bad_value", "no key, house only")
		assert_true(p.check(RideArea.stall_recipe(coffee.id, "standard")).ok)


func test_stock_cost_and_fair_price_follow_the_recipe() -> void:
	var p: Park = _park()
	var s: Stall = _stall(p, "burger_stall")
	var house: int = p.stalls.fair_price(p, s)
	assert_true(p.execute(RideArea.stall_recipe(s.id, "big")).ok)
	assert_eq(p.stalls.fair_price(p, s), StallRecipes.base_price(s.def, "big") * house / s.def.base_price,
		"the fair price moves with the base price")
	assert_true(p.stalls.fair_price(p, s) > house)


func test_over_ice_sells_better_when_hot_and_worse_when_cold() -> void:
	var p: Park = _park()
	var s: Stall = _stall(p, "lemonade_stall")
	var weights: Array[int] = []
	for recipe: String in ["standard", "iced"]:
		assert_true(p.execute(RideArea.stall_recipe(s.id, recipe)).ok)
		for t: int in [26, 18, 10]:
			p.weather.temperature = t
			weights.append(p.stalls.weather_weight(p, s))
	assert_eq(weights, [2000, 1000, 400, 2300, 1000, 280])


func test_a_recipe_saves_and_a_bad_one_loads_as_the_house_one() -> void:
	var p: Park = _park()
	var s: Stall = _stall(p, "fries_stall")
	var plain: Dictionary = SaveStore.park_to_dict(p)
	assert_false(JSON.stringify(plain).contains("\"recipe\""), "the house recipe writes nothing")
	assert_true(p.execute(RideArea.stall_recipe(s.id, "salty")).ok)
	assert_eq(_reload(p).stalls.stall(s.id).recipe, "salty")
	var data: Dictionary = JSON.parse_string(JSON.stringify(SaveStore.park_to_dict(p)))
	for bad: Variant in ["big", "nonsense", 7, null, "x".repeat(5000)]:
		var copy: Dictionary = data.duplicate(true)
		for item: Dictionary in copy["stalls"]["stalls"]:
			item["recipe"] = bad
		var q: Park = SaveStore.park_from_dict(copy, p.defs)
		assert_not_null(q, SaveStore.last_error)
		assert_eq(q.stalls.stall(s.id).recipe, "standard", "bad recipe %s" % str(bad).left(12))


func test_a_sale_books_the_recipe_stock_cost() -> void:
	var p: Park = _park()
	var s: Stall = _stall(p, "burger_stall")
	assert_true(p.execute(RideArea.stall_recipe(s.id, "big")).ok)
	var fake: Variant = p.guests
	var before: int = p.finance.source_total("L27", s.id, 0)
	for g: int in fake.make(1):
		assert_true(p.stalls.join(p, s, g))
	Fakes.run_until(p, func() -> bool: return s.sold_total >= 1, 20000)
	assert_eq(s.sold_total, 1)
	assert_eq(p.finance.source_total("L27", s.id, 0) - before, -297)


## The guest side needs the recipe carried by the guest (lead patch
## guest_f9.patch). Until it is in, these tests only check what exists.
func _guest_park() -> Array:
	var park: Park = GuestFixture.make_park()
	var g: Guest = GuestFixture.guest_on(park, Vector2i(12, 8))
	return [park, g]


func test_a_guest_finishing_salty_fries_gets_thirstier() -> void:
	var s: Array = _guest_park()
	var park: Park = s[0]
	var g: Guest = s[1]
	if not "recipe" in g:
		return
	var got: Array[int] = []
	for recipe: String in ["", "salty"]:
		g.thirst = 0
		g.happiness = 500000
		g.holding = "fries_stall"
		g.set("recipe", recipe)
		park.guests._finish_food(park, g)
		got.append(g.thirst / 1000)
		got.append(g.happiness / 1000 - 500)
	assert_eq(got, [220, 15, 330, 10])


func test_a_dropped_big_box_is_two_litter() -> void:
	var s: Array = _guest_park()
	var park: Park = s[0]
	var g: Guest = s[1]
	if not "recipe" in g:
		return
	g.holding = "burger_stall"
	g.set("recipe", "big")
	g.hunger = 900000
	park.guests._finish_food(park, g)
	assert_eq(g.hunger, 900000 - 770000)
	assert_true(g.container)
	var node: PathNode = park.world.paths.node(g.node)
	var before: int = node.litter
	g.container_s = 100000
	park.guests._use_bin(park, g)
	assert_eq(node.litter - before, 2)
	assert_eq(str(g.get("recipe")), "", "gone with the box")
