extends RefCounted

const DAY_MS := 30 * 60 * 1000
const PAY_PERIOD_MS := 7 * DAY_MS

var wall_ms: int
var last_tick_ms: int


func _init(checkpoint_ms: int, tick_ms: int) -> void:
	wall_ms = checkpoint_ms
	last_tick_ms = tick_ms


static func unix_ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


func offline_elapsed(now_ms: int) -> int:
	var elapsed := maxi(0, now_ms - wall_ms)
	wall_ms += elapsed
	return elapsed


func sample(now_ms: int, tick_ms: int, speed: int) -> int:
	var foreground := maxi(0, tick_ms - last_tick_ms)
	var elapsed := maxi(foreground, now_ms - wall_ms)
	wall_ms += elapsed
	last_tick_ms = tick_ms
	return elapsed + foreground * (speed - 1)
