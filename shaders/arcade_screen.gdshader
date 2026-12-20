shader_type canvas_item;
render_mode unshaded;

uniform int signal_type = 0; // 0：雪花；1：白屏；2：关卡图；3：故障黑屏
uniform sampler2D picture : filter_nearest, repeat_disable;
uniform vec2 picture_scale = vec2(1.0); // 关卡图等比铺满玻璃时的采样范围
uniform bool use_crt = true; // 大厅待机画面使用原稿颜色和尺寸
uniform float power_on : hint_range(0.0, 1.0) = 0.0; // 开机光带由细线展开的进度

float noise_at(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 center = UV * 2.0 - 1.0;
	vec2 glass = use_crt ? center * (1.0 + 0.022 * dot(center, center)) : center;
	vec2 source = glass * 0.5 + 0.5;
	float tick = floor(TIME * 18.0);
	float noise = noise_at(floor(source * vec2(218.0, 124.0)) + vec2(tick * 3.0, tick * 7.0));
	vec3 light = vec3(0.026, 0.024, 0.038);
	if (signal_type == 0) {
		light = vec3(0.09 + 0.60 * noise) * vec3(0.88, 0.95, 1.0);
	} else if (signal_type == 1) {
		float band = sin(source.y * 39.0 - TIME * 5.0) * 0.045;
		light = vec3(0.86 + band + noise_at(vec2(tick, 0.0)) * 0.1) * vec3(0.96, 0.98, 1.0);
	} else if (signal_type == 2) {
		vec4 stage = texture(picture, (source - 0.5) * picture_scale + 0.5);
		light = stage.rgb * stage.a;
	}
	if (use_crt) {
		float scanline = 0.92 + 0.08 * cos(source.y * 124.0 * TAU);
		light *= scanline * max(0.67, 1.0 - 0.11 * dot(center, center));
	}
	float band_height = min(power_on * 2.0, 1.0);
	float lit_band = 1.0 - smoothstep(band_height, band_height + 0.035, abs(center.y));
	light = mix(light, vec3(0.91, 0.97, 1.0), lit_band * sin(power_on * PI) * 0.95);
	float corner = length(max(abs(center) - vec2(0.972, 0.950), vec2(0.0)));
	float edge = use_crt ? 1.0 - smoothstep(0.038, 0.056, corner) : 1.0;
	// 超出玻璃投影的边缘保留深色，描边留给原稿的边框。
	vec2 outside = step(vec2(1.0), abs(glass));
	light = mix(light, vec3(0.047, 0.039, 0.059), max(outside.x, outside.y) * 0.9);
	COLOR = vec4(light, edge);
}
