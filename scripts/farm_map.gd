extends Control

signal plot_selected(index: int)

const Worker = preload("res://scripts/farm_worker.gd")
const Crops = preload("res://scripts/crops.gd")
const MAP_SIZE := Vector2(400, 406)
const PATH_X := 200.0
const START := Vector2(PATH_X, 144)
const BED = preload("res://assets/soil.webp")
const ICONS = preload("res://assets/produce.webp")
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
	var visit_x := 191.0 if worker_plot % 2 == 0 else 209.0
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
	var spacing := 244.0 / rows
	@warning_ignore("integer_division")
	var row := index / 2
	return Rect2(21.0 if index % 2 == 0 else 229.0, 148 + row * spacing, 150, spacing - 18.0)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / MAP_SIZE)
	draw_texture_rect(preload("res://assets/meadow.webp"), Rect2(Vector2.ZERO, MAP_SIZE), false)
	for index in range(plots.size()):
		_draw_plot(index)


func _draw_plot(index: int) -> void:
	var field := _plot_rect(index)
	var plot := plots[index]
	var growing: bool = plot.crop != &""
	var bed := field.grow(8)
	if index == selected_plot:
		var glow := StyleBoxFlat.new()
		glow.bg_color = Color("#ffe692")
		glow.set_corner_radius_all(16)
		glow.shadow_color = Color("#fffcb5")
		glow.shadow_size = 5
		draw_style_box(glow, field.grow(3))
	draw_texture_rect(BED, bed, false)
	if growing:
		_draw_crops(field, plot.crop, plot.progress)
		if plot.progress < 1.0:
			var bar := Rect2(field.position.x + 22, field.end.y - 6, 106, 5)
			_rounded(bar.grow(1), Color("#58321e"), 4)
			bar.size.x *= plot.progress
			_rounded(bar, Color("#dcf87a"), 3)
	else:
		var center := field.get_center()
		draw_circle(center, 12, Color("#552b1d99"), true, -1, true)
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			draw_line(center - axis * 6, center + axis * 6, Color("#ffeac0"), 2.5, true)
	var label_pos := field.position + Vector2(-3, -4)
	_rounded(Rect2(label_pos + Vector2(0, 2), Vector2(22, 20)), Color("#764323"), 7)
	_rounded(Rect2(label_pos, Vector2(22, 20)), Color("#ffcf5e") if index == selected_plot else Color("#fff0cb"), 7)
	draw_string(get_theme_default_font(), label_pos + Vector2(7, 15), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	if growing and plot.progress >= 1.0:
		var pos := field.position + Vector2(143, 6)
		draw_circle(pos, 11, Color("#fff6bd"), true, -1, true)
		draw_circle(pos, 9, Color("#36804c"), true, -1, true)
		draw_polyline(PackedVector2Array([pos + Vector2(-5, 0), pos + Vector2(-1, 4), pos + Vector2(5, -4)]), Color.WHITE, 2.5, true)


func _draw_crops(field: Rect2, crop: StringName, progress: float) -> void:
	var tile := 5 + Crops.IDS.find(crop)
	var rows := 2 if field.size.y > 80 else 1
	var diameter := minf(field.size.y + 1, lerpf(17, 51, sqrt(progress)))
	var source := Rect2(tile * 128, 0, 128, 128)
	for row in range(rows):
		for col in range(3):
			var x := 32 + col * 43 + row * 2
			var y := (field.size.y - 10) * (row + 0.92) / rows
			var foot := field.position + Vector2(x, y)
			var width := diameter * (0.94 if col == row else 1.0)
			_rounded(Rect2(foot - Vector2(width * 0.39, 6), Vector2(width * 0.78, 8)), Color("#431e1899"), 5)
			var rect := Rect2(foot - Vector2(width / 2, width * 0.91), Vector2.ONE * width)
			draw_texture_rect_region(ICONS, rect, source)


func _rounded(rect: Rect2, color: Color, corner: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(corner)
	draw_style_box(style, rect)
