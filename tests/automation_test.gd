extends SceneTree

const Farm = preload("res://scripts/farm_state.gd")
const Auto = preload("res://scripts/farm_automation.gd")
const Save = preload("res://scripts/farm_save.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	test_staff()
	test_shipping()
	test_offline()
	test_save()
	print("%d automation checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func owned(cash := 1000000) -> RefCounted:
	var state := Farm.new({}, 1000)
	state.data.cash = cash
	state.data.net_sales = 1
	state.data.land_owned = true
	state.data.employee = true
	state.data.plots.append({})
	state.data.plots.append({})
	return state


func stock(state: RefCounted, crop: StringName, quantity: int, quality := 1, when := 0) -> void:
	state.data.produce[crop] = quantity
	state.data.batches[crop] = [{"quantity": quantity, "quality": quality, "harvest_ms": when}]


func test_staff() -> void:
	var state := Farm.new({}, 1000)
	expect(not state.set_auto_crop(&"lettuce"), "employee required for automatic sowing")
	expect(not state.toggle_auto_sell() and not state.toggle_auto_ship(), "packing facility gates automation switches")
	state = owned()
	expect(not state.set_auto_crop(&"invalid") and state.set_auto_crop(&"lettuce"), "only known crop plans are accepted")
	state.advance(60000, 61000)
	expect(state.data.produce[&"lettuce"] == 32 and state.data.harvested == 32, "offline employee harvests four consecutive cycles")
	expect(state.data.cash == 991200 and state.data.automation_spent == 8800 and state.data.labor_spent == 800, "every automatic sowing accounts for seeds and labor")
	expect(state.data.plots[0].is_empty() and not state.data.plots[4].is_empty(), "automatic sowing operates owned fields only")
	expect(Farm.is_valid(state.data), "automation preserves valid inventory and salary accounting")
	state.set_auto_crop(&"")
	var spent: int = state.data.automation_spent
	state.advance(60000, 121000)
	expect(state.data.automation_spent == spent and state.data.plots[4].is_empty(), "disabling the plan completes current crops without replanting")
	state = owned(10879)
	state.set_auto_crop(&"lettuce")
	state.advance(0, 1000)
	expect(state.data.cash == 10879 and state.data.sown == 0, "insufficient funds preserve ten thousand reserve")
	state.data.cash = 10880
	state.advance(0, 1000)
	expect(state.data.cash == 10000 and state.data.sown == 1, "exact affordability plants one field without debt")
	state = owned(10160)
	state.data.seeds[&"lettuce"] = 2
	state.set_auto_crop(&"lettuce")
	state.advance(0, 1000)
	expect(state.data.cash == 10000 and state.data.sown == 2 and state.data.automation_spent == 160, "existing seeds are used before buying replacements")
	state = owned(40000)
	expect(state.buy_packhouse() and not state.buy_packhouse() and state.data.cash == 22000, "packing facility costs are charged once")
	state.toggle_auto_sell()
	stock(state, &"lettuce", 8)
	state.accept_order(0)
	state.advance(0, 1000)
	expect(state.data.produce[&"lettuce"] == 8, "automatic market holds inventory while a contract is active")
	state.cancel_order()
	state.advance(0, 1000)
	expect(state.data.produce[&"lettuce"] == 0 and state.data.cash == 24920, "automatic market sells once after contract release")


func test_shipping() -> void:
	var state := owned()
	stock(state, &"lettuce", 16, 2)
	state.accept_order(0)
	var cash: int = state.data.cash
	expect(state.send_order() and not state.send_order(), "dispatch reserves one shipment only")
	expect(state.data.cash == cash and state.data.orders_done == 0 and state.data.produce[&"lettuce"] == 8, "dispatch consumes only required stock and does not pay early")
	expect(Farm.is_valid(state.data), "pending shipment is a valid saved state")
	state.accept_order(0)
	expect(not state.send_order(), "second contract waits for the occupied vehicle")
	state.advance(19999, 20999)
	expect(state.data.cash == cash and state.data.orders_done == 0, "arrival is not settled one millisecond early")
	state.advance(1, 21000)
	expect(state.data.cash == cash + 4230 and state.data.orders_done == 1 and state.data.shipping_fees == 150, "arrival pays premium reward less transport fee")
	state.advance(0, 21000)
	expect(state.data.cash == cash + 4230 and state.data.orders_done == 1, "repeated arrival sample cannot duplicate income")
	state.data.packhouse = true
	state.data.auto_ship = true
	state.advance(0, 21000)
	expect(not state.data.shipment.is_empty() and state.data.produce[&"lettuce"] == 0, "automatic delivery dispatches waiting contract after vehicle returns")
	state.advance(20000, 41000)
	expect(state.data.orders_done == 2 and state.data.shipping_fees == 300, "automatic dispatch and subsequent arrival settle separately")
	state = owned()
	stock(state, &"lettuce", 8)
	state.accept_order(0)
	state.data.order.due_ms = Auto.SHIPPING_MS
	expect(not state.send_order() and state.data.produce[&"lettuce"] == 8, "delivery must arrive strictly before deadline")
	state.data.order.due_ms += 1
	expect(state.send_order(), "arrival one millisecond before deadline is allowed")
	state = owned()
	state.advance(1110000, 1111000)
	stock(state, &"lettuce", 8, 1, 0)
	state.accept_order(0)
	expect(state.order_ready() and not state.can_send_order(), "dispatch rejects inventory that will cross freshness threshold in transit")
	state = owned()
	stock(state, &"lettuce", 8)
	state.accept_order(0)
	state.send_order()
	var invalid: Dictionary = state.data.duplicate(true)
	invalid.shipment.reward = 99999999
	expect(not Farm.is_valid(invalid), "corrupt shipment payout is rejected")


func test_offline() -> void:
	var whole := owned()
	whole.data.packhouse = true
	whole.data.auto_sell = true
	whole.data.auto_ship = true
	whole.set_auto_crop(&"lettuce")
	whole.accept_order(0)
	var split := Farm.new(whole.data.duplicate(true), 1000)
	whole.advance(300000, 301000)
	for index in range(300):
		split.advance(1000, 2000 + index * 1000)
	expect(whole.data == split.data, "five-minute offline catch-up matches foreground updates exactly")
	expect(whole.data.orders_done == 1 and whole.data.net_sales > 1 and whole.data.harvested > 16, "offline chain grows, ships and sells across multiple cycles")
	var snapshot: Dictionary = whole.data.duplicate(true)
	whole.advance(0, 301000)
	expect(whole.data == snapshot, "repeated checkpoint cannot rerun completed automatic cycles")
	var long_absence := owned()
	long_absence.data.packhouse = true
	long_absence.data.auto_sell = true
	long_absence.set_auto_crop(&"lettuce")
	var limited := Farm.new(long_absence.data.duplicate(true), 1000)
	long_absence.advance(24 * 3600000, 24 * 3600000 + 1000)
	limited.advance(Auto.CATCHUP_MS, Auto.CATCHUP_MS + 1000)
	expect(long_absence.data.sown == limited.data.sown, "unattended repeated planting stops after eight-hour work window")
	expect(long_absence.data.farm_ms == 24 * 3600000 and Farm.is_valid(long_absence.data), "long absence still advances full calendar and salary")


func test_save() -> void:
	var state := owned()
	stock(state, &"lettuce", 8)
	state.accept_order(0)
	state.send_order()
	var path := "user://automation-test-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	expect(Save.new(path).write(state.data), "reserved shipment saves with inventory in one snapshot")
	var restored := Farm.new(Save.new(path).read(), 1000)
	expect(restored.data.shipment == state.data.shipment, "reload preserves dispatch arrival and payout")
	restored.advance(20000, 21000)
	var cash: int = restored.data.cash
	Save.new(path).write(restored.data)
	restored = Farm.new(Save.new(path).read(), 21000)
	restored.advance(0, 21000)
	expect(restored.data.cash == cash and restored.data.orders_done == 1, "saved arrival never pays again on reopening")
	var legacy: Dictionary = state.data.duplicate(true)
	for key in Auto.DEFAULTS:
		legacy.erase(key)
	legacy.erase("shipment")
	var migrated := Farm.new(legacy, 1000)
	expect(Farm.is_valid(migrated.data) and migrated.data.auto_crop == &"" and not migrated.data.auto_sell, "v5 profiles migrate with automation disabled")
	for filename in ["farm-0.save", "farm-1.save"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(filename)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL " + message)
