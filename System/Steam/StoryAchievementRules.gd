extends RefCounted
## Stable gameplay milestones -> Steamworks API names.
## API names verified against the owner's Steamworks achievement screenshots.
## Existing first-patient, 100-patient and book achievements are unchanged.

const ENDGAME_STORY_ID := "000_05"
const STORY_TO_ACHIEVEMENT := {
	"004_04": "FAREWELL_TEACHER",
	"005_02": "CURE_PRINCE_HEIR",
	"027": "LANTERN_FESTIVAL",
	"026_02": "WUZHILAN_PREGNANCY",
	"021": "CASE_RESOLVED",
	"000_01": "FINISH_BENCAO_GANGMU",
	"000_05": "COMPLETE_GAME",
}


static func get_api_name(story_id: String) -> String:
	return str(STORY_TO_ACHIEVEMENT.get(story_id.strip_edges(), ""))


static func from_completion(story_id: String, is_endgame: bool = false) -> String:
	var clean_id := story_id.strip_edges()
	if is_endgame != (clean_id == ENDGAME_STORY_ID):
		return ""
	return get_api_name(clean_id)


static func from_played_stories(played: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for story_id in STORY_TO_ACHIEVEMENT.keys():
		# Existing saves record completed story IDs as boolean true.
		if played.get(story_id, false) == true:
			result.append(str(story_id))
	return result
