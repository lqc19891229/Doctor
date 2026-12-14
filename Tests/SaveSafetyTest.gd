extends SceneTree
## Run: godot --headless --path . --script res://Tests/SaveSafetyTest.gd
const STORE = preload("res://System/Save/SafeJsonStore.gd")
var failures := 0
var checks := 0


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func snapshot(day: int) -> Dictionary:
	return {"version": 1, "time": {"current_day": day, "current_phase": "day"}, "progress": {}, "story": {}, "records": {}}


func raw_write(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(content)
		file.close()


func _initialize() -> void:
	# Isolated directory; never touch real game save slots.
	var dir := "user://save_safety_test_" + str(Time.get_ticks_usec()) + "_" + str(OS.get_process_id())
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir)) != OK:
		quit(1)
		return
	var path := dir.path_join("slot.json")
	check(not STORE.is_valid({}), "Empty dictionary must be rejected")
	check(not STORE.is_valid({"current_day": -1, "current_phase": "day"}), "Invalid day")
	check(not STORE.is_valid({"current_day": 1, "current_phase": "invalid"}), "Invalid phase")
	check(STORE.is_valid({"current_day": 1, "current_phase": "day"}), "Legacy flat save")
	check(not STORE.is_valid({"version": 2, "current_day": 1, "current_phase": "day"}), "Future version")
	check(bool(STORE.write(path, snapshot(1)).get("ok")), "First write")
	check(bool(STORE.write(path, snapshot(2)).get("ok")), "Second write")
	check(STORE.read_valid(path).get("time", {}).get("current_day") == 2, "Latest main")
	check(STORE.read_valid(path + ".bak").get("time", {}).get("current_day") == 1, "Previous backup retained")
	raw_write(path, "{broken")
	check(STORE.recover(path), "Corrupt main recovered")
	check(STORE.read_valid(path).get("time", {}).get("current_day") == 1, "Recovered backup day")
	check(FileAccess.file_exists(path + ".bak"), "Recovery retains backup")
	check(FileAccess.file_exists(path + ".corrupt"), "Damaged main preserved")
	var broken := dir.path_join("broken.json")
	raw_write(broken, "{}")
	check(not bool(STORE.write(broken, snapshot(3)).get("ok")), "Do not overwrite unrecoverable slot")
	check(FileAccess.get_file_as_string(broken) == "{}", "Unrecoverable bytes retained")
	var temp_only := dir.path_join("temp.json")
	raw_write(temp_only + ".tmp", JSON.stringify(snapshot(4)))
	check(STORE.recover(temp_only), "Valid orphan temp recovered")
	check(STORE.read_valid(temp_only).get("time", {}).get("current_day") == 4, "Recovered temp day")
	var incomplete := dir.path_join("incomplete.json")
	raw_write(incomplete + ".tmp", "{broken")
	check(bool(STORE.write(incomplete, snapshot(5)).get("ok")), "Interrupted first save can be retried")
	check(FileAccess.file_exists(incomplete + ".tmp.corrupt"), "Interrupted temp preserved")
	var future := dir.path_join("future.json")
	var future_data := snapshot(6)
	future_data["version"] = 2
	raw_write(future, JSON.stringify(future_data))
	raw_write(future + ".bak", JSON.stringify(snapshot(1)))
	check(not STORE.recover(future), "Newer save not downgraded to old backup")
	check(not bool(STORE.write(future, snapshot(7)).get("ok")), "Newer save not overwritten")
	check(FileAccess.get_file_as_string(future) == JSON.stringify(future_data), "Newer file unchanged")
	var archive := dir.path_join("archive.json")
	var entries := {"version": 1, "unlocked_entry_ids": {"a": true}, "read_entry_ids": {}}
	check(bool(STORE.write(archive, entries, STORE.ARCHIVE).get("ok")), "Archive write")
	check(not STORE.read_valid(archive, STORE.ARCHIVE).is_empty(), "Archive read")
	check(not STORE.is_valid({}, STORE.ARCHIVE), "Invalid archive rejected")
	var entries2 := {"version": 1, "unlocked_entry_ids": {"a": true, "b": true}, "read_entry_ids": {"a": true}}
	check(bool(STORE.write(archive, entries2, STORE.ARCHIVE).get("ok")), "Archive second write")
	raw_write(archive, "{}")
	check(STORE.recover(archive, STORE.ARCHIVE), "Archive recovered from backup")
	check(STORE.read_valid(archive, STORE.ARCHIVE).get("unlocked_entry_ids", {}).has("a"), "Archive unlock retained")
	for name in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))
	print("Save safety: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures > 0 else 0)
