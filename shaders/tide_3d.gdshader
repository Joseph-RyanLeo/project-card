shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// 只让接近白色的亮芯产生光晕，彩色方粒保持单格。
vec3 glow(vec3 rgb) {
	return rgb * smoothstep(0.55, 0.93, min(rgb.r, min(rgb.g, rgb.b)));
}

void fragment() {
	// 取亮芯附近的颜色，让不同元素保留各自的晕色。空白处用预乘透明叠加。
	vec4 ink = COLOR;
	vec3 light = vec3(0.0);
	for (int i = 0; i < 4; ++i) {
		float angle = (float(i) + 0.125) * TAU / 4.0;
		vec2 step_uv = vec2(cos(angle), sin(angle)) * TEXTURE_PIXEL_SIZE;
		vec3 near_ink = texture(TEXTURE, UV + step_uv * 2.5).rgb;
		vec3 far_ink = texture(TEXTURE, UV - step_uv * 5.5).rgb;
		light += glow(near_ink) + glow(far_ink) * 0.46;
	}
	ink.rgb += light * (0.052 * (1.0 - ink.a));
	COLOR = ink;
}
