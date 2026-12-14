extends Node
## Central language selection. Autoloaded after SteamAchievements, before the first scene.

const CONFIG_PATH := "user://settings.cfg"
const DEFAULT_LOCALE := "en"
const SUPPORTED_LOCALES := ["zh_CN", "zh_TW", "en", "ja", "ko"]
const STEAM_LOCALES := {
	"schinese": "zh_CN",
	"tchinese": "zh_TW",
	"english": "en",
	"japanese": "ja",
	"koreana": "ko",
}

var _current_locale: String = DEFAULT_LOCALE


func _ready() -> void:
	var saved_locale := ""
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) == OK:
		saved_locale = str(config.get_value("language", "locale", ""))
	set_language(resolve_locale(
		saved_locale,
		SteamAchievements.get_game_language(),
		OS.get_locale()
	))


func get_current_locale() -> String:
	return _current_locale


func set_language(locale: String) -> void:
	if locale not in SUPPORTED_LOCALES:
		locale = DEFAULT_LOCALE
	_current_locale = locale
	TranslationServer.set_locale(locale)


## A valid saved preference wins. An unsupported Steam language falls back
## to English; only an unavailable Steam language uses the OS locale.
static func resolve_locale(saved_locale: String, steam_language: String, os_locale: String) -> String:
	if saved_locale in SUPPORTED_LOCALES:
		return saved_locale

	var steam_code := steam_language.strip_edges().to_lower()
	if not steam_code.is_empty():
		return str(STEAM_LOCALES.get(steam_code, DEFAULT_LOCALE))

	return locale_from_os(os_locale)


static func locale_from_os(os_locale: String) -> String:
	var normalized := os_locale.strip_edges().to_lower().replace("-", "_")
	var parts := normalized.split("_", false)
	if parts.is_empty():
		return DEFAULT_LOCALE

	match parts[0]:
		"zh":
			# Explicit script has priority over region.
			if "hant" in parts:
				return "zh_TW"
			if "hans" in parts:
				return "zh_CN"
			if "tw" in parts or "hk" in parts or "mo" in parts:
				return "zh_TW"
			return "zh_CN"
		"en":
			return "en"
		"ja":
			return "ja"
		"ko":
			return "ko"
	return DEFAULT_LOCALE
