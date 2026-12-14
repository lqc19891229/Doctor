extends SceneTree
## Run: godot --headless --path . --script res://Tests/StoryAchievementTest.gd
const RULES = preload("res://System/Steam/StoryAchievementRules.gd")
const STORE = preload("res://System/Save/SafeJsonStore.gd")
var failures := 0
var checks := 0


func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)


func _initialize() -> void:
	var expected := {
		"004_04": "FAREWELL_TEACHER",
		"005_02": "CURE_PRINCE_HEIR",
		"027": "LANTERN_FESTIVAL",
		"026_02": "WUZHILAN_PREGNANCY",
		"021": "CASE_RESOLVED",
		"000_01": "FINISH_BENCAO_GANGMU",
		"000_05": "COMPLETE_GAME",
	}
	check(RULES.STORY_TO_ACHIEVEMENT.size() == 7, "Exactly seven new achievements")
	var api_names: Dictionary = {}
	for story_id in expected:
		var terminal: bool = story_id == "000_05"
		check(RULES.from_completion(story_id, terminal) == expected[story_id], "Mapping: " + str(story_id))
		check(RULES.from_completion(story_id, not terminal).is_empty(), "Wrong event rejected: " + str(story_id))
		var resource := load("res://Data/Story/%s.tres" % story_id) as StoryData
		check(resource != null, "Story exists: " + str(story_id))
		if resource != null:
			check(resource.story_id == story_id, "Resource ID matches")
			check(resource.should_end_game() == terminal, "Correct terminal type")
			check(not resource.should_game_over(), "Not a game-over story")
		api_names[expected[story_id]] = true
	check(api_names.size() == 7, "API names are unique")
	for story_id in ["", "005_01", "005_03", "026_01", "026_03", "000_06", "000_07", "000_08", "999"]:
		check(RULES.from_completion(story_id).is_empty(), "Unrelated or failed story rejected: " + story_id)
		check(RULES.from_completion(story_id, true).is_empty(), "Unrelated terminal rejected: " + story_id)
	var prior := {"004_04": true, "005_02": true, "027": false, "026_03": true, "000_05": true}
	var restored := RULES.from_played_stories(prior)
	check(restored.size() == 3, "Only completed mapped stories restored")
	check("004_04" in restored and "005_02" in restored and "000_05" in restored, "Existing save recovery")
	check(RULES.from_played_stories({}).is_empty(), "New game grants nothing")
	var dir := "user://story_achievement_test_" + str(Time.get_ticks_usec()) + "_" + str(OS.get_process_id())
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir)) != OK:
		quit(1)
		return
	var path := dir.path_join("journal.json")
	var data := {"version": 1, "completed_story_ids": {"000_05": true}}
	check(bool(STORE.write(path, data, STORE.STORY_ACHIEVEMENTS).get("ok")), "Journal writes terminal evidence")
	var loaded := STORE.read_valid(path, STORE.STORY_ACHIEVEMENTS)
	check("000_05" in RULES.from_played_stories(loaded.get("completed_story_ids", {})), "Terminal evidence survives reload")
	check(not STORE.is_valid({}, STORE.STORY_ACHIEVEMENTS), "Invalid journal rejected")
	for name in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(name)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))
	print("Story achievements: %d/%d checks passed" % [checks - failures, checks])
	quit(1 if failures > 0 else 0)
