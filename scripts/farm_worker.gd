extends Node2D

const OUTLINE := Color("#463929")
const STRAW := Color("#ebba62")
const SKIN := Color("#e9a878")
const OVERALLS := Color("#315c7e")

var elapsed := 0.0
var walking := false
var watering := false
var facing := 1.0


func show_activity(delta: float, moving: bool, tending: bool, direction: float) -> void:
	elapsed += delta
	walking = moving
	watering = tending
	if direction != 0:
		facing = signf(direction)
	queue_redraw()


func _draw() -> void:
	var step := sin(elapsed * 12.0) if walking else 0.0
	var bob := absf(step) * 2.0
	draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 12, Color(0.19, 0.28, 0.17, 0.35), true, -1, true)
	draw_set_transform(Vector2(0, -bob), 0.0, Vector2(facing, 1))
	draw_line(Vector2(-4, -9), Vector2(-5 + step * 4, -2), OUTLINE, 5, true)
	draw_line(Vector2(4, -9), Vector2(5 - step * 4, -2), OUTLINE, 5, true)
	draw_line(Vector2(-6, -18), Vector2(-10 - step * 2, -11), SKIN, 5, true)
	draw_line(Vector2(6, -18), Vector2(10 + step * 2, -12), SKIN, 5, true)
	draw_rect(Rect2(-8, -22, 16, 14), OVERALLS)
	draw_rect(Rect2(-6, -21, 3, 7), Color("#83a0ac"))
	draw_rect(Rect2(3, -21, 3, 7), Color("#83a0ac"))
	draw_rect(Rect2(2, -14, 5, 3), Color("#587e94"))
	draw_circle(Vector2(1, -27), 8, SKIN, true, -1, true)
	draw_circle(Vector2(5, -27), 1.3, OUTLINE, true, -1, true)
	draw_line(Vector2(3, -23), Vector2(7, -24), Color("#a76140"), 1.5, true)
	draw_rect(Rect2(-6, -40, 14, 8), STRAW)
	draw_rect(Rect2(-6, -34, 14, 3), Color("#a1603c"))
	draw_line(Vector2(-11, -31), Vector2(13, -31), STRAW, 4, true)
	if watering:
		_draw_watering_can()


func _draw_watering_can() -> void:
	var wobble := sin(elapsed * 9.0) * 2.0
	var can := Color("#648fa0")
	draw_arc(Vector2(11, -13), 5, PI, TAU, 9, Color("#3b5e72"), 2, true)
	draw_rect(Rect2(8, -13, 11, 8), can)
	draw_line(Vector2(18, -9), Vector2(24, -12 + wobble), can, 3, true)
	for index in range(4):
		var fall := fposmod(elapsed * 23.0 + index * 5.0, 20.0)
		draw_circle(Vector2(25 + fall * 0.48, -11 + fall * 0.66), 1.4, Color("#b2e2f5"), true, -1, true)
