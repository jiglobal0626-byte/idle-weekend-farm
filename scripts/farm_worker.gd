extends Node2D

const KEEPER = preload("res://assets/keeper.webp")
const FRAME := 192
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
	var stride := sin(elapsed * 15.0) if walking else 0.0
	var pose := 2 if watering else (1 if stride < 0 else 0)
	var height := 70.0 if watering else 64.0
	var bob := absf(stride) * 2.6
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.29))
	draw_circle(Vector2.ZERO, 17, Color("#452f1d60"), true, -1, true)
	draw_set_transform(Vector2(0, -bob), 0, Vector2(facing, 1))
	var left := -22.0 if watering else -30.0
	var target := Rect2(left, -height, height, height)
	draw_texture_rect_region(KEEPER, target, Rect2(pose * FRAME, 0, FRAME, FRAME))
	if watering:
		for drop in range(6):
			var t := fmod(elapsed * 2.5 + drop / 6.0, 1.0)
			var point := Vector2(39 + t * 12, -16 + t * t * 26)
			draw_circle(point, 1.6, Color("#91e6ff"), true, -1, true)
