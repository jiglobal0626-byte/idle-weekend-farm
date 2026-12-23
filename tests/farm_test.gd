extends SceneTree

const Clock = preload("res://scripts/farm_clock.gd")
const Crops = preload("res://scripts/crops.gd")
const Farm = preload("res://scripts/farm_state.gd")
const Save = preload("res://scripts/farm_save.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	test_clock()
	test_economy()
	test_save()
	test_growth_pacing()
	test_goals_and_batches()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func test_clock() -> void:
	var clock := Clock.new(100000, 1000)
	expect(clock.offline_elapsed(114000) == 14000, "startup credits real elapsed time")
	expect(clock.offline_elapsed(114000) == 0, "same wall instant cannot be credited twice")
	expect(clock.sample(115000, 2000, 30) == 30000, "development speed accelerates active time")
	expect(clock.sample(125000, 3000, 30) == 39000, "elapsed suspension gap is credited at normal speed")
	expect(clock.sample(112000, 4000, 1) == 1000, "backward wall clock still allows monotonic foreground growth")
	expect(clock.offline_elapsed(125000) == 0, "backward wall clock does not rewind the checkpoint")
	expect(clock.offline_elapsed(127000) == 1000, "offline catch-up resumes beyond the saved checkpoint")

	var state := Farm.new({}, 0)
	expect(state.advance(Clock.PAY_PERIOD_MS - 1, 100) == 0, "salary is withheld until the deadline")
	expect(state.advance(1, 101) == Farm.SALARY, "the exact salary boundary pays once")
	expect(state.advance(2 * Clock.PAY_PERIOD_MS, 500) == 2 * Farm.SALARY, "two missed salaries are batched")
	var reloaded := Farm.new(state.data.duplicate(true), 500)
	expect(reloaded.advance(0, 500) == 0, "reloading cannot pay another salary")
	expect(reloaded.data.cash == Farm.OPENING_CASH + 3 * Farm.SALARY, "balance contains all three salaries")


func test_economy() -> void:
	var state := Farm.new({}, 0)
	expect(state.data.cash == Farm.OPENING_CASH and state.data.plots.size() == 4, "starting balance and four fields")
	expect(not state.rent(), "expansion requires a first sale")
	expect(not state.plant(-1, &"lettuce") and not state.plant(4, &"lettuce"), "reject invalid field indices")
	expect(not state.plant(0, &"lettuce") and not state.buy(&"unknown"), "reject missing seeds and unknown crop")
	var expenses := 0
	var gross := 0
	var fees := 0
	for index in range(Crops.IDS.size()):
		var crop: StringName = Crops.IDS[index]
		var spec: Dictionary = Crops.DATA[crop]
		expect(state.buy(crop), "buy " + str(crop))
		expenses += spec.seed
		expect(state.plant(index, crop), "plant " + str(crop))
		expect(state.data.seeds[crop] == 0 and not state.plant(index, crop), "planting consumes exactly one seed")
		expect(not state.harvest(index), "no premature harvest")
		gross += spec.yield * spec.price
		@warning_ignore("integer_division")
		fees += spec.yield * int((spec.price * 15 + 99) / 100)
	expect(state.data.cash == Farm.OPENING_CASH - expenses, "all seed expenses debited")
	state.advance(Crops.duration_ms(&"lettuce") - 1, 1)
	expect(state.remaining_ms(0) == 1 and not state.harvest(0), "harvest boundary is exact")
	state.advance(1, 2)
	expect(state.harvest(0) and not state.harvest(0), "a ready field harvests once")
	expect(state.data.produce[&"lettuce"] == 4 and not state.harvest(1), "each crop has its own duration")
	state.advance(Crops.duration_ms(&"scallion") - Crops.duration_ms(&"lettuce"), 3)
	for index in range(1, Crops.IDS.size()):
		expect(state.harvest(index) and not state.harvest(index), "other crops mature and harvest once")
	expect(state.quote() == Vector2i(gross, fees), "gross and per-item manager fees match")
	var lettuce := state.quote(&"lettuce")
	expect(state.sell(&"lettuce") and not state.sell(&"lettuce"), "sell one variety exactly once")
	expect(state.quote() == Vector2i(gross, fees) - lettuce, "single-crop sale keeps other crops")
	expect(state.sell() and not state.sell(), "bulk sell exactly once")
	expect(state.data.net_sales == gross - fees, "record only net sale revenue")
	expect(state.data.cash == Farm.OPENING_CASH - expenses + gross - fees, "reconcile ending balance")
	var cash_before: int = state.data.cash
	expect(state.rent() and state.data.plots.size() == 5 and state.data.cash == cash_before - 6500, "rent a working fifth plot once")
	expect(state.buy(&"potato") and state.plant(4, &"potato"), "rented plot accepts seeds")
	state.data.cash = 0
	expect(not state.rent() and not state.buy(&"lettuce"), "insufficient balance cannot purchase")
	state.data.cash = 100000
	for index in range(3):
		expect(state.rent(), "reach the expansion cap")
	expect(not state.rent() and state.data.plots.size() == 8, "never exceed the eight-field cap")


func test_save() -> void:
	var path := "user://test-%d-%d" % [Clock.unix_ms(), Time.get_ticks_usec()]
	expect(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path)) == OK, "create isolated test storage")
	var save := Save.new(path)
	var state := Farm.new({}, 1000)
	expect(save.read().is_empty() and not save.blocked, "fresh profile starts empty")
	var legacy := state.data.duplicate(true)
	for field in Farm.BUSINESS_DEFAULTS:
		legacy.erase(field)
	write_fixture(path.path_join("farm-1.save"), {"version": 1, "revision": 1, "state": legacy})
	state = Farm.new(save.read(), 1000)
	expect(state.data.cash == Farm.OPENING_CASH and state.data.debt == 0 and not state.data.land_owned, "version one save restores the farm with fresh business defaults")
	expect(save.write(state.data), "write a migrated slot")
	expect(DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join("farm-1.save"))) == OK, "continue the save suite with a single migrated generation")
	expect(state.buy(&"lettuce") and state.plant(0, &"lettuce"), "prepare a persisted planting")
	state.advance(Crops.duration_ms(&"lettuce"), 2000)
	expect(save.write(state.data), "write a second generation")
	write_fixture(path.path_join("farm-0.save.tmp"), {"incomplete": true})
	var loader := Save.new(path)
	state = Farm.new(loader.read(), 2000)
	expect(state.data.plots[0].crop == &"lettuce" and state.data.seeds[&"lettuce"] == 0, "latest snapshot restores plots and seeds")
	expect(state.remaining_ms(0) == 0 and state.harvest(0), "ready crop restores as harvestable")
	expect(loader.write(state.data), "replace a slot atomically after harvest")
	expect(state.sell() and loader.write(state.data), "persist a sale before relaunch")
	var reloaded := Save.new(path)
	state = Farm.new(reloaded.read(), 2000)
	expect(not state.harvest(0) and not state.sell(), "restart after settlement cannot repeat harvest or sale")
	expect(state.data.cash == Farm.OPENING_CASH - 800 + 1460 and state.data.net_sales == 1460, "persist exact sale net and wallet")

	write_fixture(path.path_join("farm-1.save"), {"version": 1, "revision": 99, "state": {}})
	var recovery := Save.new(path)
	expect(not recovery.read().is_empty() and recovery.recovered and not recovery.blocked, "fall back to the intact generation")
	write_fixture(path.path_join("farm-1.save"), {"version": 6})
	var future := Save.new(path)
	future.read()
	expect(future.blocked and not future.write(state.data), "never downgrade a future save")
	write_fixture(path.path_join("farm-1.save"), {"invalid": true})
	write_fixture(path.path_join("farm-0.save"), {"invalid": true})
	var broken := Save.new(path)
	expect(broken.read().is_empty() and broken.blocked, "protect both invalid slots from overwrite")
	expect(not Save.new(path.path_join("missing")).write(state.data), "failed write is reported")
	for file in ["farm-0.save", "farm-1.save", "farm-0.save.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func write_fixture(path: String, value: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_var(value, false)
	file.close()


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL " + message)

func test_growth_pacing() -> void:
	var state := Farm.new({}, 1000)
	expect(state.next_growth_ms(&"lettuce") == 15000 and state.next_growth_ms(&"scallion") == 45000, "every starter crop grows in under a minute")
	for crop in [&"lettuce", &"lettuce"]:
		state.buy(crop)
	state.plant(0, &"lettuce")
	state.data.net_sales = 5000
	state.plant(1, &"lettuce")
	expect(state.remaining_ms(0) == 15000 and state.remaining_ms(1) == 45000, "sales milestone changes new sowings only")
	var restored := Farm.new(state.data.duplicate(true), 1000)
	expect(restored.remaining_ms(0) == 15000, "an existing schedule survives reload")
	var legacy := state.data.duplicate(true)
	legacy.plots[0].erase("growth_ms")
	expect(Farm.is_valid(legacy) and Farm.new(legacy, 1000).remaining_ms(0) == 45000, "older planted crops use the new timing on load")
	state.data.net_sales = 20000
	expect(state.next_growth_ms(&"lettuce") == 120000, "the middle stage lengthens sowing gradually")
	state.data.net_sales = 60000
	expect(state.next_growth_ms(&"scallion") == 1200000, "the later stage caps the longest crop at twenty minutes")


func test_goals_and_batches() -> void:
	var state := Farm.new({}, 1000)
	expect(not state.claim_goal(), "unearned goal cannot pay")
	state.buy(&"lettuce")
	expect(state.claim_goal() and state.data.cash == 23700, "first goal pays once")
	expect(not state.claim_goal(), "next goal requires sowing")
	expect(state.sow_all(&"lettuce", 0, 4) and state.data.sown == 4 and state.data.cash == 21300, "batch uses stock then buys only missing seeds")
	expect(not state.sow_all(&"lettuce", 0, 4) and not state.sow_all(&"invalid", 0, 4), "full fields and unknown crops cannot charge")
	expect(state.claim_goal(), "four planted fields complete second goal")
	expect(not state.harvest_all(0, 4), "batch cannot harvest early")
	state.advance(15000, 16000)
	expect(state.harvest_all(0, 4) and state.data.harvested == 16, "batch yields exactly sixteen lettuce")
	expect(not state.harvest_all(0, 4) and state.data.harvested == 16, "repeated harvest cannot duplicate progress")
	expect(state.claim_goal(), "harvest goal becomes payable")
	state.sell()
	expect(state.claim_goal() and not state.claim_goal(), "sales goal pays once then waits for expansion")
	expect(state.rent() and state.claim_goal(), "expansion goal is reachable")
	state.borrow()
	expect(state.buy_land() and state.claim_goal(), "land goal supports first farm investment")
	expect(state.hire() and state.claim_goal() and not state.claim_goal(), "final goal pays only once")
	var restored := Farm.new(state.data.duplicate(true), 16000)
	expect(Farm.is_valid(restored.data) and restored.data.goal_step == Farm.GOALS.size() and not restored.claim_goal(), "completed goals survive reload without another payout")
	var legacy := state.data.duplicate(true)
	for field in Farm.PROGRESS_DEFAULTS:
		legacy.erase(field)
	expect(Farm.is_valid(legacy) and Farm.new(legacy, 16000).data.goal_step == 0, "legacy profiles gain optional progress defaults")
	state.data.cash = 900
	expect(state.sow_all(&"lettuce", 0, 5) and state.data.cash == 100, "batch stops at affordability without debt")
	var snapshot := state.data.duplicate(true)
	expect(not state.sow_all(&"lettuce", -1, 5) and not state.harvest_all(0, 99) and state.data == snapshot, "invalid batch ranges preserve state")
