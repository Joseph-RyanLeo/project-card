shader_type canvas_item;
render_mode unshaded;

uniform float strength : hint_range(0.0, 1.0) = 0.0; // 只混合卡图色相，保留原像素覆盖率
uniform bool backdrop = false; // 背景压成暗红，人物保留原明暗
uniform bool rim_light = false; // 第八款用两侧绯焰照亮卡边，中央保留人物本色

void fragment() {
	float value = dot(COLOR.rgb, vec3(0.30, 0.59, 0.11));
	vec3 red = backdrop ? vec3(0.46 + value * 0.52, 0.028, 0.11 + value * 0.08)
		: vec3(min(1.0, value * 1.7 + 0.19), value * value * 0.79, 0.12 + value * value * 0.38);
	float influence = strength;
	if (rim_light) {
		float edge = smoothstep(0.17, 0.51, abs(UV.x - 0.5));
		influence *= (backdrop ? 0.38 : 0.19) + edge * 0.60;
		red += vec3(0.40, 0.23, 0.035) * edge * edge;
	}
	COLOR.rgb = mix(COLOR.rgb, red, influence);
}
