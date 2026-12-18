extends RefCounted
## Shared file transaction; callers serialize access to each path.
## Keep one previous valid backup and recover before modifying any file.

const GAME := "game"
const ARCHIVE := "archive"
const STORY_ACHIEVEMENTS := "story_achievements"


static func _positive_integer(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	return is_finite(float(value)) and float(value) >= 1.0 and float(value) < 9223372036854775808.0 and floor(float(value)) == float(value)


static func is_valid(data: Variant, kind: String = GAME) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	if data.has("version"):
		if not _positive_integer(data["version"]) or int(data["version"]) != 1:
			return false
	if kind == STORY_ACHIEVEMENTS:
		return data.get("version", 0) == 1 and typeof(data.get("completed_story_ids")) == TYPE_DICTIONARY
	if kind == ARCHIVE:
		return (
			typeof(data.get("unlocked_entry_ids")) == TYPE_DICTIONARY
			and typeof(data.get("read_entry_ids")) == TYPE_DICTIONARY
		)
	var time_data: Variant = data.get("time", data)
	if typeof(time_data) != TYPE_DICTIONARY:
		return false
	if not _positive_integer(time_data.get("current_day")):
		return false
	if time_data.get("current_phase") not in ["day", "night"]:
		return false
	# Flat legacy saves may lack newer sections; nested saves require progress.
	if data.has("time") and not data.has("progress"):
		return false
	for key in ["progress", "story", "records", "meta"]:
		if data.has(key) and typeof(data[key]) != TYPE_DICTIONARY:
			return false
	return true


static func _read_dictionary(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	file.close()
	if err != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


static func read_valid(path: String, kind: String = GAME) -> Dictionary:
	var data := _read_dictionary(path)
	return data if is_valid(data, kind) else {}


static func has_files(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak") or FileAccess.file_exists(path + ".tmp")


static func _remove(path: String) -> bool:
	return not FileAccess.file_exists(path) or DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


static func _rename(from_path: String, to_path: String) -> bool:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from_path), ProjectSettings.globalize_path(to_path)) == OK


static func _copy(from_path: String, to_path: String) -> bool:
	return DirAccess.copy_absolute(ProjectSettings.globalize_path(from_path), ProjectSettings.globalize_path(to_path)) == OK


static func _future_version(path: String) -> bool:
	var version: Variant = _read_dictionary(path).get("version")
	return _positive_integer(version) and float(version) > 1.0


static func _quarantine(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var target := path + ".corrupt"
	var index := 1
	while FileAccess.file_exists(target):
		target = path + ".corrupt." + str(index)
		index += 1
	return _rename(path, target)


static func recover(path: String, kind: String = GAME) -> bool:
	if not has_files(path):
		return true
	var backup := path + ".bak"
	var temp := path + ".tmp"
	if _future_version(path):
		return false
	if not read_valid(path, kind).is_empty():
		return true
	if _future_version(backup) or _future_version(temp):
		return false
	var source := ""
	if not read_valid(backup, kind).is_empty():
		source = backup
	elif not read_valid(temp, kind).is_empty():
		source = temp
	else:
		# An interrupted first save can leave only an incomplete temp.
		# Preserve it for diagnosis but allow the next fresh save.
		if not FileAccess.file_exists(path) and not FileAccess.file_exists(backup):
			return _quarantine(temp)
		# Keep damaged committed saves for manual recovery.
		return false
	if not _quarantine(path):
		return false
	if source == backup:
		if not _copy(backup, path):
			return false
	else:
		if not _rename(temp, path):
			return false
	return not read_valid(path, kind).is_empty()


static func write(path: String, data: Dictionary, kind: String = GAME) -> Dictionary:
	if not is_valid(data, kind):
		return {"ok": false, "error": "Invalid save snapshot"}
	if not recover(path, kind):
		return {"ok": false, "error": "Existing save cannot be safely recovered: " + path}
	var temp := path + ".tmp"
	var backup := path + ".bak"
	if _future_version(temp) or _future_version(backup):
		return {"ok": false, "error": "Newer save version present: " + path}
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "error": "Cannot open temporary save: " + temp}
	file.store_string(JSON.stringify(data))
	file.flush()
	var err := file.get_error()
	file.close()
	if err != OK or read_valid(temp, kind).is_empty():
		_remove(temp)
		return {"ok": false, "error": "Temporary save write/validation failed: " + temp}
	if FileAccess.file_exists(path):
		# Main has been validated; rotate only after the new temp is validated.
		if not _remove(backup) or not _rename(path, backup):
			_remove(temp)
			return {"ok": false, "error": "Cannot rotate save backup: " + path}
	if not _rename(temp, path):
		if FileAccess.file_exists(backup):
			_copy(backup, path)
		return {"ok": false, "error": "Cannot commit temporary save: " + path}
	if read_valid(path, kind).is_empty():
		recover(path, kind)
		return {"ok": false, "error": "Committed save failed validation: " + path}
	return {"ok": true}
