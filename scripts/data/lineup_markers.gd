extends RefCounted

# 仅阵容编辑器注册这些模板，正式卡池和图鉴不收录占位物。
const MINIONS := [&"lineup_random_1", &"lineup_random_2", &"lineup_random_3", &"lineup_random_4", &"lineup_random_5"]
const EMBLEMS := {&"随机纹章Ⅰ": 0, &"随机纹章Ⅱ": 1, &"随机纹章Ⅲ": 2, &"随机纹章Ⅴ": 4, &"随机纹章": -1}
const WOUND := &"随机伤势"
const QUESTION := ["01110", "11011", "00011", "00110", "00100", "00000", "00100"]
const DIGITS := {
	0: ["010","110","010","010","111"],
	1: ["111","001","111","100","111"],
	2: ["111","001","111","001","111"],
	4: ["111","100","111","001","111"],
}


static func _stamp(image: Image, pixels: Array, origin: Vector2i, color: Color) -> void:
	for y: int in pixels.size():
		for x: int in pixels[y].length():
			if pixels[y][x] == "1": image.set_pixelv(origin + Vector2i(x, y), color)


static func sticker_texture(id: StringName) -> Texture2D:
	var image := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	var border := Color("ff817b") if id == WOUND else Color("ffd77b")
	image.fill(Color("231c2b"))
	image.fill_rect(Rect2i(1, 1, 12, 12), border)
	image.fill_rect(Rect2i(2, 2, 10, 10), Color("612c42") if id == WOUND else Color("273452"))
	var tier := int(EMBLEMS.get(id, -1))
	_stamp(image, QUESTION, Vector2i(2, 3) if tier >= 0 else Vector2i(4, 3), Color.WHITE)
	if tier >= 0: _stamp(image, DIGITS[tier], Vector2i(8, 6), border)
	return ImageTexture.create_from_image(image)


static func _question_art() -> Texture2D:
	var image := Image.create(9, 11, false, Image.FORMAT_RGBA8)
	for offset: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		_stamp(image, QUESTION, Vector2i(2, 2) + offset, Color("382239"))
	_stamp(image, QUESTION, Vector2i(2, 2), Color("fff1b2"))
	image.resize(45, 55, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)


static func register_minions(registry: Dictionary, show_art: bool = false) -> void:
	var art := _question_art() if show_art else null
	for tier: int in MINIONS.size():
		var card := CardData.new()
		card.id = MINIONS[tier]
		card.rarity = tier as CardData.Rarity
		card.display_name = "随机随从 " + card.get_rarity_name()
		card.art_texture = art
		card.runes.assign([0, 1, 2])
		card.effect_text = "进入关卡时，从本关卡包随机抽取一名%s级随从。保留贴纸与手动加成。" % card.get_rarity_name()
		registry[card.id] = card
