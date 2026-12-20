shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

uniform vec4 tint : source_color; // 本场剩余比例对应的药液色
uniform float remaining_ratio; // 两根玻璃管共用同一比例
uniform float battle_seconds; // 只取逻辑时钟，检视与结算时停在当前帧
uniform float storm_flash; // 首跳红闪强度由已有风暴演出控制
varying vec2 tube;

void vertex() {
	// 控件宽 897，原稿中心在 449；管口分别为 420 和 478。
	tube = VERTEX.xz * 100.0;
	tube.x = abs(tube.x - 0.5) - 29.0;
}

void fragment() {
	float y = tube.y / 3.0;
	float distance_to_end = 383.0 * remaining_ratio - tube.x;
	// 轻微弯月面。跨像素移动使用覆盖率，不取整，也不额外插值战斗时间。
	float edge = distance_to_end - 1.25 * y * y;
	float full = smoothstep(0.99, 1.0, remaining_ratio);
	float fill = remaining_ratio <= 0.0 ? 0.0 : mix(smoothstep(-0.5, 0.5, edge), 1.0, full);
	float surface = (1.0 - smoothstep(0.0, 1.65, abs(edge - 0.85))) * (1.0 - full);
	float warning = 1.0 - smoothstep(0.06, 0.25, remaining_ratio);
	float pulse = warning * pow(0.5 + 0.5 * cos(battle_seconds * TAU), 3.0);

	// 浅色焦散聚在管底。气泡随液体向中央漂移，靠近管口时淡出。
	float flow = tube.x + battle_seconds * 8.0;
	float caustic = sin(flow * 0.16 + y * 2.0) * sin(flow * 0.037 + battle_seconds);
	float cell = floor(flow / 53.0);
	float seed = fract(cell * 0.618 + 0.36);
	float blob = mod(flow, 53.0) - mix(9.0, 43.0, seed);
	float bubble_y = 1.13 * sin(battle_seconds * 2.6 + cell * 8.0);
	float bubble = length(vec2(blob, tube.y - bubble_y));
	float speck = 1.0 - smoothstep(0.16, 0.72, abs(bubble - mix(0.48, 1.06, seed)));
	speck *= smoothstep(2.0, 8.0, min(tube.x, distance_to_end));
	vec3 pigment = tint.rgb * (1.0 - 0.46 * y * y - 0.10 * y + 0.055 * caustic);
	pigment *= 0.78 + 0.22 * smoothstep(0.0, 6.0, min(tube.x, 383.0 - tube.x));
	pigment += vec3(0.19, 0.064, 0.035) * pulse;
	pigment += vec3(1.0, 0.90, 0.68) * (surface * 0.46 + speck * 0.24) * (1.0 - 0.27 * warning);
	pigment += tint.rgb * (1.0 - smoothstep(0.0, 0.33, abs(y - 0.64))) * (0.32 + 0.12 * caustic);
	if (storm_flash > 0.0) {
		pigment = vec3(1.0, 0.036, 0.065) + vec3(0.5, 0.42, 0.32) * (1.0 - y * y) * storm_flash;
	}
	ALBEDO = pigment;
	ALPHA = max(fill, storm_flash);
}
