extends Resource
class_name TutorialSlideData

## Data for one page in either the day or night TutorialWindow slide set.
## Keeping the title, description and image in one Resource prevents parallel arrays
## from becoming misaligned as the tutorial grows.

@export var title: String = "游戏说明"
@export_multiline var description: String = ""
@export_group("教学图片")
## 简体中文及默认图片。保留原属性名，兼容已有教学资源。
@export var image: Texture2D
## 繁体中文；留空时使用默认图片。
@export var image_zh_tw: Texture2D
## 英语；留空时使用默认图片。
@export var image_en: Texture2D
## 日语；留空时使用默认图片。
@export var image_ja: Texture2D
## 韩语；留空时使用默认图片。
@export var image_ko: Texture2D


func get_localized_image() -> Texture2D:
	var localized_image: Texture2D = null
	# 与 LanguageManager 支持的五种语言保持一致。
	match TranslationServer.get_locale():
		"zh_TW":
			localized_image = image_zh_tw
		"en":
			localized_image = image_en
		"ja":
			localized_image = image_ja
		"ko":
			localized_image = image_ko

	# 未配置对应语言图片时沿用原图，非文字图片也可共用。
	if localized_image != null:
		return localized_image
	return image
