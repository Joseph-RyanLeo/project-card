// 托盘与前景使用同一套设计像素坐标。天气只改变布景，不触碰纸面、按钮或桌面灯光。
uniform bool grove_enabled = false;
uniform float grove_time;
uniform float grove_light;
uniform float grove_rain;
uniform float grove_sunbreak;
uniform float sun_x;

// 前景与托盘相机共用世界 X（米）。同一阵风向右穿过树和草地，十六秒连续循环。
float grove_wind(float x, float flutter) {
	float phase = grove_time * (6.2831853 / 16.0);
	float wind = sin(phase * 4.0 - x * 1.4) + 0.35 * sin(phase * 9.0 - x * 3.1 + flutter);
	return wind * (1.0 + 0.625 * grove_rain);
}

float grove_seed(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grove_streaks(vec2 p) {
	// 远近两层雨线向下落，斜率与叶尖的风向一致。
	float streak = 0.0;
	for (int i = 0; i < 2; i++) {
		float k = float(i);
		vec2 size = vec2(25.0 + 11.0 * k, 38.0 + 17.0 * k);
		vec2 cell = vec2(p.x - p.y * 0.17, p.y - grove_time * (124.0 + 49.0 * k)) / size;
		float seed = grove_seed(floor(cell));
		vec2 d = abs(fract(cell) - 0.19 - 0.62 * vec2(fract(seed * 31.0), fract(seed * 17.0))) * size;
		float drop = (1.0 - smoothstep(0.24, 1.04, d.x)) * (1.0 - smoothstep(0.5, 3.1 + 1.7 * k, d.y));
		streak += drop * (0.27 + k * 0.23) * smoothstep(seed - 0.12, seed + 0.12, 0.66 * grove_rain);
	}
	return streak;
}

vec3 grove_weather(vec3 paint, vec2 p, float exposure) {
	p = floor(p);
	float wave = grove_time * 0.39;
	if (grove_rain > 0.001) {
		float mist = (0.53 + 0.21 * sin(p.x * 0.018 + wave) + 0.26 * cos(p.y * 0.033 + p.x * 0.011 - wave));
		vec3 overcast = paint * vec3(0.75, 0.86, 0.96) + vec3(0.045, 0.065, 0.082) * mist;
		paint = mix(paint, overcast, grove_rain);
		paint = mix(paint, vec3(0.78, 0.92, 1.0), grove_streaks(p) * grove_rain);
	}
	if (grove_sunbreak > 0.001) {
		// 太阳由左向右走。几束不等宽的光透过云隙，在林冠和接收投影的草皮上对齐。
		float u = p.x + (p.y - 148.0) * sun_x * 0.90 + 34.0 * sin(wave * 0.56);
		float swath = sin(u * 0.017 + 3.5) + 0.36 * sin(u * 0.041 - wave * 0.26);
		float veil = smoothstep(-0.22, 1.14, swath);
		float slots = 0.55 + 0.23 * cos(u * 0.095 + wave) + 0.22 * cos(u * 0.21 + 0.33);
		float shaft = veil * (0.45 + slots * 0.9) + 0.14 * smoothstep(0.73, 1.0, sin(u * 0.082));
		shaft *= grove_sunbreak * mix(0.35, 1.0, exposure) * (1.0 - smoothstep(96.0, 397.0, p.y));
		paint += (1.0 - paint) * vec3(0.54, 0.44, 0.23) * shaft;
		// 空气里几点带暖光的浮尘，随风上升，靠近格边前熄灭。
		vec2 grid = p / vec2(54.0, 43.0);
		float seed = grove_seed(floor(grid));
		float age = fract(grove_time * 0.29 + seed);
		vec2 mote = abs(fract(grid) - vec2(0.25 + 0.49 * seed + 0.08 * sin(wave + seed * 6.28), 0.83 - 0.64 * age));
		float spark = 1.0 - smoothstep(0.014, 0.036, mote.x + mote.y);
		paint += vec3(1.0, 0.86, 0.44) * spark * sin(age * 3.14159) * shaft;
	}
	return paint;
}
