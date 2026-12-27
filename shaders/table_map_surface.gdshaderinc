// 公共家具保留网格、木纹和顶点压暗，只在表面加入地图对应的沉积、嵌线和绒面织纹。
uniform int map_kind = 1; // 森林/矿脉/墓穴/部落，与 table_lighting.MAP_IDS 顺序一致
uniform float map_wet = 0.0; // 当前雨水、渗水或血雨的湿润程度
uniform vec2 map_center; // 原网格局部 XZ 中心，嵌纹不依赖屏幕缩放
uniform vec2 map_half_extent = vec2(1.0); // 原网格半宽与半深，用于保留中央读牌区

float table_grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 table_inlay(vec3 paint, vec2 p, bool fabric) {
	// 图案沿当前网格的四条边展开，中央读牌区域不叠符号；1 米仍对应 100 设计像素。
	vec2 delta = p - map_center;
	vec2 gap = max(vec2(0.0), map_half_extent - abs(delta)) * 100.0;
	float d = min(gap.x, gap.y);
	float along = floor((gap.x < gap.y ? delta.y : delta.x) * 100.0);
	float band = 1.0 - smoothstep(fabric ? 17.0 : 22.0, fabric ? 20.0 : 26.0, d);
	float mark = 0.0;
	vec3 ink = vec3(0.3);
	if (map_kind == 0) {
		// 连续林溪与成对叶脉，水线在长边不断开。
		float river = 7.0 + 2.1 * sin(along * 0.030) + 0.7 * sin(along * 0.097);
		float stream = 1.0 - smoothstep(0.7, 1.7, abs(d - river));
		float cell = mod(along + 22.0, 44.0) - 22.0;
		float leaf = 1.0 - smoothstep(0.7, 1.7, abs(abs(cell) * 0.52 + abs(d - 12.0) - 5.0));
		leaf *= 1.0 - smoothstep(8.0, 10.0, abs(cell));
		mark = max(stream * 0.75, leaf * 0.52);
		ink = mix(vec3(0.09, 0.24, 0.16), vec3(0.15, 0.47, 0.45), stream);
	} else if (map_kind == 1) {
		// 两根金属矿轨、枕木和外侧的锯齿矿纹，是嵌饰而非白天发光的矿石。
		float rails = 1.0 - smoothstep(0.6, 1.3, min(abs(d - 5.0), abs(d - 12.0)));
		float sleeper = (1.0 - smoothstep(1.0, 2.0, abs(mod(along + 12.0, 24.0) - 12.0))) * step(2.0, d) * (1.0 - step(15.0, d));
		float zigzag = abs(fract(along / 33.0) - 0.5) * 5.0;
		float crack = 1.0 - smoothstep(0.45, 1.2, abs(d - 17.5 + zigzag));
		mark = max(max(rails * 0.68, sleeper * 0.48), crack * 0.58);
		ink = mix(vec3(0.26, 0.31, 0.39), vec3(0.09, 0.32, 0.57), crack);
	} else if (map_kind == 2) {
		// 冥河曲线外侧留霜晶，暗绿水纹与浅霜形成两层。
		float river = 6.0 + 2.6 * sin(along * 0.025) + 0.6 * sin(along * 0.083);
		float water = 1.0 - smoothstep(1.2, 2.3, abs(d - river));
		vec2 frost = vec2(mod(along + 24.0, 48.0) - 24.0, d - 13.0);
		float branches = min(abs(frost.x), min(abs(frost.y - frost.x * 0.6), abs(frost.y + frost.x * 0.6)));
		float ice = (1.0 - smoothstep(0.4, 1.0, branches)) * (1.0 - smoothstep(4.0, 7.0, length(frost)));
		mark = max(water * 0.78, ice * 0.66);
		ink = mix(vec3(0.05, 0.18, 0.13), vec3(0.43, 0.61, 0.55), ice);
	} else {
		// 成对骨节、细骨轴与斜向刮痕，避免出现重复的方形红印。
		float cell = mod(along + 26.0, 52.0) - 26.0;
		float shaft = (1.0 - smoothstep(0.9, 1.6, abs(d - 8.0))) * (1.0 - step(10.0, abs(cell)));
		vec2 joint = vec2(abs(cell) - 10.0, abs(d - 8.0) - 1.5);
		float bone = max(shaft, 1.0 - smoothstep(1.2, 2.2, length(joint)));
		float scratch = (1.0 - smoothstep(0.5, 1.2, abs(cell - (d - 10.0) * 0.7 - 19.0))) * step(4.0, d) * (1.0 - step(16.0, d));
		mark = max(bone * 0.62, scratch * 0.48);
		ink = mix(vec3(0.45, 0.36, 0.22), vec3(0.17, 0.035, 0.025), scratch);
	}
	return mix(paint, ink, mark * band);
}

vec3 map_surface(vec3 paint, vec2 position, bool fabric) {
	vec2 p = floor(position * 80.0) / 80.0;
	float dust = table_grain(floor(p * 47.0));
	float line = sin(p.x * 3.2 + sin(p.y * 2.3) * 1.4);
	float deposit = smoothstep(0.26, 0.86, sin(p.x * 1.7) * sin(p.y * 2.6) + dust * 0.25);
	vec3 result = paint;
	if (map_kind == 0) {
		// 潮湿青苔与弯曲根脉的细嵌线，布面保留低对比的叶脉织纹。
		result = mix(paint * vec3(0.66, 0.99, 0.94), vec3(0.085, 0.20, 0.15), deposit * 0.36);
		float root = (1.0 - smoothstep(0.025, 0.065, abs(line))) * smoothstep(0.45, 0.85, dust);
		result = mix(result, vec3(0.18, 0.34, 0.27), root * 0.32);
	} else if (map_kind == 1) {
		// 矿尘、浅色石灰岩层与窄矿纹。上午、中午不发光，由地图负责真正矿体的灯光。
		result = mix(paint * vec3(0.76, 0.83, 1.03), vec3(0.23, 0.25, 0.31), deposit * 0.32);
		float vein = 1.0 - smoothstep(0.018, 0.048, abs(line + sin(p.y * 9.0) * 0.08));
		result = mix(result, vec3(0.31, 0.38, 0.48), vein * 0.47);
	} else if (map_kind == 2) {
		// 错缝石板接缝与磨损斑。缝隙实际压暗，避免只靠幽绿滤色。
		vec2 tile = p / vec2(0.88, 0.57);
		tile.x += mod(floor(tile.y), 2.0) * 0.5;
		vec2 edge = min(fract(tile), 1.0 - fract(tile));
		float joint = 1.0 - smoothstep(0.012, 0.035, min(edge.x, edge.y));
		result = mix(paint * vec3(0.67, 0.89, 0.77), vec3(0.13, 0.20, 0.17), deposit * 0.38);
		result *= 1.0 - joint * (fabric ? 0.17 : 0.46);
		result += vec3(0.07, 0.10, 0.07) * step(0.93, dust) * 0.24;
	} else {
		// 岩土磨蚀、黄草纤维和拖拽留下的断续暗红擦痕。
		result = mix(paint * vec3(1.08, 0.82, 0.57), vec3(0.33, 0.20, 0.095), deposit * 0.32);
		float drag_x = -0.8 + 0.07 * sin(p.y * 2.1) + 0.035 * sin(p.y * 5.7);
		float scar = (1.0 - smoothstep(0.018, 0.055, abs(p.x - drag_x))) * smoothstep(-2.5, -1.9, p.y) * (1.0 - smoothstep(0.3, 1.4, p.y));
		result = mix(result, vec3(0.22, 0.035, 0.025), scar * (0.16 + 0.15 * dust));
		result += vec3(0.17, 0.13, 0.035) * step(0.95, dust) * 0.23;
	}
	if (fabric) {
		// 阵营色从中间向两侧淡出。边沿的岩层和落光与箱沿相接，留空排兵区。
		vec2 rel = (p - map_center) / max(map_half_extent, vec2(.01));
		float shore = abs(rel.x) + .038*sin(p.y*3.7+p.x*2.0) + .012*sin(p.x*12.5+p.y*9.5);
		float bank = smoothstep(.50,1.03,shore);
		float shelves = smoothstep(.73,.75,shore) + smoothstep(.88,.90,shore);
		float beam = exp(-dot(rel*vec2(1.6,.64),rel*vec2(1.6,.64)));
		vec3 stone;
		vec3 bounce;
		if (map_kind == 0) {
			stone = vec3(.10,.35,.25);
			bounce = vec3(.15,.23,.072);
		} else if (map_kind == 1) {
			stone = vec3(.22,.26,.47);
			bounce = vec3(.28,.135,.069);
		} else if (map_kind == 2) {
			stone = vec3(.10,.30,.30);
			bounce = vec3(.034,.26,.195);
		} else {
			stone = vec3(.46,.245,.16);
			bounce = vec3(.33,.12,.03);
		}
		result = mix(result,stone*(.93 + .15*deposit),.38 + .40*bank);
		result *= .90 + .26*beam - .20*bank - .065*shelves;
		vec2 from_light = vec2(abs(rel.x),rel.y*sign(rel.x))-vec2(.76,.31);
		result += bounce * exp(-length(from_light*vec2(5.2,1.7))) * .66;
		float thread = mod(floor(p.x * 80.0) + floor(p.y * 80.0), 2.0);
		result *= 0.94 + thread * 0.06;
	}
	return table_inlay(result, p, fabric) * (1.0 - 0.09 * map_wet);
}
