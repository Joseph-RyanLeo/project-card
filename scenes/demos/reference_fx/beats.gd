extends RefCounted

## 全场共用秒数。按时间直接取样，倒拖、单步、跳转都无需补发事件。
const LOOP := 5.6 # 一次完整演示的秒数，收尾留出余烬
const SWEEP := 0.50 # 近身回刃从脚下打开
const SURGE := 1.34 # 第一层蓝潮
const BREAK := 2.86 # 白浪撞开，珊瑚红尖柱随后升起
const FALL := 4.08 # 第一束金柱落地
const MARKS := [SWEEP - .27, SURGE - .10, FALL - .52] # 数字键回到各段起势
const CUES := [SWEEP + .17, BREAK, FALL] # 时间轴菱形标出主要亮点
const NAMES := ["回刃", "裂潮", "陨金"]
const STONES := [Vector3(-3.75,0,-.55), Vector3(-2.46,0,-2.89), Vector3(-.59,0,-3.37),
		Vector3(1.53,0,-3.42), Vector3(3.30,0,-1.64), Vector3(3.69,0,.91),
		Vector3(2.14,0,2.89), Vector3(.57,0,3.60), Vector3(-1.87,0,2.78),
		Vector3(-3.18,0,1.51)] # 固定的外围靶石，彼此错开距离
const STRIKES := [8, 4] # 两处金柱分别落在近、远两枚靶石上
const STAGGER := .087 # 第二柱比第一柱晚到的秒数


static func sweep_radius(t: float) -> float:
	var u := clampf((t - SWEEP) / .38, 0, 1)
	return .72 + 4.10 * u * (2.0 - u)


static func sweep_contact(i: int) -> float:
	# 反解回刃半径。不同位置各自受击，不等整圈扫完再一起闪。
	return SWEEP + .38 * (1.0 - sqrt(1.0 - (STONES[i].length() - .72) / 4.10))


static func tide_radius(t: float) -> float:
	# 两次水纹卷起，末段突然向外推，白闪晚于蓝面。
	var p := clampf((t - SURGE) / (BREAK - SURGE), 0, 1)
	return .55 + 2.68 * pow(p, .66) + 1.50 * smoothstep(.86, 1.0, p)


static func ember(t: float, i: int) -> Vector3:
	var a: float = -TAU * 2.0 * t / LOOP + [0.0, 1.64, 4.02][i]
	var r := 2.12 + .15 * sin(3.0 * a) + .58 * smoothstep(SURGE, BREAK, t) * (1.0 - smoothstep(BREAK, BREAK + .48, t))
	return Vector3(r * cos(a), .30 + .16 * sin(2.0 * a + i), r * sin(a))


static func after(age: float, life: float) -> float:
	return 0.0 if age < 0.0 else 1.0 - smoothstep(0.0, life, age)


static func fall_time(n: int) -> float:
	return FALL + n * STAGGER
