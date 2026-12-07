@tool
extends Resource

## 全局工艺风格参数；不属于卡牌属性或玩家存档。调整器保存后供真实卡面共用。
enum PokeVariant { RADIANT, REGULAR, COSMOS, REVERSE, AMAZING, RAINBOW }

const PATH := "res://resources/ui/card_finish_settings.tres"
const KEYS: Array[StringName] = [&"holographic", &"embossed", &"fractured"]
const FLASH_FIELDS: Array[String] = ["stripe_spacing", "stripe_width", "flash_intensity", "flash_angle_degrees", "flash_offset"]
const STARSAND_BACKGROUND_PATTERN := preload("res://assets/card_ui/starsand_background_pattern.png")
const FIELDS: Array[Dictionary] = [
	{"key": "stripe_spacing", "group": "闪纹", "label": "闪纹数量／密度", "min": 1.0, "max": 50.0, "step": 0.5, "help": "越大闪纹越密；银闪、金闪、彩闪共同使用。"},
	{"key": "flash_offset", "group": "闪纹", "label": "闪纹位置", "min": -1.0, "max": 1.0, "step": 0.01, "help": "平移整组闪纹；1为一个重复周期。"},
	{"key": "stripe_width", "group": "闪纹", "label": "闪纹锐度", "min": 1.0, "max": 20.0, "step": 0.5, "help": "越大光带越窄，越小越宽。"},
	{"key": "flash_intensity", "group": "闪纹", "label": "闪纹亮度", "min": 0.0, "max": 2.0, "step": 0.01},
	{"key": "flash_angle_degrees", "group": "闪纹", "label": "默认反光方向", "min": 0.0, "max": 360.0, "step": 1.0, "help": "未指向卡牌时的默认方向；指向后仍随鼠标转动。"},
	{"key": "foil_shade_strength", "group": "闪纹", "label": "随鼠标明暗强度", "min": 0.0, "max": 1.0, "step": 0.05, "help": "所有特殊卡面／卡图共用：居中较暗、边缘较亮，鼠标附近局部更亮。"},
	{"key": "holographic_strength", "group": "全息", "label": "反光强度", "min": 0.0, "max": 1.5, "step": 0.05},
	{"key": "holographic_depth", "group": "全息", "label": "前后景深", "min": 0.0, "max": 5.0, "step": 0.25},
	{"key": "holographic_density", "group": "全息", "label": "纹理密度", "min": 5.0, "max": 90.0, "step": 1.0},
	{"key": "embossed_strength", "group": "法线", "label": "反光强度", "min": 0.0, "max": 1.5, "step": 0.05},
	{"key": "embossed_density", "group": "法线", "label": "细纹密度", "min": 5.0, "max": 90.0, "step": 1.0},
	{"key": "fractured_strength", "group": "碎闪", "label": "反光强度", "min": 0.0, "max": 1.5, "step": 0.05},
	{"key": "fractured_brightness", "group": "碎闪", "label": "明度", "min": 0.0, "max": 1.0, "step": 0.01, "help": "同时调节碎片高光和背景、卡框的白色闪纹，1为原亮度。"},
	{"key": "fractured_saturation", "group": "碎闪", "label": "饱和度", "min": 0.0, "max": 1.0, "step": 0.01, "help": "越高，晶片反光混入的白色越少，颜色越浓。"},
	{"key": "fractured_hue_degrees", "group": "碎闪", "label": "色相（°）", "min": -180.0, "max": 180.0, "step": 1.0, "help": "沿色环旋转所有晶片的颜色。左右拖动可比较粉色偏红或偏紫的效果。"},
	{"key": "fractured_density", "group": "碎闪", "label": "晶片密度", "min": 5.0, "max": 90.0, "step": 1.0, "help": "越大晶片越细，越小显示更大块的镜碎。"},
	{"key": "frosted_strength", "group": "磨砂闪", "label": "膜层反光强度", "min": 0.0, "max": 1.5, "step": 0.05, "help": "新工艺的珠光膜反射，独立于停用的旧磨砂。"},
	{"key": "frosted_density", "group": "磨砂闪", "label": "细闪颗粒密度", "min": 40.0, "max": 240.0, "step": 2, "help": "越大颗粒越细；颗粒固定在卡面，不随时间跳动。"},
	{"key": "frosted_detail", "group": "磨砂闪", "label": "细闪颗粒强度", "min": 0.0, "max": 1.0, "step": 0.05, "help": "控制磨砂颗粒的整体反光强度，不改变形状和密度。"},
	{"key": "frosted_shadow_visibility", "group": "磨砂闪", "label": "暗处颗粒可见度", "min": 0.0, "max": 1.0, "step": 0.05, "help": "0＝暗处不显示颗粒，1＝暗处和亮处同样明显。只影响颗粒，不调暗卡图或光带。"},
	{"key": "fingerprint_strength", "group": "指纹闪", "label": "刻纹反光强度", "min": 0.0, "max": 1.5, "step": 0.05, "help": ""},
	{"key": "fingerprint_density", "group": "指纹闪", "label": "曲纹密度", "min": 20.0, "max": 180.0, "step": 2, "help": "越大曲纹越细密。"},
	{"key": "fingerprint_detail", "group": "指纹闪", "label": "曲纹弯曲程度", "min": 0.0, "max": 2.0, "step": 0.05, "help": "人物统一使用连续弧纹，背景使用独立的放射交织纹。"},
	{"key": "fingerprint_angle", "group": "指纹闪", "label": "刻纹整体方向", "min": -180.0, "max": 180.0, "step": 1, "help": "旋转固定刻纹，不改变鼠标检视方向。"},
	{"key": "fingerprint_iridescence", "group": "指纹闪", "label": "虹彩比例", "min": 0.0, "max": 1.0, "step": 0.05, "help": ""},
	{"key": "starsand_strength", "group": "星砂闪", "label": "抖动底膜亮度", "min": 0.0, "max": 1.0, "step": 0.05, "help": "调节扫过卡面的彩光强度，0可单独观察星砂。"},
	{"key": "starsand_saturation", "group": "星砂闪", "label": "荧光饱和度", "min": 0.0, "max": 1.0, "step": 0.05, "help": "同时调节底膜光束和星砂的荧光颜色，0为白光。"},
	{"key": "starsand_painted_mix", "group": "星砂闪", "label": "手绘底材纹样", "min": 0.0, "max": 1.0, "step": 0.05, "help": "0用原抖动，1用手绘纹样的透明度决定背景、卡框和名牌哪里反光。"},
	{"key": "starsand_pattern_contrast", "group": "星砂闪", "label": "底膜纹路对比", "min": 0.0, "max": 1.0, "step": 0.05, "help": "0为平滑反光，1为按覆盖率逐个点亮像素。"},
	{"key": "starsand_edge_coverage", "group": "星砂闪", "label": "光带边缘覆盖率", "min": 0.0, "max": 1.0, "step": 0.05, "help": "调节光带柔边有多少像素反光，最外缘继续渐隐。"},
	{"key": "starsand_core_coverage", "group": "星砂闪", "label": "光带核心覆盖率", "min": 0.0, "max": 1.0, "step": 0.05, "help": "调节光带中心点亮的像素数量；4× 手绘纹样用平方曲线控制亮点密度。"},
	{"key": "starsand_band_angle", "group": "星砂闪", "label": "光带基础角度（°）", "min": 0.0, "max": 180.0, "step": 1.0, "help": "90°时光带垂直于卡心到鼠标的连线，偏离90°可让光带斜过鼠标。"},
	{"key": "starsand_band_core", "group": "星砂闪", "label": "光带核心半宽", "min": 0.0, "max": 0.50, "step": 0.005, "help": "核心区的半宽，占卡牌宽度的比例。"},
	{"key": "starsand_band_feather", "group": "星砂闪", "label": "光带柔边宽度", "min": 0.01, "max": 0.60, "step": 0.005, "help": "从核心的一侧过渡到无反光的距离，占卡牌宽度的比例。"},
	{"key": "starsand_travel_x", "group": "星砂闪", "label": "左右倾斜扫光距离", "min": -1.0, "max": 1.0, "step": 0.01, "help": "左右倾斜对光带位移的影响，负值使光带反向移动。"},
	{"key": "starsand_travel_y", "group": "星砂闪", "label": "上下倾斜扫光距离", "min": -1.0, "max": 1.0, "step": 0.01, "help": "上下倾斜对光带位移的影响，负值让光带随鼠标向同一侧移动。"},
	{"key": "starsand_rest_light", "group": "星砂闪", "label": "正视反光比例", "min": 0.0, "max": 1.0, "step": 0.05, "help": "卡面正对玩家时的光带亮度，占倾斜满亮时的比例。"},
	{"key": "starsand_ambient", "group": "星砂闪", "label": "外围纹路反光", "min": 0.0, "max": 0.50, "step": 0.01, "help": "主光带外的底纹也随倾斜变色。0 关闭这层弱反光。"},
	{"key": "starsand_full_tilt", "group": "星砂闪", "label": "光带满亮倾斜量", "min": 0.05, "max": 1.0, "step": 0.05, "help": "值越小，轻微倾斜越容易达到最大反光。"},
	{"key": "starsand_density", "group": "星砂闪", "label": "星砂密度", "min": 0.0, "max": 1.0, "step": 0.05, "help": "控制固定在卡面上的星砂数量。"},
	{"key": "starsand_core_density", "group": "星砂闪", "label": "光带中心点阵", "min": 0.0, "max": 1.0, "step": 0.05, "help": "调节检视时核心切到 4× 手绘纹样的程度，使用程序抖动时控制核心点阵。"},
	{"key": "starsand_grain_size", "group": "星砂闪", "label": "星砂基准大小（px）", "min": 0.5, "max": 2.5, "step": 0.25, "help": "以卡面原生像素为单位调节颗粒宽度，颗粒中心固定。"},
	{"key": "starsand_size_variation", "group": "星砂闪", "label": "星砂大小差异", "min": 0.0, "max": 1.0, "step": 0.05, "help": "越大，细点与大块并存得越明显。"},
	{"key": "starsand_detail", "group": "星砂闪", "label": "星砂亮度", "min": 0.0, "max": 1.0, "step": 0.05, "help": "调节颗粒转到反光角度时的亮度，0可单独观察抖动底膜。"},
	{"key": "starsand_bright_fraction", "group": "星砂闪", "label": "高亮星砂比例", "min": 0.0, "max": 1.0, "step": 0.02, "help": "多少星砂具备更强的反光峰值。"},
	{"key": "starsand_grain_response", "group": "星砂闪", "label": "星砂受光范围", "min": 0.15, "max": 0.90, "step": 0.01, "help": "越大，单颗星砂在更多角度都能亮起。"},
	{"key": "poke_strength", "group": "Poke 闪", "label": "彩箔亮度", "min": 0.0, "max": 1.0, "step": 0.05},
	{"key": "poke_band_width", "group": "Poke 闪", "label": "彩箔光带宽度", "min": 0.08, "max": 0.70, "step": 0.01, "help": "光带两侧降到半亮处之间的宽度，以卡牌宽度的比例表示。"},
	{"key": "poke_saturation", "group": "Poke 闪", "label": "彩箔饱和度", "min": 0.0, "max": 1.0, "step": 0.05},
	{"key": "poke_density", "group": "Poke 闪", "label": "纹理密度", "min": 8.0, "max": 48.0, "step": 1.0},
	{"key": "poke_detail", "group": "Poke 闪", "label": "纹理对比", "min": 0.0, "max": 1.0, "step": 0.05},
	{"key": "poke_glare", "group": "Poke 闪", "label": "跟随柔光亮度", "min": 0.0, "max": 1.0, "step": 0.01, "help": "调节鼠标附近的镜面反光。分层款式同时控制亮斑与外围压暗，0 可单独看彩箔。"},
	{"key": "poke_regular_angle", "group": "Poke 闪", "variant": PokeVariant.REGULAR, "label": "细条纹角度（°）", "min": 0.0, "max": 180.0, "step": 1.0, "help": "0° 为竖纹，90° 为横纹。两组条纹保留角度差。"},
	{"key": "poke_regular_spacing", "group": "Poke 闪", "variant": PokeVariant.REGULAR, "label": "细条纹间距（px）", "min": 2.0, "max": 16.0, "step": 0.25, "help": "主条纹间距。副条纹间距由纹理密度决定。"},
	{"key": "poke_regular_travel", "group": "Poke 闪", "variant": PokeVariant.REGULAR, "label": "细条纹移动幅度", "min": 0.0, "max": 0.60, "step": 0.01, "help": "鼠标带动两组细纹和显影区域平移的幅度。0 固定箔层位置。"},
	{"key": "poke_cosmos_far_size", "group": "Poke 闪", "variant": PokeVariant.COSMOS, "label": "远层星点大小（px）", "min": 0.5, "max": 4.0, "step": 0.25},
	{"key": "poke_cosmos_far_light", "group": "Poke 闪", "variant": PokeVariant.COSMOS, "label": "远层星点亮度", "min": 0.0, "max": 1.0, "step": 0.05},
	{"key": "poke_cosmos_mid_size", "group": "Poke 闪", "variant": PokeVariant.COSMOS, "label": "中层星点大小（px）", "min": 0.5, "max": 4.0, "step": 0.25},
	{"key": "poke_cosmos_mid_light", "group": "Poke 闪", "variant": PokeVariant.COSMOS, "label": "中层星点亮度", "min": 0.0, "max": 1.0, "step": 0.05},
	{"key": "poke_cosmos_near_size", "group": "Poke 闪", "variant": PokeVariant.COSMOS, "label": "近层星点大小（px）", "min": 0.5, "max": 4.0, "step": 0.25},
	{"key": "poke_cosmos_near_light", "group": "Poke 闪", "variant": PokeVariant.COSMOS, "label": "近层星点亮度", "min": 0.0, "max": 1.0, "step": 0.05},
	{"key": "poke_rainbow_grain_size", "group": "Poke 闪", "variant": PokeVariant.RAINBOW, "label": "细闪颗粒大小（px）", "min": 1.0, "max": 4.0, "step": 1.0},
	{"key": "poke_rainbow_grain_color", "group": "Poke 闪", "variant": PokeVariant.RAINBOW, "label": "细闪颗粒颜色", "color": true},
]
@export_range(1.0, 50.0, 0.5) var stripe_spacing := 14.0 # 全卡牌闪纹密度；越大光带越多
@export_range(-1.0, 1.0, 0.01) var flash_offset := 0.0 # 全卡牌闪纹平移相位；1为一个重复周期
@export_range(1.0, 20.0, 0.5) var stripe_width := 10.0 # 全卡牌光带锐度；越大越窄
@export_range(0.0, 2.0, 0.01) var flash_intensity := 0.2 # 全卡牌光带亮度
@export_range(0.0, 360.0, 1.0) var flash_angle_degrees := 50.0 # 静置默认光带方向
@export_range(0.0, 1.0, 0.05) var foil_matte_strength := 0.6 # 暂存旧磨砂强度；当前停用，不参与渲染
@export_range(0.25, 6.0, 0.25) var foil_matte_grain_size := 0.75 # 暂存旧颗粒大小；当前停用，不参与渲染
@export_range(0.0, 1.0, 0.05) var foil_matte_density := 0.75 # 暂存旧颗粒密度；当前停用，不参与渲染
@export_range(0.0, 1.0, 0.05) var foil_shade_strength := 0.45 # 所有特殊卡面与卡图共用的鼠标柔光幅度
@export_range(0.0, 1.5, 0.05) var holographic_strength := 0.75 # 全息虹彩与压纹的反光强度
@export_range(0.0, 5.0, 0.25) var holographic_depth := 2.5 # 全息人物和背景的前后层距
@export_range(5.0, 90.0, 1.0) var holographic_density := 32.0 # 全息压纹密度
@export_range(0.0, 1.5, 0.05) var embossed_strength := 0.75 # 法线浮雕的反光强度
@export_range(5.0, 90.0, 1.0) var embossed_density := 32.0 # 法线浮雕细纹密度
@export_range(0.0, 1.5, 0.05) var fractured_strength := 0.75 # 碎闪晶片的反光强度
@export_range(0.0, 1.0, 0.01) var fractured_brightness := 0.55 # 碎闪晶片高光与白色闪纹的明度倍率
@export_range(0.0, 1.0, 0.01) var fractured_saturation := 0.55 # 碎闪晶片彩色反光相对白光的比例
@export_range(-180.0, 180.0, 1.0) var fractured_hue_degrees := 0.0 # 碎闪晶片整体色相旋转角度
@export_range(5.0, 90.0, 1.0) var fractured_density := 15.0 # 碎闪晶片密度；15显示更大块镜碎

@export_range(0.0, 1.5, 0.05) var frosted_strength := 0.8 # 磨砂闪：膜层反光强度
@export_range(40.0, 240.0, 2) var frosted_density := 140.0 # 磨砂闪：细闪颗粒密度
@export_range(0.0, 1.0, 0.05) var frosted_detail := 0.65 # 磨砂闪：细闪颗粒的整体强度
@export_range(0.0, 1.0, 0.05) var frosted_shadow_visibility := 0.20 # 磨砂闪：未受光处保留的颗粒强度比例
@export_range(0.0, 1.5, 0.05) var fingerprint_strength := 0.85 # 指纹闪：刻纹反光强度
@export_range(20.0, 180.0, 2) var fingerprint_density := 100.0 # 指纹闪：曲纹密度
@export_range(0.0, 2.0, 0.05) var fingerprint_detail := 0.85 # 指纹闪：曲纹弯曲程度
@export_range(-180.0, 180.0, 1) var fingerprint_angle := 0.0 # 指纹闪：刻纹整体方向
@export_range(0.0, 1.0, 0.05) var fingerprint_iridescence := 0.85 # 指纹闪：虹彩比例
@export_range(0.0, 1.0, 0.05) var starsand_strength := 0.60 # 星砂闪试样：带有序抖动的底膜亮度
@export_range(0.0, 1.0, 0.05) var starsand_saturation := 0.95 # 底膜光带与星砂的荧光饱和度
@export_range(0.0, 1.0, 0.05) var starsand_painted_mix := 1.0 # 卡面底材使用手绘纹样的比例
@export_range(0.0, 1.0, 0.05) var starsand_pattern_contrast := 0.70 # 星砂闪试样：受光区的像素纹路对比
@export_range(0.0, 1.0, 0.05) var starsand_edge_coverage := 0.25 # 光带柔边的亮像素占比
@export_range(0.0, 1.0, 0.05) var starsand_core_coverage := 0.75 # 光带核心的亮像素占比
@export_range(0.0, 180.0, 1.0) var starsand_band_angle := 73.0 # 光带跟随前的基础角度，90°垂直于鼠标指向
@export_range(0.0, 0.50, 0.005) var starsand_band_core := 0.075 # 核心半宽，以卡牌宽度为单位
@export_range(0.01, 0.60, 0.005) var starsand_band_feather := 0.20 # 核心每侧的柔边宽度
@export_range(-1.0, 1.0, 0.01) var starsand_travel_x := 0.42 # 左右倾斜时光带沿法线的扫动距离
@export_range(-1.0, 1.0, 0.01) var starsand_travel_y := -0.30 # 上下倾斜时光带的纵向扫动距离，负值表示同向
@export_range(0.0, 1.0, 0.05) var starsand_rest_light := 0.40 # 正视反光相对满亮的比例
@export_range(0.0, 0.50, 0.01) var starsand_ambient := 0.19 # 光带外围保留的低亮度彩色反光
@export_range(0.05, 1.0, 0.05) var starsand_full_tilt := 0.55 # 光带达到最高反光所需的归一化倾斜量
@export_range(0.0, 1.0, 0.05) var starsand_density := 0.45 # 星砂闪试样：细砂落在格子里的比例
@export_range(0.0, 1.0, 0.05) var starsand_core_density := 0.75 # 光带中心用细密点阵替代星砂的程度
@export_range(0.5, 2.5, 0.25) var starsand_grain_size := 1.5 # 星砂基准宽度，单位为卡面原生像素
@export_range(0.0, 1.0, 0.05) var starsand_size_variation := 0.85 # 星砂尺寸的混合幅度
@export_range(0.0, 1.0, 0.05) var starsand_detail := 0.55 # 星砂闪试样：对准反射角度的星砂亮度
@export_range(0.0, 1.0, 0.02) var starsand_bright_fraction := 0.22 # 具备强高光的星砂占比
@export_range(0.15, 0.90, 0.01) var starsand_grain_response := 0.44 # 单颗星砂可见反光的倾斜范围
@export var starsand_background_pattern_4x: Texture2D # 检视光带核心的 396×544 手绘透明纹样
@export_range(0.0, 1.0, 0.05) var poke_strength := 0.75 # Poke 闪整体反射强度
@export_range(0.08, 0.70, 0.01) var poke_band_width := 0.36 # 彩箔光带的半亮全宽，以卡牌宽度为单位
@export_range(0.0, 1.0, 0.05) var poke_saturation := 0.90 # Poke 闪彩箔的颜色饱和度
@export_range(8.0, 48.0, 1.0) var poke_density := 34.0 # 纹理在卡面上的重复密度
@export_range(0.0, 1.0, 0.05) var poke_detail := 0.65 # 纹理带来的亮度与色相差异
@export_range(0.0, 1.0, 0.01) var poke_glare := 0.52 # 鼠标指向处的镜面柔光强度
@export_range(0.0, 180.0, 1.0) var poke_regular_angle := 8.0 # 细纹相对竖直的角度
@export_range(2.0, 16.0, 0.25) var poke_regular_spacing := 3.75 # 主细纹之间的原生像素距离
@export_range(0.0, 0.60, 0.01) var poke_regular_travel := 0.20 # 细纹和光带随鼠标平移的幅度
@export_range(0.5, 4.0, 0.25) var poke_cosmos_far_size := 0.75 # 远层星点直径，单位为原生像素
@export_range(0.0, 1.0, 0.05) var poke_cosmos_far_light := 0.30 # 远层星点亮度
@export_range(0.5, 4.0, 0.25) var poke_cosmos_mid_size := 1.50 # 中层星点直径，单位为原生像素
@export_range(0.0, 1.0, 0.05) var poke_cosmos_mid_light := 0.50 # 中层星点亮度
@export_range(0.5, 4.0, 0.25) var poke_cosmos_near_size := 2.50 # 近层星点直径，单位为原生像素
@export_range(0.0, 1.0, 0.05) var poke_cosmos_near_light := 0.75 # 近层星点亮度
@export_range(1.0, 4.0, 1.0) var poke_rainbow_grain_size := 1.0 # 每颗浅彩细闪的像素格宽度
@export var poke_rainbow_grain_color := Color(0.97, 0.93, 1.0) # 加在浅彩箔上的颗粒反光色

# 选择仅作用于当前调整器草稿，数值参数继续走已有的资源保存流程。
var poke_variant: int = PokeVariant.RADIANT


func parameters(key: StringName) -> Vector3:
	match key:
		&"holographic": return Vector3(holographic_strength, holographic_depth, holographic_density)
		&"embossed": return Vector3(embossed_strength, 2.5, embossed_density)
		&"fractured": return Vector3(fractured_strength, 2.5, fractured_density)
	return Vector3(0.75, 2.5, 32.0)

func set_parameters(key: StringName, value: Vector3) -> void:
	if not value.is_finite(): return
	var strength := clampf(snappedf(value.x, 0.05), 0.0, 1.5)
	var depth := clampf(snappedf(value.y, 0.25), 0.0, 5.0)
	var density := clampf(roundf(value.z), 5.0, 90.0)
	match key:
		&"holographic":
			holographic_strength = strength
			holographic_depth = depth
			holographic_density = density
		&"embossed":
			embossed_strength = strength
			embossed_density = density
		&"fractured":
			fractured_strength = strength
			fractured_density = density


func apply_flash(material: ShaderMaterial, brightness: float = 1.0) -> void:
	for key: String in FLASH_FIELDS:
		material.set_shader_parameter(key, flash_intensity * brightness if key == "flash_intensity" else get(key))


func apply_fractured_color(material: ShaderMaterial) -> void:
	material.set_shader_parameter("fractured_brightness", fractured_brightness)
	material.set_shader_parameter("fractured_saturation", fractured_saturation)
	material.set_shader_parameter("fractured_hue_degrees", fractured_hue_degrees)


func copy_values(source: Resource) -> void:
	for field: Dictionary in FIELDS: set(field.key, source.get(field.key))


func set_value(key: String, value: Variant) -> void:
	for field: Dictionary in FIELDS:
		if field.key != key: continue
		if field.get("color", false):
			if value is Color: set(key, value)
		elif (value is float or value is int) and is_finite(float(value)):
			set(key, clampf(snappedf(float(value), float(field.step)), float(field.min), float(field.max)))
		return


func apply_film(material: ShaderMaterial, key: StringName, use_inspection_pattern: bool = false) -> void:
	var kind := 0
	match key:
		&"frosted": kind = 1
		&"fingerprint": kind = 2
		&"starsand": kind = 3
		&"poke": kind = 4
	material.set_shader_parameter("film_kind", kind)
	if kind == 0: return
	for suffix: String in ["strength", "density", "detail"]:
		material.set_shader_parameter("film_" + suffix, get(String(key) + "_" + suffix))
	material.set_shader_parameter("film_angle", fingerprint_angle if kind == 2 else 0.0)
	if kind == 1: material.set_shader_parameter("frosted_shadow_visibility", frosted_shadow_visibility)
	if kind == 2: material.set_shader_parameter("film_iridescence", fingerprint_iridescence)
	if kind == 4:
		material.set_shader_parameter("poke_variant", poke_variant)
		for field: Dictionary in FIELDS:
			var setting: String = field.key
			if field.group == "Poke 闪" and field.get("variant", poke_variant) == poke_variant and setting not in ["poke_strength", "poke_density", "poke_detail"]:
				material.set_shader_parameter(setting, get(setting))
	if kind == 3:
		material.set_shader_parameter("starsand_background_pattern", STARSAND_BACKGROUND_PATTERN)
		var has_4x_pattern := (
			use_inspection_pattern and starsand_background_pattern_4x != null
			and starsand_background_pattern_4x.get_size() == STARSAND_BACKGROUND_PATTERN.get_size() * 4.0
		)
		material.set_shader_parameter("starsand_use_pattern_4x", has_4x_pattern)
		material.set_shader_parameter("starsand_pattern_4x", starsand_background_pattern_4x if has_4x_pattern else null)
		for field: Dictionary in FIELDS:
			var setting: String = field.key
			if field.group == "星砂闪" and setting not in ["starsand_strength", "starsand_density", "starsand_detail"]:
				material.set_shader_parameter(setting, get(setting))
