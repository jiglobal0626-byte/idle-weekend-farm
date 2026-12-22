extends Control

const Crops = preload("res://scripts/crops.gd")

var landscape := false
var crop := &""
var stage := 0.0


func _draw() -> void:
	if landscape:
		_draw_hills()
		return
	_draw_plot()


func _draw_hills() -> void:
	var offset := Vector2(size.x - 150, 0)
	draw_circle(offset + Vector2(107, 44), 22, Color("#f4c471"))
	draw_colored_polygon(_points(offset, [Vector2(-110, 158), Vector2(21, 104), Vector2(64, 91), Vector2(111, 114), Vector2(153, 86), Vector2(153, 158)]), Color("#426453"))
	draw_colored_polygon(_points(offset, [Vector2(-77, 158), Vector2(38, 125), Vector2(85, 128), Vector2(153, 106), Vector2(153, 158)]), Color("#58774f"))
	for index in range(4):
		var shift := Vector2(index * 21, 0)
		draw_line(offset + shift + Vector2(8, 158), offset + shift + Vector2(98, 125), Color("#708756"), 2, true)
	draw_rect(Rect2(offset + Vector2(80, 99), Vector2(36, 25)), Color("#ebba83"))
	draw_colored_polygon(_points(offset, [Vector2(75, 101), Vector2(98, 83), Vector2(120, 101)]), Color("#bf704a"))
	draw_rect(Rect2(offset + Vector2(96, 111), Vector2(8, 13)), Color("#8e573f"))


func _draw_plot() -> void:
	var field := StyleBoxFlat.new()
	field.bg_color = Color("#ead9b7") if crop == &"" else Color("#dce5ba")
	field.set_corner_radius_all(8)
	draw_style_box(field, Rect2(Vector2.ZERO, size))
	var soil := Color("#b88b63") if crop == &"" else Color("#9b7854")
	for row in range(3):
		var line_y := 17.0 + row * 10.0
		draw_line(Vector2(10.0 + 4.0 * row, line_y), Vector2(size.x - 13.0, line_y - 3.0), soil, 3, true)
	if crop == &"":
		return
	var leaf_color: Color = Crops.DATA[crop].color
	for index in range(4):
		var x := size.x * (0.19 + 0.20 * index)
		var y := 38.0 - 4.0 * (index % 2)
		var stem := Vector2(x, y)
		var growth := lerpf(0.40, 1.0, stage)
		if crop == &"potato" and stage >= 1.0:
			draw_circle(stem + Vector2(-4, -5), 6, leaf_color, true, -1, true)
			draw_circle(stem + Vector2(5, -4), 5, Color("#d8aa69"), true, -1, true)
			continue
		draw_line(stem, stem + Vector2(0, -16 * growth), Color("#476844"), 2, true)
		for side in [-1, 1]:
			var center := stem + Vector2(side * 5, -11) * growth
			draw_circle(center, 5 * growth, leaf_color, true, -1, true)
		if crop == &"cabbage" or crop == &"lettuce":
			draw_circle(stem + Vector2(0, -15 * growth), 5 * growth, leaf_color.lightened(0.15), true, -1, true)


func _points(offset: Vector2, points: Array[Vector2]) -> PackedVector2Array:
	var positioned := PackedVector2Array()
	for point in points:
		positioned.append(point + offset)
	return positioned
