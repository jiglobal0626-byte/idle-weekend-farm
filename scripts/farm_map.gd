extends Control

signal plot_selected(index: int)

const Worker = preload("res://scripts/farm_worker.gd")
const Crops = preload("res://scripts/crops.gd")
const MAP_SIZE := Vector2(400, 406)
const PATH_X := 200.0
const START := Vector2(PATH_X, 111)
const GRASS := Color("#a5be79")
const TRAIL := Color("#ead4a5")
const INK := Color("#3a4930")

var plot_buttons: Array[Button] = []
var plots: Array[Dictionary] = []
var selected_plot := 0
var worker := Worker.new()
var worker_pos := START
var worker_plot := -1
var watering := false

var _waypoints: Array[Vector2] = []
var _next_visit := 0
var _stop_time := 0.0


func _ready() -> void:
	add_child(worker)
	worker.z_index = 1
	resized.connect(_layout)
	_layout()


func set_plots(values: Array[Dictionary], selected: int) -> void:
	var count_changed := plots.size() != values.size()
	if plots == values and selected_plot == selected:
		return
	var planted := -1
	for index in range(values.size()):
		var was_empty: bool = index >= plots.size() or plots[index].crop == &""
		if was_empty and values[index].crop != &"" and values[index].progress < 1.0:
			planted = index
			break
	plots = values
	selected_plot = selected
	if count_changed:
		_create_plot_buttons()
	if count_changed or planted >= 0:
		worker_plot = -1
		_waypoints.clear()
		_stop_time = 0.0
	if planted >= 0:
		_next_visit = planted
	for index in range(plot_buttons.size()):
		var plot := plots[index]
		var description := "빈 밭" if plot.crop == &"" else Crops.DATA[plot.crop].name as String
		if plot.crop != &"" and plot.progress >= 1.0:
			description += " · 수확 가능"
		plot_buttons[index].tooltip_text = "%d번 밭 · %s" % [index + 1, description]
	queue_redraw()


func _process(delta: float) -> void:
	advance_worker(delta)


func advance_worker(delta: float) -> void:
	if plots.is_empty():
		return
	if _stop_time > 0.0:
		_stop_time = maxf(0.0, _stop_time - delta)
	if _waypoints.is_empty() and is_zero_approx(_stop_time):
		_plan_visit()
	var direction := 0.0
	var moving := not _waypoints.is_empty()
	if moving:
		var target := _waypoints[0]
		direction = target.x - worker_pos.x
		worker_pos = worker_pos.move_toward(target, 79.0 * delta)
		if worker_pos.is_equal_approx(target):
			_waypoints.pop_front()
			if _waypoints.is_empty():
				_stop_time = 1.25
	watering = not moving and worker_plot >= 0 and plots[worker_plot].crop != &"" \
		and plots[worker_plot].progress < 1.0
	worker.position = worker_pos * (size / MAP_SIZE)
	var facing := direction
	if watering:
		facing = -1.0 if worker_plot % 2 == 0 else 1.0
	worker.show_activity(delta, moving, watering, facing)


func _plan_visit() -> void:
	worker_plot = _next_visit % plots.size()
	_next_visit = (worker_plot + 1) % plots.size()
	var field := _plot_rect(worker_plot)
	var visit_y := field.get_center().y + 10.0
	var visit_x := 183.0 if worker_plot % 2 == 0 else 217.0
	_waypoints.assign([Vector2(PATH_X, worker_pos.y), Vector2(PATH_X, visit_y), Vector2(visit_x, visit_y)])


func _create_plot_buttons() -> void:
	for button in plot_buttons:
		remove_child(button)
		button.queue_free()
	plot_buttons.clear()
	for index in range(plots.size()):
		var button := Button.new()
		button.flat = true
		button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		var outline := StyleBoxFlat.new()
		outline.bg_color = Color.TRANSPARENT
		outline.border_color = Color("#fff5ce")
		outline.set_border_width_all(3)
		outline.set_corner_radius_all(8)
		button.add_theme_stylebox_override("focus", outline)
		button.pressed.connect(func() -> void: plot_selected.emit(index))
		add_child(button)
		plot_buttons.append(button)
	_layout()


func _layout() -> void:
	var scale_factor := size / MAP_SIZE
	worker.scale = Vector2.ONE * minf(scale_factor.x, scale_factor.y)
	worker.position = worker_pos * scale_factor
	for index in range(plot_buttons.size()):
		var field := _plot_rect(index)
		plot_buttons[index].position = field.position * scale_factor
		plot_buttons[index].size = field.size * scale_factor
	queue_redraw()


func _plot_rect(index: int) -> Rect2:
	var rows := maxi(2, ceili(plots.size() * 0.5))
	var spacing := 254.0 / rows
	@warning_ignore("integer_division")
	var row := index / 2
	return Rect2(21.0 if index % 2 == 0 else 229.0, 128 + row * spacing, 150, spacing - 18.0)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / MAP_SIZE)
	_rounded(Rect2(Vector2.ZERO, MAP_SIZE), GRASS, 14)
	_draw_yard()
	for index in range(plots.size()):
		_draw_plot(index)


func _draw_yard() -> void:
	draw_rect(Rect2(186, 89, 28, 304), TRAIL)
	draw_rect(Rect2(145, 94, 109, 22), TRAIL)
	draw_line(Vector2(192, 120), Vector2(192, 390), Color("#dec493"), 2)
	for index in range(9):
		var post_x := 15.0 + index * 46.0
		draw_line(Vector2(post_x, 33), Vector2(post_x, 58), Color("#9d8657"), 5, true)
	draw_line(Vector2(13, 38), Vector2(385, 38), Color("#dbc395"), 7, true)
	draw_line(Vector2(13, 50), Vector2(385, 50), Color("#cbb180"), 6, true)

	# Shed, storage crates and a blue rain barrel flank the entrance.
	_rounded(Rect2(112, 69, 66, 34), Color("#8a9362"), 5)
	draw_rect(Rect2(119, 62, 56, 34), Color("#f0cb92"))
	_polygon([Vector2(107, 67), Vector2(138, 40), Vector2(180, 52), Vector2(178, 69)], Color("#aa654c"))
	draw_line(Vector2(138, 40), Vector2(180, 52), Color("#794539"), 2, true)
	draw_rect(Rect2(144, 76, 15, 20), Color("#7f5138"))
	draw_rect(Rect2(125, 74, 11, 9), Color("#b1d3ca"))
	_rounded(Rect2(234, 77, 17, 20), Color("#7397a0"), 5)
	_rounded(Rect2(233, 74, 19, 7), Color("#acc3bd"), 3)
	_rounded(Rect2(255, 85, 21, 15), Color("#a87b49"), 2)
	draw_line(Vector2(258, 90), Vector2(273, 90), Color("#deb77a"), 2)

	for point in [Vector2(45, 74), Vector2(341, 79), Vector2(372, 65), Vector2(23, 381), Vector2(377, 377)]:
		draw_circle(point + Vector2(3, 6), 17, Color("#8ca767"), true, -1, true)
		draw_line(point, point + Vector2(0, 16), Color("#876b45"), 5, true)
		draw_circle(point + Vector2(-7, -2), 15, Color("#568254"), true, -1, true)
		draw_circle(point + Vector2(5, -11), 17, Color("#648e58"), true, -1, true)
		draw_circle(point + Vector2(9, -11), 9, Color("#80a365"), true, -1, true)
	for point in [Vector2(79, 103), Vector2(310, 117), Vector2(101, 387), Vector2(312, 389), Vector2(8, 236), Vector2(391, 255)]:
		draw_circle(point, 3, Color("#fff0b3"), true, -1, true)
		draw_circle(point + Vector2(6, 3), 2, Color("#e1a77c"), true, -1, true)


func _draw_plot(index: int) -> void:
	var field := _plot_rect(index)
	var plot := plots[index]
	var growing: bool = plot.crop != &""
	var outline := Color("#fff2bf") if selected_plot == index else Color("#7f9760")
	_rounded(field.grow(3), outline, 9)
	_rounded(field, Color("#986e4d") if growing else Color("#ad8258"), 7)
	for row in range(3):
		var y := lerpf(field.position.y + 10, field.end.y - 8, row / 2.0)
		draw_line(Vector2(field.position.x + 8, y), Vector2(field.end.x - 8, y), Color("#c49a6d"), 2, true)
	if growing:
		_draw_crops(field, plot.crop, plot.progress)
	var label_pos := field.position + Vector2(9, 8)
	_rounded(Rect2(label_pos, Vector2(23, 21)), Color("#f8edca"), 4)
	draw_string(get_theme_default_font(), label_pos + Vector2(7, 16), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	if growing and plot.progress >= 1.0:
		var pos := Vector2(field.end.x - 18, field.position.y + 18)
		draw_circle(pos, 9, Color("#f7e69f"), true, -1, true)
		draw_polyline(PackedVector2Array([pos + Vector2(-4, 0), pos + Vector2(-1, 3), pos + Vector2(4, -3)]), Color("#477456"), 2, true)


func _draw_crops(field: Rect2, crop: StringName, progress: float) -> void:
	var leaf: Color = Crops.DATA[crop].color
	if crop == &"potato" and progress < 0.85:
		leaf = Color("#6b9c50")
	var spread := lerpf(3, 10, progress)
	for row in range(2):
		for col in range(4):
			var stem := field.position + Vector2(44 + col * 23, field.size.y * (0.43 + row * 0.34))
			draw_circle(stem + Vector2(1, 1), spread, Color("#795944"), true, -1, true)
			draw_line(stem, stem + Vector2(0, -spread - 1), Color("#436338"), 2, true)
			draw_circle(stem + Vector2(-spread * 0.55, -spread * 0.58), spread * 0.67, leaf, true, -1, true)
			draw_circle(stem + Vector2(spread * 0.48, -spread * 0.82), spread * 0.63, leaf.lightened(0.16), true, -1, true)


func _polygon(points: Array[Vector2], color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _rounded(rect: Rect2, color: Color, corner: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(corner)
	draw_style_box(style, rect)
