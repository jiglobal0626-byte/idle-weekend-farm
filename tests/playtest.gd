extends SceneTree

const Scene = preload("res://scenes/farm.tscn")
const Clock = preload("res://scripts/farm_clock.gd")
const Save = preload("res://scripts/farm_save.gd")
const Farm = preload("res://scripts/farm_state.gd")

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
