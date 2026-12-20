class_name RuneRevealCoverStyle
extends RefCounted

const SIZE: int = 23 # 用户提供的每个品级符文覆盖素材边长
const MASK_SCALE := 4 # 与检视合成倍率一致，原画每格可独立擦除 4×4 个像素
const MASK_SIZE := SIZE * MASK_SCALE
const SCRAPE_COMPLETE_RATIO: float = 0.80 # 擦除素材实际不透明覆盖像素达到该比例后揭晓
const SCRAPE_SAMPLE_SPACING: float = 1.0 # 鼠标路径插值的最大画布像素间距，防止快速移动漏刮
const COVER_SHADER = preload("res://shaders/rune_reveal_cover.gdshader")
const OVERFRAME_SHADER = preload("res://shaders/overframe_rune_multiply.gdshader")
const OVERFRAME_COVER_SOURCE: Texture2D = preload("res://assets/card_ui/rune_covers/overframe.png")
const OVERFRAME_COVER_ORIGIN := Vector2(3, 2) # 附件中 23×23 覆盖圆的左上角，排除透明余边
const COVER_TEXTURE_PATHS: Array[String] = [
	"res://assets/card_ui/rune_covers/rarity_i.png",
	"res://assets/card_ui/rune_covers/rarity_ii.png",
	"res://assets/card_ui/rune_covers/rarity_iii.png",
	"res://assets/card_ui/rune_covers/rarity_iv.png",
	"res://assets/card_ui/rune_covers/rarity_v.png",
]

static var _cover_textures: Dictionary = {}
static var _opaque_pixel_count: int = -1
static var _cover_alpha_initialized: bool = false
static var _empty_mask_texture: ImageTexture
static var _empty_mask_materials: Dictionary = {}
static var _overframe_cover: AtlasTexture
static var _cover_alpha: PackedByteArray = PackedByteArray()


static func get_cover_texture(rarity: int) -> Texture2D:
	if rarity < 0 or rarity >= COVER_TEXTURE_PATHS.size():
		return null
	if not _cover_textures.has(rarity):
		_cover_textures[rarity] = load(COVER_TEXTURE_PATHS[rarity]) as Texture2D
	return _cover_textures[rarity] as Texture2D


static func get_overframe_cover_texture() -> Texture2D:
	if _overframe_cover == null:
		_overframe_cover = AtlasTexture.new()
		_overframe_cover.atlas = OVERFRAME_COVER_SOURCE
		_overframe_cover.region = Rect2(OVERFRAME_COVER_ORIGIN, Vector2(SIZE, SIZE))
		_overframe_cover.filter_clip = true
	return _overframe_cover


static func get_opaque_pixel_count() -> int:
	_initialize_cover_alpha()
	return _opaque_pixel_count


static func is_cover_pixel(pixel: Vector2i) -> bool:
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= SIZE or pixel.y >= SIZE:
		return false
	return is_mask_pixel(pixel * MASK_SCALE)


static func is_mask_pixel(pixel: Vector2i) -> bool:
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= MASK_SIZE or pixel.y >= MASK_SIZE:
		return false
	_initialize_cover_alpha()
	return not _cover_alpha.is_empty() and _cover_alpha[pixel.y * MASK_SIZE + pixel.x] != 0


static func _initialize_cover_alpha() -> void:
	if _cover_alpha_initialized:
		return
	_cover_alpha_initialized = true
	_opaque_pixel_count = 0
	# 导出包保存的是导入纹理；从 ResourceLoader 取得纹理像素，不能读磁盘原始 PNG。
	var texture := get_cover_texture(0)
	var image := texture.get_image() if texture != null else null
	if image != null and image.is_compressed():
		if image.decompress() != OK:
			push_error("符文覆盖纹理无法解压")
			return
	if image == null or image.get_size() != Vector2i(SIZE, SIZE):
		push_error("符文覆盖纹理必须提供23×23像素数据")
		return
	# 展开轮廓一次，透明角落仍按原画排除。显示用的贴图保持原尺寸。
	image.resize(MASK_SIZE, MASK_SIZE, Image.INTERPOLATE_NEAREST)
	_cover_alpha.resize(MASK_SIZE * MASK_SIZE)
	for y: int in MASK_SIZE:
		for x: int in MASK_SIZE:
			var opaque := image.get_pixel(x, y).a > 0.0
			_cover_alpha[y * MASK_SIZE + x] = 255 if opaque else 0
			if opaque:
				_opaque_pixel_count += 1


static func is_complete(scraped_pixel_count: int) -> bool:
	var count := get_opaque_pixel_count()
	return count > 0 and float(scraped_pixel_count) / float(count) >= SCRAPE_COMPLETE_RATIO


static func create_mask_image(scraped_bits: PackedByteArray, remaining: bool = false) -> Image:
	_initialize_cover_alpha()
	# 碎裂从完整轮廓扣掉刮痕，排除合成色快照四角的卡面背景。
	var pixels := _cover_alpha.duplicate() if remaining else PackedByteArray()
	pixels.resize(MASK_SIZE * MASK_SIZE)
	# 按字节展开，未刮的字节保持初始值。
	for byte_index: int in mini(scraped_bits.size(), ceili(float(pixels.size()) / 8.0)):
		var bits := int(scraped_bits[byte_index])
		if bits == 0:
			continue
		for bit: int in 8:
			var index := byte_index * 8 + bit
			if index < pixels.size() and not _cover_alpha.is_empty() and _cover_alpha[index] != 0 and (bits & (1 << bit)) != 0:
				pixels[index] = 0 if remaining else 255
	return Image.create_from_data(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_L8, pixels)


static func get_empty_mask_texture() -> ImageTexture:
	if _empty_mask_texture == null:
		_empty_mask_texture = ImageTexture.create_from_image(create_mask_image(PackedByteArray()))
	return _empty_mask_texture


static func create_mask_texture(scraped_bits: PackedByteArray) -> ImageTexture:
	for byte: int in scraped_bits:
		if byte != 0:
			return ImageTexture.create_from_image(create_mask_image(scraped_bits))
	return get_empty_mask_texture()


static func create_material(mask_texture: Texture2D, reveal_only: bool = false) -> ShaderMaterial:
	var is_empty_mask := mask_texture == get_empty_mask_texture()
	if is_empty_mask and _empty_mask_materials.has(reveal_only):
		return _empty_mask_materials[reveal_only] as ShaderMaterial
	var material := ShaderMaterial.new()
	material.shader = COVER_SHADER
	material.set_shader_parameter("scrape_mask", mask_texture)
	material.set_shader_parameter("reveal_only", reveal_only)
	if is_empty_mask:
		_empty_mask_materials[reveal_only] = material
	return material


static func create_overframe_cover_material(mask_texture: Texture2D, pointer_force: Vector2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = OVERFRAME_SHADER
	material.set_shader_parameter("scrape_mask", mask_texture)
	material.set_shader_parameter("pointer_force", pointer_force)
	return material
