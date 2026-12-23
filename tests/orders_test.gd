extends SceneTree

const Farm = preload("res://scripts/farm_state.gd")
const Orders = preload("res://scripts/farm_orders.gd")
const Save = preload("res://scripts/farm_save.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	var state := Farm.new({}, 1000)
	expect(not state.accept_order(0), "first sale unlocks orders")
	state.data.net_sales = 1
	expect(not state.accept_order(-1) and not state.accept_order(4), "invalid offers preserve state")
	expect(not state.accept_order(2), "premium offer requires quality investment")
	expect(state.accept_order(0) and not state.accept_order(1), "one active order at a time")
	expect(not state.deliver_order(), "missing stock cannot deliver")
	stock(state, &"lettuce", 8, 1, 0)
	var before: int = state.data.cash
	expect(state.order_ready() and state.order_reward() == 3650, "standard order pays net price plus 25 percent")
	expect(state.deliver_order() and state.data.cash == before + 3650 and state.data.produce[&"lettuce"] == 0, "delivery consumes stock and pays together")
	expect(not state.deliver_order() and state.data.orders_done == 1, "repeated delivery cannot duplicate payment")
	expect(Farm.is_valid(state.data), "delivery keeps inventory totals valid")
	state.accept_order(0)
	stock(state, &"lettuce", 8, 2, 0)
	expect(state.order_bonus() and state.order_reward() == 4380, "premium fresh inventory earns extra twenty percent")
	state.deliver_order()
	var restored := Farm.new(state.data.duplicate(true), 1000)
	expect(restored.data.orders_done == 2 and not restored.deliver_order(), "settled order stays settled after reload")
	state.accept_order(0)
	var deadline: int = state.data.order.due_ms
	state.advance(deadline - state.data.farm_ms, deadline + 1000)
	expect(state.data.order.is_empty() and state.data.orders_failed == 1, "offline catch-up expires at the exact deadline")
	state.advance(0, deadline + 1000)
	expect(state.data.orders_failed == 1, "expired contract is counted once")
	state.accept_order(0)
	expect(state.cancel_order() and not state.cancel_order(), "abandoning has no repeated effect")
	state.data.cash = 100000
	state.buy(&"cabbage")
	state.plant(0, &"cabbage")
	expect(state.improve_quality() and not state.improve_quality(), "quality investment charges once")
	state.buy(&"cabbage")
	state.plant(1, &"cabbage")
	expect(state.data.plots[0].quality == 1 and state.data.plots[1].quality == 2, "quality is fixed when planted")
	state.advance(120000, 1000000)
	state.harvest_all(0, 4)
	state.accept_order(2)
	expect(not state.order_ready() and state.eligible(&"cabbage", 2, 80) == 5, "ordinary stock cannot satisfy premium quality")
	state.cancel_order()
	state = Farm.new({}, 1000)
	state.data.net_sales = 1
	state.data.cash = 100000
	stock(state, &"lettuce", 8, 2, 0)
	state.advance(30 * 60000, 2000000)
	var fresh_before := Orders.freshness(state.data.batches[&"lettuce"][0], state.data.farm_ms, -1)
	expect(state.buy_cooling() and not state.buy_cooling(), "cold storage charges once")
	expect(Orders.freshness(state.data.batches[&"lettuce"][0], state.data.farm_ms, state.data.cooling_since) == fresh_before, "buying cooling never restores freshness")
	state.advance(30 * 60000, 4000000)
	expect(Orders.freshness(state.data.batches[&"lettuce"][0], state.data.farm_ms, state.data.cooling_since) == 25, "cooling halves subsequent freshness decay offline")
	state.accept_order(0)
	expect(not state.order_ready() and not state.deliver_order(), "stale premium produce cannot be delivered")
	expect(state.sell() and state.data.batches[&"lettuce"].is_empty(), "ordinary market remains available and clears matching lots")
	state.cancel_order()
	stock(state, &"lettuce", 3, 1, 0)
	state.data.batches[&"lettuce"].append({"quantity": 10, "quality": 2, "harvest_ms": state.data.farm_ms})
	state.data.produce[&"lettuce"] += 10
	state.accept_order(0)
	state.deliver_order()
	expect(state.data.produce[&"lettuce"] == 5 and state.data.batches[&"lettuce"][0].quantity == 3, "delivery preserves stale lots and excess inventory")
	expect(Farm.is_valid(state.data), "mixed lot consumption preserves totals")
	state.data.net_sales = 60000
	expect(state.order_duration(3) >= state.next_growth_ms(&"scallion") * 2 + 60000, "late-game deadlines allow time for two harvests")
	var damaged: Dictionary = state.data.duplicate(true)
	damaged.batches[&"lettuce"][0].quantity += 1
	expect(not Farm.is_valid(damaged), "corrupted inventory total is rejected")
	damaged = state.data.duplicate(true)
	damaged.order = {"index": 99, "due_ms": 1000}
	expect(not Farm.is_valid(damaged), "invalid saved contract cannot load")
	test_employee()
	test_legacy_save()
	print("%d order checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func stock(state: RefCounted, crop: StringName, amount: int, quality: int, when: int) -> void:
	state.data.produce[crop] = amount
	state.data.batches[crop] = [{"quantity": amount, "quality": quality, "harvest_ms": when}]


func test_employee() -> void:
	var state := Farm.new({}, 1000)
	state.data.land_owned = true
	state.data.employee = true
	state.data.plots.append({})
	state.data.plots.append({})
	state.buy(&"lettuce")
	state.plant(4, &"lettuce")
	state.advance(Orders.SHELF_MS * 2, Orders.SHELF_MS * 2 + 1000)
	var lot: Dictionary = state.data.batches[&"lettuce"][0]
	expect(lot.harvest_ms == 15000 and Orders.freshness(lot, state.data.farm_ms, -1) == 0, "offline worker harvest uses ripening time, not login time")
	expect(Farm.is_valid(state.data), "offline employee stock remains valid")


func test_legacy_save() -> void:
	var state := Farm.new({}, 1000)
	stock(state, &"lettuce", 4, 1, 0)
	var legacy: Dictionary = state.data.duplicate(true)
	for key in ["batches", "order", "quality_upgrade", "cooling_since", "orders_done", "orders_failed"]:
		legacy.erase(key)
	var path := "user://orders-test-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	var file := FileAccess.open(path.path_join("farm-0.save"), FileAccess.WRITE)
	file.store_var({"version": 4, "revision": 1, "state": legacy}, false)
	file.close()
	var storage := Save.new(path)
	var loaded := Farm.new(storage.read(), 1000)
	expect(loaded.data.produce[&"lettuce"] == 4 and loaded.data.batches[&"lettuce"][0].quality == 1, "v4 stock migrates without loss at ordinary quality")
	loaded.data.net_sales = 1
	loaded.accept_order(0)
	expect(storage.write(loaded.data), "active contract and inventory save in one snapshot")
	var restored := Farm.new(Save.new(path).read(), 1000)
	expect(restored.data.order == loaded.data.order and Farm.is_valid(restored.data), "contract deadline and batches survive reload")
	for filename in ["farm-0.save", "farm-1.save"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(filename)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL " + message)
