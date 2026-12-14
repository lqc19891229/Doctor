extends SceneTree
## Run: godot --headless --path . --script res://Tests/LanguageManagerTest.gd
const LANGUAGE_MANAGER := preload("res://System/Localization/LanguageManager.gd")


func _initialize() -> void:
	var cases := [
		["", "english", "zh_CN", "en"],
		["", "schinese", "en_US", "zh_CN"],
		["", "tchinese", "en_US", "zh_TW"],
		["", "japanese", "en_US", "ja"],
		["", "koreana", "en_US", "ko"],
		["", "german", "zh_CN", "en"],
		["ja", "english", "en_US", "ja"],
		["zh_CN", "japanese", "ja_JP", "zh_CN"],
		["invalid", "japanese", "en_US", "ja"],
		["", "", "zh_Hant_HK", "zh_TW"],
		["", "", "zh-Hans-SG", "zh_CN"],
		["", "", "zh_MO", "zh_TW"],
		["", "", "zh_TW", "zh_TW"],
		["", "", "zh_CN", "zh_CN"],
		["", "", "ja_JP", "ja"],
		["", "", "ko_KR", "ko"],
		["", "", "en_GB", "en"],
		["", "", "fr_FR", "en"],
		["", "", "", "en"],
	]
	var failures := 0
	for test_case in cases:
		var actual: String = LANGUAGE_MANAGER.resolve_locale(
			test_case[0], test_case[1], test_case[2]
		)
		if actual != test_case[3]:
			failures += 1
			push_error("Language case %s: got %s" % [str(test_case), actual])
	print("Language selection: %d/%d cases passed" % [cases.size() - failures, cases.size()])
	quit(1 if failures > 0 else 0)
