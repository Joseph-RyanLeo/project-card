shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/woodland_weather.gdshaderinc"

uniform int surface_kind = 1; // 1 溪面与瀑布、5 花瓣与树叶、6 飞沫
uniform vec3 phase_tint;
uniform float night_amount;
uniform vec4 course[65]; // 沿中心线等距采样的两岸，xy 为上岸，zw 为下岸
uniform float travel; // 每秒越过的全程比例

void vertex() {
	if (surface_kind == 5) {
		float progress = fract(UV.x + grove_time * travel);
		float segment = progress * 64.0;
		int i = min(63, int(segment));
		vec4 banks = mix(course[i], course[i + 1], fract(segment));
		float eddy = UV.x * 37.0 + 0.84 * grove_time;
		float lane = UV.y + 0.041 * sin(eddy);
		vec2 flow = normalize(banks.zw - banks.xy);
		float spin = sin(eddy * 0.56) * 1.6;
		vec2 along = flow * cos(spin) + vec2(-flow.y, flow.x) * sin(spin);
		VERTEX.xz = mix(banks.xy, banks.zw, lane) + mat2(along, vec2(-along.y, along.x)) * VERTEX.xz * smoothstep(0.0, 0.012, progress);
		VERTEX.y += 8.0 + 0.35 * sin(eddy * 1.5);
	} else if (surface_kind == 6) {
		float life = fract(grove_time * (1.5 + UV.y * 1.1) + UV.x);
		VERTEX.x += life * (UV.y - 0.5) * 34.0;
		VERTEX.z += life * (11.0 + 22.0 * UV.y);
		VERTEX.y += (20.0 + 43.0 * UV.y) * life * (1.0 - life) - 9.0 * life * life;
	}
}

void fragment() {
	vec3 paint = COLOR.rgb;
	float shine = 0.0;
	if (surface_kind == 1) {
		float t = UV.x;
		float d = UV.y;
		float u = d - grove_time * 31.0;
		float curl = sin(u * 0.068 + 17.0 * t) + 0.55 * sin(u * 0.22 - 9.0 * t);
		float line = t * 105.0 + 0.72 * curl + 1.8 * sin(d * 0.043 + t * 22.0);
		float streak = sin(line * 1.47) + sin(line * 0.73 + u * 0.14) + sin(line * 0.39 - u * 0.078);
		shine = smoothstep(2.24, 2.68, streak);
		float shore = abs(t * 2.0 - 1.0) + curl * 0.02;
		paint *= 0.91 + 0.05 * curl + 0.042 * streak + 0.09 * step(0.57, shore);
		paint = mix(paint, vec3(0.56, 0.89, 0.74), 0.48 * smoothstep(0.89, 0.97, shore));
		paint *= 1.0 - 0.6 * smoothstep(0.966, 1.016, shore);
		if (d < 125.0) {
			// 瀑帘分束；水过亮脊向下加速，落点的破口向潭心扩散。
			float lip = 14.0 + 2.0 * sin(t * 19.0);
			float fall = 1.0 - smoothstep(49.0, 61.0, d);
			float flute = t * 74.0 + sin(t * 23.0) + 0.022 * d + 0.26 * sin(d * 0.14 - grove_time * 7.0);
			float ribbons = sin(flute) + 0.63 * cos(flute * 2.3) + 0.62 * sin(flute * 0.32);
			float spout = sin(flute * 1.4 + sqrt(d + 0.1) * 2.6 - grove_time * 10.0);
			float light = smoothstep(-1.0, 1.94, ribbons + spout * 0.57);
			vec3 sheet = mix(vec3(0.10, 0.45, 0.58), vec3(0.72, 0.98, 0.95), light);
			float ridge = 1.0 - smoothstep(0.0, 5.2, abs(d - lip));
			paint = mix(paint, sheet + 0.36 * ridge, fall);
			float distance = abs(d - 56.0 + curl * 2.5 + 5.0 * sin(t * 11.0));
			float foam = 1.0 - smoothstep(2.0, 10.0 + 2.4 * streak, distance);
			float froth = sin((d - grove_time * 39.0) * 0.45 + curl + 2.8 * sin(11.0 * t));
			foam += smoothstep(0.67, 0.95, froth) * (1.0 - smoothstep(7.0, 49.0, distance)) * step(54.0, d);
			paint = mix(paint, vec3(0.72, 0.95, 0.93), clamp(foam, 0.0, 1.0));
			shine = max(shine * (1.0 - fall), max(foam, fall * (light + ridge)));
		}
		paint += vec3(0.10, 0.21, 0.17) * min(shine, 1.0);
		if (grove_rain > 0.0) {
			vec2 grid = UV * vec2(6.0, 0.042);
			float seed = grove_seed(floor(grid));
			float age = fract(seed + grove_time * 1.6);
			float r = length(fract(grid) - 0.32 - 0.36 * vec2(seed, fract(seed * 7.0)));
			paint += (1.0 - smoothstep(0.008, 0.043, abs(r - 0.29 * age))) * 0.32 * (1.0 - age) * smoothstep(60.0, 95.0, d);
		}
	}
	paint *= mix(phase_tint, vec3(1.0), 0.26) * (1.0 - 0.11 * grove_rain + 0.08 * grove_sunbreak);
	if (!OUTPUT_IS_SRGB) paint = pow(max(paint, vec3(0.0)), vec3(2.2));
	ALBEDO = paint;
	ROUGHNESS = surface_kind == 1 ? 0.31 : 0.68;
	SPECULAR = surface_kind == 1 ? 0.37 : 0.12;
	EMISSION = paint * (surface_kind == 1 ? 0.095 + 0.19 * min(shine, 1.0) : 0.25) * (1.0 - 0.42 * night_amount);
}
