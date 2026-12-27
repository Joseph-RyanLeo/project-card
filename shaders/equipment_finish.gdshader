shader_type spatial;

// 顶点 RGB 是中性涂装与接触阴影。A 沿大切面记录折光，所有浮雕均为不透明实体。
uniform vec4 tint : source_color;
uniform float metallic;
uniform float roughness;
uniform bool diamond;

void fragment() {
	vec3 pigment = tint.rgb;
	if (diamond) {
		// 与离线图集共用同一组折光权重。蓝、白、淡粉只顺着手工选定的面过渡。
		float w = COLOR.a;
		vec3 blue = OUTPUT_IS_SRGB ? vec3(0.38, 0.68, 1.12) : vec3(0.12, 0.42, 1.28);
		vec3 white = OUTPUT_IS_SRGB ? vec3(1.03, 1.06, 1.10) : vec3(1.06, 1.13, 1.25);
		vec3 pink = OUTPUT_IS_SRGB ? vec3(1.13, 0.84, 1.07) : vec3(1.31, 0.67, 1.16);
		pigment = mix(pigment, blue, max(0.0, 1.0 - w / 0.46) * 0.90);
		pigment = mix(pigment, white, max(0.0, 1.0 - abs(w - 0.68) / 0.20));
		pigment = mix(pigment, pink, max(0.0, (w - 0.76) / 0.24));
	}
	vec3 paint = pigment * (OUTPUT_IS_SRGB ? sqrt(COLOR.rgb) : COLOR.rgb);
	ALBEDO = paint;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	// 展示桌没有环境反射贴图，用两条宽柔光补足金属暗面，转动模型时高光随法线移动。
	float key = max(0.0, dot(NORMAL, normalize(vec3(-0.52, 0.55, 0.73))));
	float strip = max(0.0, dot(NORMAL, normalize(vec3(0.75, 0.26, 0.57))));
	float gloss = pow(key, 9.0) + 0.64 * pow(strip, 18.0);
	vec3 reflection = mix(vec3(1.0), pigment, metallic);
	EMISSION = paint * (0.14 + 0.27 * metallic + 0.29 * key + (diamond ? 0.04 : 0.0))
		+ reflection * gloss * (1.0 - roughness) * 0.49;
	if (diamond) {
		// 迎光大面保留明暗差，避免白色切面和粉彩在展厅顶灯下连成一片。
		float bright = smoothstep(0.72, 1.0, paint.r);
		ALBEDO *= 1.0 - 0.28 * bright * smoothstep(0.80, 0.87, key);
		EMISSION *= 1.0 - 0.12 * bright;
	}
}
