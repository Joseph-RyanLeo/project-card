shader_type canvas_item;
render_mode unshaded;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float visual_age = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform bool near_layer = false;
uniform float settled : hint_range(0.0, 1.0) = 0.0; // 扫过之后余雾逐渐铺开的程度
uniform vec4 wind_bands[2]; // 每团风带的当前前缘、垂直中心、半宽、扫场进度
uniform vec2 board_size = vec2(1280.0, 720.0);
uniform float pixel_size : hint_range(1.0, 8.0, 1.0) = 3.0; // 雾带的逻辑像素格大小
uniform vec4 far_tint : source_color = vec4(0.43, 0.48, 0.77, 1.0); // 后层浓雾的蓝紫底色
uniform vec4 near_tint : source_color = vec4(0.42, 0.57, 0.85, 1.0); // 前层薄雾的青蓝底色
uniform vec4 storm_tint : source_color; // 与空气微粒共用的风暴青色，由战斗脚本设定
uniform float far_sweep_opacity : hint_range(0.0, 1.0) = 0.58; // 后层浓雾扫场时的不透明度上限
uniform float near_sweep_opacity : hint_range(0.0, 1.0) = 0.35; // 前层风带扫场时的不透明度上限
uniform float far_settled_opacity : hint_range(0.0, 1.0) = 0.44; // 扫场后留在卡牌下方的雾量
uniform float near_settled_opacity : hint_range(0.0, 1.0) = 0.25; // 扫场后留在卡牌上方的薄雾量
uniform vec2 far_drift = vec2(0.19, -0.053); // 后雾每战斗秒的水平及垂直移动量，按画布比例
uniform vec2 near_drift = vec2(0.28, 0.072); // 前雾每战斗秒的水平及垂直移动量，按画布比例
uniform float wind_travel = 1.98; // 单团风带从屏外扫过整张画布的总距离
uniform float strand_radius = 5.8; // 细风丝的像素半宽
uniform float veil_radius = 16.0; // 较淡风纱的像素半宽
uniform float trail_length = 0.32; // 风丝充分拉开后的最大长度，按画布宽度比例
uniform float trail_bend = 0.036; // 风丝曲线的上下偏移，按画布高度比例

vec2 gradient_at(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.xx + p.yz) * p.zy) * 2.0 - 1.0;
}

float perlin(vec2 position) {
	vec2 cell = floor(position);
	vec2 f = fract(position);
	vec2 weight = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float bottom = mix(dot(gradient_at(cell), f), dot(gradient_at(cell + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), weight.x);
	float top = mix(dot(gradient_at(cell + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)), dot(gradient_at(cell + 1.0), f - 1.0), weight.x);
	return clamp(0.5 + mix(bottom, top, weight.y) * 1.12, 0.0, 1.0);
}

float rolling_fog(vec2 p, float age) {
	// 两个方向的噪声持续扭曲采样点，让云纹自己翻卷变形。
	vec2 warp = vec2(
		perlin(p * 0.55 + vec2(9.1 + age * 0.58, -age * 0.8)),
		perlin(p * 0.62 + vec2(-age * 0.43, 18.2 + age * 0.66))
	) - 0.5;
	vec2 curled = p + warp * vec2(1.65, 2.25);
	return mix(perlin(curled), perlin(curled * 1.83 + vec2(-age * 0.43, age * 0.24 + 7.7)), 0.25);
}

float wind_trail(vec2 uv, vec4 band, vec4 timing, float phase, float radius) {
	float age = band.w - timing.x;
	float lifetime = smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.72, 0.97, band.w));
	if (lifetime <= 0.0) {
		return 0.0;
	}
	float head = band.x + (age * timing.z - band.w) * wind_travel;
	float along = head - uv.x;
	float length_limit = trail_length * timing.w;
	float length_now = min(age * wind_travel * timing.z, length_limit);
	if (along <= 0.0 || along >= length_now) {
		return 0.0;
	}
	// 每个横向采样位置回看风丝头部曾经过的曲线位置，头和尾沿同一条轨迹连接。
	float sample_age = age - along / (wind_travel * timing.z);
	float curve = sin(sample_age * 12.0 + phase) * 0.66 + sin(sample_age * 23.0 + phase * 0.71) * 0.34;
	float center = band.y + timing.y * band.z + curve * trail_bend;
	float across = abs(uv.y - center) * board_size.y;
	float trail_position = along / length_now;
	float width = radius * (0.84 + 0.16 * sin(PI * trail_position));
	float cross_section = 1.0 - smoothstep(width * 0.28, width, across);
	float ends = smoothstep(0.0, 0.13, trail_position) * (1.0 - smoothstep(0.48, 1.0, trail_position));
	return cross_section * ends * lifetime;
}

void fragment() {
	vec2 uv = (floor(UV * board_size / pixel_size) + 0.5) * pixel_size / board_size;
	float edges = smoothstep(0.0, 0.055, uv.y) * (1.0 - smoothstep(0.945, 1.0, uv.y));
	float phase = near_layer ? 19.3 : 4.4;
	vec2 drift = near_layer ? near_drift : far_drift;
	float billow = perlin(vec2(uv.y * 4.4 + phase, visual_age * 1.48)) - 0.5;
	float wake = 0.0;
	float sweep_density = 0.0;
	float strands = 0.0;
	if (settled < 1.0) {
		for (int i = 0; i < 2; i++) {
			vec4 band = wind_bands[i];
			float lane_y = uv.y + billow * 0.16;
			float lane_distance = abs(lane_y - band.y) / band.z;
			float curved_front = band.x + (uv.y - band.y) * 0.29 + billow * 0.17;
			float distance = curved_front - uv.x;
			// 各风带各自留下淡雾，前后层和上下雾团都不会一起铺满一列。
			float wake_width = 1.0 - smoothstep(0.34, 1.38, lane_distance);
			wake = max(wake, wake_width * smoothstep(0.025, 0.24, distance));
			if (progress >= 1.0 || abs(uv.y - band.y) > band.z * 0.5) {
				continue;
			}
			float seed = phase + float(i) * 3.67;
			// 每组风丝以不同高度、延迟、速度和长度扫过，风纱在后面慢一些。
			float first = wind_trail(uv, band, vec4(0.01, -0.10, 1.03, 1.0), seed, strand_radius);
			float second = wind_trail(uv, band, vec4(0.055, 0.13, 0.97, 0.74), seed + 2.8, strand_radius * 0.67);
			float veil = wind_trail(uv, band, vec4(0.08, 0.012, 0.94, 1.12), seed + 1.4, veil_radius);
			float lines = max(first, second * 0.68);
			float wind = max(lines, veil * 0.28);
			strands = max(strands, lines);
			sweep_density = max(sweep_density, wind * (near_layer ? near_sweep_opacity : far_sweep_opacity));
		}
	}
	float lingering = 0.0;
	float fog_cyan = 0.0;
	float revealed = mix(wake, 1.0, settled);
	if (revealed > 0.0) {
		vec2 rest = uv - visual_age * drift - vec2(0.0, uv.x * 0.07);
		float veil = rolling_fog(rest * (near_layer ? vec2(4.3, 6.7) : vec2(3.1, 4.8)) + phase, visual_age);
		float ridges = smoothstep(near_layer ? 0.38 : 0.33, 0.72, veil);
		fog_cyan = ridges;
		lingering = ridges * 0.82 * (near_layer ? near_settled_opacity : far_settled_opacity) * revealed;
	}
	vec3 base_tint = near_layer ? near_tint.rgb : far_tint.rgb;
	float hue = (near_layer ? 0.54 : 0.50) + fog_cyan * 0.16 + strands * 0.23;
	vec3 tint = mix(base_tint, storm_tint.rgb, clamp(hue, 0.0, 1.0));
	COLOR = vec4(tint, max(sweep_density, lingering) * edges * opacity);
}
