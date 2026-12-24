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
	draw_circle(Vector2(0, -26), 10, OUTLINE, true, -1, true)
	draw_circle(Vector2(2, -25), 8.6, Color("#ffbd82"), true, -1, true)
	draw_circle(Vector2(-6, -24), 2.7, SKIN, true, -1, true)
	for x in [1, 7]:
		draw_circle(Vector2(x, -26), 1.25, OUTLINE, true, -1, true)
	draw_circle(Vector2(-2, -23), 1.7, Color("#ee8362"), true, -1, true)
	draw_arc(Vector2(4, -23), 2, 0.2, PI - 0.2, 8, OUTLINE, 1.1, true)
	draw_circle(Vector2(0, -33), 9, OUTLINE, true, -1, true)
	draw_circle(Vector2(0, -33), 8, STRAW, true, -1, true)
	draw_line(Vector2(-8, -34), Vector2(8, -34), Color("#c35531"), 3)
	draw_set_transform(Vector2(0, -31 - bob), 0, Vector2(1, 0.25))
	draw_circle(Vector2.ZERO, 15, OUTLINE, true, -1, true)
	draw_circle(Vector2(0, -2), 14, Color("#ffda75"), true, -1, true)
	draw_set_transform(Vector2(0, -bob), 0.0, Vector2(facing, 1))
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
