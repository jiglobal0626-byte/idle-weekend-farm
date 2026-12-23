extends RefCounted

const State = preload("res://scripts/farm_state.gd")
const VERSION := 6

var directory: String
var active_slot := -1
var revision := 0
var blocked := false
var recovered := false


func _init(save_directory := "user://") -> void:
	directory = save_directory


func read() -> Dictionary:
	var best := {}
	var invalid_slots := 0
	for slot in range(2):
		var path := _slot_path(slot)
		if not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		var entry: Variant = file.get_var(false) if file != null else null
		var version: Variant = entry.get("version") if entry is Dictionary else null
		if version is int and version > VERSION:
			blocked = true
			continue
		if not _valid_entry(entry):
			invalid_slots += 1
			continue
		if entry.revision > revision:
			revision = entry.revision
			active_slot = slot
			best = entry.state
	recovered = invalid_slots > 0 and active_slot >= 0
	blocked = blocked or (invalid_slots > 0 and active_slot == -1)
	return best


func write(state: Dictionary) -> bool:
	if blocked:
		return false
	var next_slot := 1 if active_slot == 0 else 0
	var target := _slot_path(next_slot)
	var temporary := target + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_var({"version": VERSION, "revision": revision + 1, "state": state}, false)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if not written or write_error != OK:
		return false
	var result := DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(target))
	if result != OK:
		return false
	revision += 1
	active_slot = next_slot
	return true


func _slot_path(slot: int) -> String:
	return directory.path_join("farm-%d.save" % slot)


func _valid_entry(entry: Variant) -> bool:
	return entry is Dictionary and entry.get("version") in [1, 2, 3, 4, 5, VERSION] \
		and entry.get("revision") is int and entry.revision > 0 \
		and State.is_valid(entry.get("state"))
