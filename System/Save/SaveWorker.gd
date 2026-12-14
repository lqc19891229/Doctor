extends RefCounted
## Worker processes snapshots and disk I/O only.
const STORE = preload("res://System/Save/SafeJsonStore.gd")


func write_request(request: Dictionary) -> Dictionary:
	var path := String(request.get("save_path", ""))
	var data: Variant = request.get("save_data")
	var result := {"ok": false, "error": "Invalid save request"}
	if not path.is_empty() and typeof(data) == TYPE_DICTIONARY:
		result = STORE.write(path, data)
		# Retry the same automatic snapshot once without interleaving requests.
		if not bool(result.get("ok", false)) and int(request.get("slot_index", -1)) == 1:
			result = STORE.write(path, data)
	result["slot_index"] = int(request.get("slot_index", -1))
	result["day"] = int(request.get("day", 1))
	result["phase"] = String(request.get("phase", ""))
	result["context"] = String(request.get("context", ""))
	return result
