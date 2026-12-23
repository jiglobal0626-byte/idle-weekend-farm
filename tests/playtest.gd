extends SceneTree

const Scene = preload("res://scenes/farm.tscn")
const Clock = preload("res://scripts/farm_clock.gd")
const Save = preload("res://scripts/farm_save.gd")
const Farm = preload("res://scripts/farm_state.gd")

class RefusingSave:
	extends RefCounted
	var blocked := false
	func write(_state: Dictionary) -> bool:
		return false

var checks := 0
var failures := 0
var test_path: String


func _initialize() -> void:
	test_path = "user://playtest-%d-%d" % [Clock.unix_ms(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_path))
	_play.call_deferred()


func _play() -> void:
	var screen = _open()
	expect(screen.dev and screen.farm_map.plot_buttons.size() == 4, "opening map has four fields and enabled development controls")
	screen.farm_map.plot_buttons[1].pressed.emit()
	expect(screen.selected_plot == 1 and screen.plot_title.text.begins_with("2번"), "tapping a field selects it and updates the action panel")
	screen.farm_map.plot_buttons[0].pressed.emit()
	screen.plot_action.pressed.emit()
	expect(screen.page == 1, "seedless field opens seed shop")
	screen.crop_views[&"lettuce"].action.pressed.emit()
	expect(screen.farm.data.cash == 23200, "shop button purchases seeds and updates the wallet")
	screen.tabs[0].pressed.emit()
	screen.plot_action.pressed.emit()
	expect(screen.plot_action.disabled, "growing field blocks early harvesting")
	expect(screen.farm_map.plots[0].crop == &"lettuce", "the map reflects the crop planted in that field")
	var start_position: Vector2 = screen.farm_map.worker_pos
	var visited := false
	for step in range(80):
		screen.farm_map.advance_worker(0.05)
		if screen.farm_map.watering:
			visited = screen.farm_map.worker_plot == 0
			break
	expect(visited and screen.farm_map.worker_pos.distance_to(start_position) > 20.0, "manager walks to the growing field and waters it")
	for step in range(40):
		screen.farm_map.advance_worker(0.05)
	expect(screen.farm_map.worker_plot == 1 and not screen.farm_map.watering, "after watering, the manager resumes patrolling the next field")
	expect(screen.farm.data.cash == 23200 and screen.farm.data.produce[&"lettuce"] == 0, "animation does not create a transaction or harvest automatically")
	_close(screen)

	var storage := Save.new(test_path)
	var saved := storage.read()
	saved.wall_ms -= 2 * Clock.PAY_PERIOD_MS + 1000
	expect(storage.write(saved), "simulate seven hours of elapsed wall time in a closed profile")
	screen = _open()
	expect(screen.wallet.text == "47,200원" and not screen.plot_action.disabled, "reopening applies offline growth and two salaries")
	screen.plot_action.pressed.emit()
	expect(screen.farm.data.produce[&"lettuce"] == 4, "harvest button moves four lettuce into inventory")
	screen.tabs[2].pressed.emit()
	expect(screen.sale_button.text.contains("1,460원"), "market shows the net price after the maintenance fee")
	screen.sale_button.pressed.emit()
	screen.sale_button.pressed.emit()
	expect(screen.wallet.text == "48,660원" and screen.sale_button.disabled, "repeated sale signal cannot duplicate settlement")
	screen.tabs[0].pressed.emit()
	screen.rent_button.pressed.emit()
	await process_frame
	expect(screen.farm_map.plot_buttons.size() == 5 and screen.wallet.text == "42,160원", "first extra rental appears on the map and charges only its fee")
	expect(screen.selected_plot == 4, "the newly rented field becomes the selected field")
	var speed_button := _find_button(screen, "×120")
	expect(speed_button != null, "development speed control is visible")
	if speed_button != null:
		speed_button.pressed.emit()
	expect(screen.speed == 120, "speed command applies to the running scene")
	screen._notification(Control.NOTIFICATION_APPLICATION_PAUSED)
	expect(screen.paused, "backgrounding pauses foreground updates")
	var paused_at: int = screen.farm.data.farm_ms
	screen.clock.last_tick_ms -= 1000
	screen._notification(Control.NOTIFICATION_APPLICATION_RESUMED)
	var resumed_at: int = screen.farm.data.farm_ms
	expect(not screen.paused and resumed_at - paused_at >= 1000 and resumed_at - paused_at < 3000, "background interval uses real time despite development acceleration")
	screen._notification(Control.NOTIFICATION_APPLICATION_RESUMED)
	expect(screen.farm.data.farm_ms == resumed_at, "duplicate resume cannot settle background time twice")
	var resumed_save := Save.new(test_path).read()
	expect(resumed_save.farm_ms == resumed_at, "resume checkpoint persists before the next frame")
	var day_button := _find_button(screen, "+1일")
	expect(day_button != null, "development day jump is visible")
	if day_button != null:
		var before: int = screen.farm.data.farm_ms
		day_button.pressed.emit()
		expect(screen.farm.data.farm_ms == before + Clock.DAY_MS, "day jump advances the farm clock by one day")
	_close(screen)
	screen = _open()
	expect(screen.wallet.text == "42,160원" and screen.farm_map.plot_buttons.size() == 5, "wallet and fifth field persist without repeating salary")
	expect(screen.speed == 1, "acceleration must be selected again after restarting")
	screen.tabs[3].pressed.emit()
	screen.loan_button.pressed.emit()
	expect(screen.farm.data.cash == 72160 and screen.farm.data.debt == 33000, "one loan credits principal and records the total due")
	screen.loan_button.pressed.emit()
	expect(screen.farm.data.cash == 72160, "a replayed loan does not credit another principal")
	screen.land_button.pressed.emit()
	expect(screen.owned_view and screen.farm_map.plots.size() == 2 and screen.farm.rented_count() == 5, "purchase opens two independent fields and preserves rentals")
	screen.tabs[3].pressed.emit()
	screen.hire_button.pressed.emit()
	screen.repay_button.pressed.emit()
	expect(screen.farm.data.employee and screen.farm.data.debt == 28000 and screen.farm.data.cash == 10660, "hiring and repayment debit the wallet")
	screen.tabs[1].pressed.emit()
	screen.crop_views[&"lettuce"].action.pressed.emit()
	screen.tabs[0].pressed.emit()
	screen.plot_action.pressed.emit()
	expect(screen.farm.data.plots[5].crop == &"lettuce", "rented and owned maps address different fields")
	_close(screen)
	storage = Save.new(test_path)
	saved = storage.read()
	saved.wall_ms -= 9 * 60 * 1000
	expect(storage.write(saved), "prepare an offline employee shift")
	screen = _open()
	expect(screen.farm.data.produce[&"lettuce"] == 4 and screen.farm.data.plots[5].is_empty(), "employee harvests independently owned crop offline")
	_close(screen)
	screen = _open()
	expect(screen.farm.data.produce[&"lettuce"] == 4 and screen.farm.data.debt == 28000, "reopening does not duplicate auto-harvest or repeat payments")
	screen.farm.data.goal_step = 0
	screen.farm.data.sown = 0
	screen.farm.data.harvested = 0
	screen._refresh()
	var before_goal: int = screen.farm.data.cash
	screen.goal_button.pressed.emit()
	expect(screen.farm.data.goal_step == 1 and screen.farm.data.cash == before_goal + 500, "goal button pays reward through persistent transaction")
	screen.goal_button.pressed.emit()
	expect(screen.farm.data.cash == before_goal + 500, "repeated goal click cannot duplicate reward")
	screen.owned_view = false
	screen._open_page(0)
	screen.batch_plant.pressed.emit()
	expect(screen.farm.data.sown > 0, "batch sow button plants affordable visible fields")
	screen.farm.advance(1200000, screen.clock.wall_ms)
	screen._refresh()
	screen.batch_harvest.pressed.emit()
	expect(screen.farm.data.harvested > 0, "batch harvest button updates stock and goal progress")
	screen._open_page(4)
	screen.offer_views[0].button.pressed.emit()
	expect(screen.farm.data.order.get("index", -1) == 0 and not screen.delivery_button.disabled, "offer button accepts the chosen ready contract")
	var reward: int = screen.farm.order_reward(screen.farm.data.farm_ms + 20000) - 150
	var cash: int = screen.farm.data.cash
	var inventory: Dictionary = screen.farm.data.produce.duplicate(true)
	var delivery_storage = screen.saves
	screen.saves = RefusingSave.new()
	screen.delivery_button.pressed.emit()
	expect(screen.farm.data.cash == cash and screen.farm.data.produce == inventory and screen.farm.data.shipment.is_empty() and not screen.farm.data.order.is_empty(), "failed delivery save rolls back stock, cash and contract")
	screen.saves = delivery_storage
	screen.delivery_button.pressed.emit()
	screen.delivery_button.pressed.emit()
	expect(screen.farm.data.orders_done == 0 and screen.farm.data.cash == cash and not screen.farm.data.shipment.is_empty(), "dispatch reserves stock without paying before arrival")
	screen.farm.advance(20000, screen.clock.wall_ms)
	screen.farm.advance(0, screen.clock.wall_ms)
	expect(screen.farm.data.orders_done == 1 and screen.farm.data.cash == cash + reward, "arrival pays once including delivery fee")
	screen.offer_views[1].button.pressed.emit()
	expect(screen.farm.data.order.get("index", -1) == 1, "each offer button captures its own contract index")
	screen.cancel_button.pressed.emit()
	expect(screen.farm.data.order.is_empty() and screen.farm.data.orders_failed == 1, "cancel button releases active order")
	_close(screen)
	screen = _open()
	expect(screen.farm.data.orders_done == 1 and screen.farm.data.order.is_empty(), "completed delivery persists across scene reload")
	screen.farm.data.cash = 100000
	screen._open_page(3)
	screen.packhouse_button.pressed.emit()
	expect(screen.farm.data.packhouse and screen.farm.data.cash == 82000, "management button installs packing facility once")
	screen.auto_sell_button.pressed.emit()
	screen.auto_ship_button.pressed.emit()
	screen.auto_crop_picker.item_selected.emit(1)
	expect(screen.farm.data.auto_sell and screen.farm.data.auto_ship and screen.farm.data.auto_crop == &"lettuce", "management controls enable employee crop plan and sales/shipping switches")
	_close(screen)
	screen = _open()
	screen._open_page(3)
	expect(screen.auto_crop_picker.selected == 1 and screen.farm.data.auto_sell and screen.farm.data.auto_ship, "saved automation switches and crop plan restore in the interface")
	_close(screen)
	for file in ["farm-0.save", "farm-1.save"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	print("%d playthrough checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _open() -> Control:
	var screen = Scene.instantiate()
	screen.saves = Save.new(test_path)
	root.add_child(screen)
	return screen


func _close(screen: Control) -> void:
	root.remove_child(screen)
	screen.queue_free()


func _find_button(screen: Control, caption: String) -> Button:
	for button in screen.find_children("*", "Button", true, false):
		if button.text == caption:
			return button
	return null


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL " + message)
