shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform float sway = 0.0; // 火光横向摇曳，其他光源保持居中
uniform float strength = 1.0; // 与实际发光面共用时段门控，日间矿脉粒子完全熄灭
varying float fade;

void vertex() {
	// 每个小方块的四角共用发光面上的锚点，在相机空间向上漂浮，仍受场景深度遮挡。
	vec3 origin = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float seed = UV2.x + fract(MODEL_MATRIX[3].x * 0.37);
	float age = fract(TIME * (0.48 + 0.25 * UV2.y) + seed);
	float scale = length(MODEL_MATRIX[0].xyz);
	float drift = sin(6.283 * seed + age * 3.2) * 0.065 + (UV2.y - 0.5) * 0.15;
	origin += vec3(drift + sway * 0.035, age * 0.32, 0.065) * scale;
	// 柔边微粒连续漂移，直径约三个游戏像素。
	vec2 extent = 12.0 / (VIEWPORT_SIZE * vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]));
	VERTEX = origin + vec3((UV - 0.5) * extent, 0.0);
	fade = smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(0.48, 1.0, age));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = strength * fade * 0.85 * (1.0 - smoothstep(0.08, 0.5, distance(UV, vec2(0.5))));
}
