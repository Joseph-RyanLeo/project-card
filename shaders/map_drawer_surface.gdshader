shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// UV按整抽屉逻辑像素/100写入；槽底另用UV2=每槽局部像素/100、COLOR.rg=槽宽高/512。
// 地层只出现在框体，每个槽内衬单独收边，不让抽屉级裂纹或皮革网格横穿十九格。
uniform int map_kind = 0; // 0森林、1矿脉、2墓穴、3部落，与公共地图次序一致
uniform int surface_kind = 0; // 0框体、1槽底、2槽壁、3把手；几何负责真正的槽深与轮廓
uniform float wetness = 0.0; // 由共享地图天气传入，只改变湿润材质，不另建光源
uniform float night_amount = 0.0; // 夜间只提高矿脉本色对比，亮度仍由真实灯光决定
uniform float seconds = 0.0; // 共用可见时钟，仅驱动冥河槽底的缓慢水波

// 加深真实侧切面，补足近俯视镜头下厚石边缘的可读性。
varying float drawer_facet;
void vertex() {
	drawer_facet = 0.73 + 0.27 * clamp(NORMAL.y, 0.0, 1.0);
}

vec2 drawer_hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float drawer_noise(vec2 p) {
	vec2 tile = floor(p);
	vec2 f = fract(p);
	vec2 blend = f * f * (3.0 - 2.0 * f);
	float a = drawer_hash(tile).x;
	float b = drawer_hash(tile + vec2(1.0, 0.0)).x;
	float c = drawer_hash(tile + vec2(0.0, 1.0)).x;
	float d = drawer_hash(tile + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, blend.x), mix(c, d, blend.x), blend.y);
}

float drawer_band(float distance_to_line, float half_width) {
	return 1.0 - smoothstep(half_width, half_width + 0.85, abs(distance_to_line));
}

vec3 forest_surface(vec2 p, bool wall, bool handle) {
	float broad = drawer_noise(p / vec2(48.0, 63.0));
	vec3 paint = mix(vec3(0.32, 0.215, 0.105), vec3(0.46, 0.335, 0.165), broad * 0.65);
	float grain = sin(p.x * 0.38 + sin(p.y / 24.0) * 0.65);
	paint += vec3(0.018, 0.014, 0.005) * grain;
	float moss = smoothstep(0.64, 0.84, drawer_noise((p+vec2(17.0,8.0))/34.0));
	paint = mix(paint, vec3(0.22,0.34,0.14), moss * 0.58);
	if (wall) paint *= 0.64;
	return paint;
}

vec3 mine_surface(vec2 p, bool wall, bool handle) {
	if (handle) return mix(vec3(0.19,0.23,0.30),vec3(0.39,0.44,0.51),drawer_noise(p/32.0)*0.55);
	// 钴蓝厚岩以大色块为主；倒角来自网格，不用满板裂纹冒充立体。
	float broad = drawer_noise((p+vec2(13.0,21.0))/vec2(63.0,54.0));
	vec3 paint = mix(vec3(0.19,0.25,0.43),vec3(0.31,0.39,0.60),broad * 0.80);
	paint += (drawer_noise(p/18.0)-0.5)*vec3(0.014,0.019,0.028);
	if (wall) paint *= 0.61;
	return paint;
}

vec3 tomb_surface(vec2 p, bool wall, bool handle) {
	float broad = drawer_noise((p+vec2(21.0,18.0))/vec2(57.0,69.0));
	vec3 paint = mix(vec3(0.12,0.25,0.205),vec3(0.245,0.40,0.32),broad*0.75);
	paint += (drawer_noise(p/21.0)-0.5)*vec3(0.012,0.018,0.014);
	if (handle) paint = vec3(0.30,0.39,0.29);
	if (wall) paint *= 0.61;
	return paint;
}

vec3 tribe_surface(vec2 p, bool wall, bool handle) {
	if (handle) return mix(vec3(0.66,0.53,0.32),vec3(0.88,0.79,0.57),drawer_noise(p/38.0)*0.70);
	float broad = drawer_noise((p+vec2(6.0,24.0))/vec2(61.0,57.0));
	vec3 paint = mix(vec3(0.55,0.255,0.10),vec3(0.76,0.44,0.21),broad*0.72);
	paint += (drawer_noise(p/19.0)-0.5)*vec3(0.020,0.012,0.008);
	if (wall) paint *= 0.64;
	return paint;
}

// 六边形按左右尖角、上下平边计算真实内沿距离；长槽与方座采用各自局部矩形边。
// 返回x为到边距离，y为沿该边的针脚坐标，避免在六边形槽内出现小矩形。
vec2 drawer_slot_edge(vec2 p, vec2 slot_size) {
	vec2 half_size = slot_size * 0.5;
	vec2 center_distance = abs(p - half_size);
	vec2 edge = half_size - center_distance;
	float ratio = slot_size.x / slot_size.y;
	bool hexagon = max(slot_size.x, slot_size.y) < 45.0 && ratio > 1.05 && ratio < 1.35;
	if (hexagon) {
		float slope = slot_size.x / (slot_size.y * 2.0);
		float diagonal = (half_size.x - center_distance.x - center_distance.y * slope) / sqrt(1.0 + slope * slope);
		return vec2(min(edge.y, diagonal), edge.y < diagonal ? p.x : p.y * 1.155);
	}
	return vec2(min(edge.x, edge.y), edge.x < edge.y ? p.y : p.x);
}

vec3 drawer_lining(vec2 global_pixel, vec2 slot_pixel, vec2 slot_size) {
	vec2 boundary = drawer_slot_edge(slot_pixel, slot_size);
	vec2 seed = drawer_hash(floor((global_pixel - slot_pixel) / 3.0) + vec2(7.0, 19.0));
	float fine = drawer_noise(slot_pixel / 5.0 + seed * 9.0) - 0.5;
	float contact = 1.0 - smoothstep(0.6, 2.2, boundary.x);
	vec3 paint;
	if (map_kind == 0) {
		// 每槽是一整片深土，仅边缘一圈零星暗苔，中心没有弯根或迷彩岛。
		paint = vec3(0.19, 0.135, 0.082) + fine * vec3(0.018, 0.014, 0.009);
		float moss = (1.0 - smoothstep(1.0, 3.1, boundary.x)) * smoothstep(0.56, 0.76, drawer_noise(slot_pixel / 7.0 + seed * 13.0));
		paint = mix(paint, vec3(0.13, 0.18, 0.115), moss * 0.40);
	} else if (map_kind == 1) {
		// 独立槽内只留深蓝矿砂和极少矿粒，矿层与贯穿裂纹都只属于框体。
		paint = vec3(0.105, 0.16, 0.28) + fine * vec3(0.012, 0.015, 0.018);
		vec2 grain_cell = floor(slot_pixel / vec2(5.0, 7.0));
		vec2 grain_at = mod(slot_pixel, vec2(5.0, 7.0)) - vec2(2.5, 3.5);
		float ore = step(0.965, drawer_hash(grain_cell + seed * 31.0).x) * (1.0 - smoothstep(0.35, 0.85, length(grain_at)));
		paint = mix(paint, vec3(0.25, 0.33, 0.39), ore * 0.55);
	} else if (map_kind == 2) {
		// 幽绿水面保持安静，少量细波和偶发的一片红花瓣不盖住格位轮廓。
		paint = vec3(0.055, 0.18, 0.13) + fine * vec3(0.008, 0.014, 0.010);
		float path = slot_pixel.y + sin(slot_pixel.x / 16.0 + seconds * 0.10) * 1.4 - seconds * 0.6 + seed.x * 28.0;
		float wave = drawer_band(mod(path, 28.0) - 14.0, 0.18);
		paint += vec3(0.012, 0.022, 0.018) * wave;
		vec2 petal_position = slot_size * (vec2(0.23) + seed * 0.54);
		vec2 petal_at = (slot_pixel - petal_position) / vec2(1.6, 0.85);
		float petal = step(0.84, seed.y) * (1.0 - smoothstep(0.68, 1.0, length(petal_at)));
		paint = mix(paint, vec3(0.34, 0.07, 0.065), petal * 0.72);
	} else {
		// 每一个长槽/六边槽各包一整块皮；细针脚只沿本槽内沿收口，不铺抽屉级皮格。
		float wear = drawer_noise(slot_pixel / vec2(21.0, 35.0) + seed * 7.0) - 0.5;
		paint = vec3(0.255, 0.145, 0.085) + wear * vec3(0.025, 0.018, 0.012) + fine * 0.008;
		float seam = drawer_band(boundary.x - 1.0, 0.25);
		float stitch = drawer_band(boundary.x - 2.3, 0.32) * (1.0 - smoothstep(1.8, 2.5, mod(boundary.y + seed.x * 6.0, 6.0)));
		paint = mix(paint, vec3(0.13, 0.065, 0.04), seam * 0.65);
		paint = mix(paint, vec3(0.49, 0.36, 0.20), stitch * 0.68);
	}
	return paint * (1.0 - contact * 0.13);
}

void fragment() {
	vec2 p = UV * 100.0;
	bool lining = surface_kind == 1;
	bool wall = surface_kind == 2;
	bool handle = surface_kind == 3;
	vec3 paint;
	float roughness = 0.94;
	float metal = 0.0;
	if (lining) {
		paint = drawer_lining(p, UV2 * 100.0, max(COLOR.rg * 512.0, vec2(4.0)));
		roughness = map_kind == 2 ? 0.46 : (map_kind == 3 ? 0.88 : 0.95);
	} else if (map_kind == 0) {
		paint = forest_surface(p, wall, handle);
	} else if (map_kind == 1) {
		paint = mine_surface(p, wall, handle);
		roughness = handle ? 0.42 : 0.88;
		metal = handle ? 0.78 : 0.04;
	} else if (map_kind == 2) {
		paint = tomb_surface(p, wall, handle);
		roughness = 0.89;
	} else {
		paint = tribe_surface(p, wall, handle);
		roughness = 0.93;
	}
	paint *= drawer_facet;
	float wet = clamp(wetness, 0.0, 1.0);
	paint *= 1.0 - wet * (lining && map_kind == 2 ? 0.045 : 0.13);
	// 与项目林地材质相同：Compatibility输出sRGB，其他渲染器需将调色盘转入线性空间。
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint, vec3(0.0)), vec3(2.2));
	ROUGHNESS = clamp(roughness - wet * 0.17, 0.20, 1.0);
	METALLIC = metal;
	SPECULAR = map_kind == 2 && lining ? 0.22 : 0.24;
	AO = wall ? 0.72 : 1.0;
}
