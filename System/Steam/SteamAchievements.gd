extends Node
## Steamworks achievements and stats bridge for GodotSteam GDExtension (Godot 4.6).
## The game continues to run normally when GodotSteam or the Steam client is unavailable.

const APP_ID := 5608660
const ACHIEVEMENT_FIRST_PATIENT := "FIRST_PATIENT_CURED"
const ACHIEVEMENT_100_PATIENTS := "TREAT_100_PATIENTS"
const ACHIEVEMENT_ALL_BOOK_ENTRIES := "READ_ALL_BOOK_ENTRIES"
const STAT_TOTAL_PATIENTS_CURED := "TOTAL_PATIENTS_CURED"
const PATIENT_ACHIEVEMENT_TARGET := 100
const RETRY_SECONDS := 5.0
const STORY_RULES = preload("res://System/Steam/StoryAchievementRules.gd")
const SAFE_STORE = preload("res://System/Save/SafeJsonStore.gd")
# Unowned legacy/offline evidence is kept separately, never silently assigned
# to whichever Steam account happens to log in next.
const STORY_JOURNAL_PATH := "user://story_achievement_progress.json"
const STORE_CALLBACK_TIMEOUT := 30.0

var _steam: Object = null
var _initialized := false
var _stats_ready := false
var _pending_achievements: Dictionary = {}
var _pending_patient_increments := 0
var _pending_patient_count_floor := 0
var _has_pending_patient_stat := false
var _needs_store := false
var _retry_in_seconds := 0.0
var _journal_retry_in_seconds := 0.0
var _store_in_flight := false
var _store_wait_seconds := 0.0
var _has_store_callback := false
# Keep absolute stat target and achievements until Steam confirms the batch.
var _staged_patient_target := 0
var _staged_achievements: Dictionary = {}
var _journal_path := STORY_JOURNAL_PATH
# Keep milestone evidence, not API names. Known Steam users get separate files.
# Unowned offline evidence remains available locally without automatic transfer.
var _completed_story_achievements: Dictionary = {}
var _story_journal_dirty := false


func _init() -> void:
	# GodotSteam reads the App ID from these variables during steamInitEx().
	OS.set_environment("SteamAppId", str(APP_ID))
	OS.set_environment("SteamGameId", str(APP_ID))


func _ready() -> void:
	# Keep Steam callbacks running even while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Engine.has_singleton("Steam"):
		_load_story_achievement_progress()
		print("Steam achievements disabled: GodotSteam extension not installed.")
		return

	_steam = Engine.get_singleton("Steam")
	if not _steam.has_method("steamInitEx"):
		_load_story_achievement_progress()
		push_warning("Steam achievements disabled: steamInitEx() unavailable.")
		return

	var init_result = _steam.call("steamInitEx")
	if typeof(init_result) != TYPE_DICTIONARY:
		_load_story_achievement_progress()
		push_warning("Steam initialization returned an unexpected response.")
		return

	_initialized = int(init_result.get("status", -1)) == 0
	if not _initialized:
		_load_story_achievement_progress()
		push_warning("Steam initialization failed: %s" % str(init_result.get("verbal", "unknown")))
		return

	if _steam.has_method("getSteamID"):
		var steam_id := int(_steam.call("getSteamID"))
		if steam_id > 0:
			_journal_path = "user://story_achievement_progress_%d.json" % steam_id
	_load_story_achievement_progress()
	if _steam.has_signal("user_stats_stored"):
		var connect_error: int = _steam.connect("user_stats_stored", _on_user_stats_stored)
		_has_store_callback = connect_error == OK
	if not _has_store_callback:
		push_warning("Steam stats callback unavailable; using periodic submission retries.")

	print("Steam initialized for App ID %d." % APP_ID)

	# Steamworks SDK 1.61+ synchronizes the current user's stats before the game
	# launches. requestCurrentStats() and its callback were removed in this SDK line.
	# The user_stats_received signal is for other-user stat requests, not local startup.
	_stats_ready = true
	_on_steam_stats_ready()


func _on_steam_stats_ready() -> void:
	if _steam.has_method("getStatInt"):
		var current_count := int(_steam.call("getStatInt", STAT_TOTAL_PATIENTS_CURED))
		if current_count >= PATIENT_ACHIEVEMENT_TARGET:
			_pending_achievements[ACHIEVEMENT_100_PATIENTS] = true
	_flush_pending()


func _process(delta: float) -> void:
	# Retry failed local journal writes even with Steam unavailable.
	if _story_journal_dirty:
		_journal_retry_in_seconds -= delta
		if _journal_retry_in_seconds <= 0.0:
			_journal_retry_in_seconds = RETRY_SECONDS
			_save_story_achievement_progress()
	if not _initialized:
		return

	if _steam.has_method("run_callbacks"):
		_steam.call("run_callbacks")

	if not _stats_ready:
		return

	if _store_in_flight:
		_store_wait_seconds += delta
		if _store_wait_seconds < STORE_CALLBACK_TIMEOUT:
			return
		# Retain the same absolute targets on timeout; no duplicate increments.
		_store_in_flight = false
		_needs_store = true
		push_warning("Steam stats confirmation timed out; retrying.")
	if (
		_pending_achievements.is_empty()
		and not _has_pending_patient_stat
		and not _needs_store
	):
		return

	_retry_in_seconds -= delta
	if _retry_in_seconds <= 0.0:
		_retry_in_seconds = RETRY_SECONDS
		_flush_pending()


# -------------------------------------------------------------------
# Public achievement API
# -------------------------------------------------------------------

# Read only after the existing Steam initialization has succeeded.
func get_game_language() -> String:
	if not _initialized or _steam == null:
		return ""
	if not _steam.has_method("getCurrentGameLanguage"):
		return ""
	return str(_steam.call("getCurrentGameLanguage")).strip_edges()


# Called only after dialogue playback completes; the ending uses its explicit
# endgame signal, never the game-over signal or an ordinary scene transition.
func record_story_completion(story_id: String, is_endgame: bool = false) -> void:
	if STORY_RULES.from_completion(story_id, is_endgame).is_empty():
		return
	var ids: Array[String] = [story_id.strip_edges()]
	_remember_story_achievements(ids)


# Called after loading a valid save; historical completed stories count too.
func sync_story_achievements(played_stories: Dictionary) -> void:
	_remember_story_achievements(STORY_RULES.from_played_stories(played_stories))


func _load_story_achievement_progress() -> void:
	if not SAFE_STORE.recover(_journal_path, SAFE_STORE.STORY_ACHIEVEMENTS):
		push_warning("Story achievement journal could not be safely recovered.")
		return
	var data := SAFE_STORE.read_valid(_journal_path, SAFE_STORE.STORY_ACHIEVEMENTS)
	var completed: Dictionary = data.get("completed_story_ids", {})
	for story_id in STORY_RULES.from_played_stories(completed):
		_completed_story_achievements[story_id] = true
		# Never submit unowned legacy/offline evidence automatically.
		if _journal_path != STORY_JOURNAL_PATH:
			_pending_achievements[STORY_RULES.get_api_name(story_id)] = true


func _remember_story_achievements(story_ids: Array[String]) -> void:
	for story_id in story_ids:
		var api_name := STORY_RULES.get_api_name(story_id)
		if api_name.is_empty():
			continue
		if not _completed_story_achievements.has(story_id):
			_completed_story_achievements[story_id] = true
			_story_journal_dirty = true
		_pending_achievements[api_name] = true
	if _story_journal_dirty:
		_save_story_achievement_progress()
	if not story_ids.is_empty():
		_flush_pending()


func _save_story_achievement_progress() -> void:
	var result := SAFE_STORE.write(_journal_path, {
		"version": 1,
		"completed_story_ids": _completed_story_achievements,
	}, SAFE_STORE.STORY_ACHIEVEMENTS)
	_story_journal_dirty = not bool(result.get("ok", false))
	if _story_journal_dirty:
		push_warning("Story achievement journal save failed: " + str(result.get("error", "")))


func _exit_tree() -> void:
	if _story_journal_dirty:
		_save_story_achievement_progress()
	# Submit anything still pending without reinitializing Steam.
	_flush_pending()


func unlock_first_patient_cured() -> void:
	unlock(ACHIEVEMENT_FIRST_PATIENT)


func unlock_read_all_book_entries() -> void:
	unlock(ACHIEVEMENT_ALL_BOOK_ENTRIES)


func unlock(achievement_api_name: String) -> void:
	var api_name := achievement_api_name.strip_edges()
	if api_name.is_empty():
		return

	_pending_achievements[api_name] = true
	_flush_pending()


# -------------------------------------------------------------------
# Patient statistics
# -------------------------------------------------------------------

# Called once for each newly recorded successful treatment.
# local_success_count is used as a lower bound to recover progress from older saves.
func record_successful_patient(local_success_count: int) -> void:
	_pending_patient_increments += 1
	_pending_patient_count_floor = maxi(_pending_patient_count_floor, maxi(local_success_count, 0))
	_has_pending_patient_stat = true
	_flush_pending()


# Called when a save is loaded. It never decreases the Steam account's lifetime statistic.
func sync_successful_patient_count(local_success_count: int) -> void:
	_pending_patient_count_floor = maxi(_pending_patient_count_floor, maxi(local_success_count, 0))
	_has_pending_patient_stat = true
	_flush_pending()


func get_successful_patient_count() -> int:
	if not _initialized or not _steam.has_method("getStatInt"):
		return 0
	return int(_steam.call("getStatInt", STAT_TOTAL_PATIENTS_CURED))


# -------------------------------------------------------------------
# Steam submission
# -------------------------------------------------------------------

func _flush_pending() -> void:
	if not _initialized or not _stats_ready or _store_in_flight:
		return

	var should_store := false

	# Reapply an unconfirmed absolute target after a rejected submission.
	if _staged_patient_target > 0 and _steam.has_method("getStatInt") and _steam.has_method("setStatInt"):
		var staged_current := int(_steam.call("getStatInt", STAT_TOTAL_PATIENTS_CURED))
		if staged_current < _staged_patient_target:
			if bool(_steam.call("setStatInt", STAT_TOTAL_PATIENTS_CURED, _staged_patient_target)):
				should_store = true
			else:
				_needs_store = true
				return

	for raw_name in _staged_achievements.keys():
		var staged_name := str(raw_name)
		if _steam.has_method("setAchievement"):
			if not bool(_steam.call("setAchievement", staged_name)):
				_pending_achievements[staged_name] = true
			else:
				should_store = true

	# Retry the previous batch before accepting new events into it when
	# callbacks are supported. A delayed confirmation must not acknowledge
	# an expanded batch that was not part of the original submission.
	if _needs_store and _has_store_callback:
		_submit_staged_stats()
		return

	if _has_pending_patient_stat:
		if not _steam.has_method("getStatInt") or not _steam.has_method("setStatInt"):
			push_warning("GodotSteam stat methods are unavailable; patient progress remains pending.")
		else:
			var current_count := int(_steam.call("getStatInt", STAT_TOTAL_PATIENTS_CURED))
			var desired_count := maxi(
				current_count + _pending_patient_increments,
				_pending_patient_count_floor
			)

			# Declare in the enclosing scope: both checks below also read stat_set.
			var stat_set := false
			if desired_count > current_count:
				stat_set = bool(_steam.call(
					"setStatInt",
					STAT_TOTAL_PATIENTS_CURED,
					desired_count
				))
				if stat_set:
					should_store = true
					print("Steam stat updated: %s = %d" % [
						STAT_TOTAL_PATIENTS_CURED,
						desired_count
					])
				else:
					push_warning("Steam rejected stat update: " + STAT_TOTAL_PATIENTS_CURED)
			else:
				# The Steam account already has at least this much progress.
				_pending_patient_increments = 0
				_pending_patient_count_floor = 0
				_has_pending_patient_stat = false

			if (
				desired_count >= PATIENT_ACHIEVEMENT_TARGET
				and (desired_count <= current_count or stat_set)
			):
				_pending_achievements[ACHIEVEMENT_100_PATIENTS] = true

			if desired_count > current_count and stat_set:
				_staged_patient_target = maxi(_staged_patient_target, desired_count)
				_pending_patient_increments = 0
				_pending_patient_count_floor = 0
				_has_pending_patient_stat = false

	for raw_api_name in _pending_achievements.keys():
		var api_name := String(raw_api_name)
		if not _steam.has_method("getAchievement") or not _steam.has_method("setAchievement"):
			continue

		var state = _steam.call("getAchievement", api_name)
		if typeof(state) != TYPE_DICTIONARY or not bool(state.get("ret", false)):
			# The achievement may not have been published yet; keep it pending and retry.
			continue

		if bool(state.get("achieved", false)):
			_pending_achievements.erase(api_name)
			continue

		if bool(_steam.call("setAchievement", api_name)):
			_pending_achievements.erase(api_name)
			_staged_achievements[api_name] = true
			should_store = true
			print("Steam achievement queued: ", api_name)

	if should_store:
		_needs_store = true

	if _needs_store:
		_submit_staged_stats()


func _submit_staged_stats() -> void:
	if _steam.has_method("storeStats"):
		if bool(_steam.call("storeStats")):
			if _has_store_callback:
				_store_in_flight = true
				_store_wait_seconds = 0.0
			# Without the callback keep staged targets for retry rather than
			# claiming they were confirmed. Reapplying absolute values is safe.
			print("Steam stats submission requested.")
		else:
			push_warning("Steam storeStats() failed; will retry.")


func _on_user_stats_stored(game_id: int, result: int) -> void:
	# CGameID contains the app ID in its low 24 bits.
	if (game_id & 0xffffff) != APP_ID or not _store_in_flight:
		return
	_store_in_flight = false
	if result == 1: # Steam EResult OK
		_staged_patient_target = 0
		_staged_achievements = {}
		_needs_store = false
		print("Steam stats and achievements confirmed.")
	else:
		_needs_store = true
		push_warning("Steam stats submission rejected: %d; will retry." % result)
