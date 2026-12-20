shader_type spatial;

// 顶点 RGB 是中性涂装与接缝阴影。A 只记录切面，所有品级均为不透明实体。
uniform vec4 tint : source_color;
uniform float metallic;
uniform float roughness;
uniform bool diamond;

void fragment() {
	vec3 pigment = tint.rgb;
	if (diamond) {
		float facet = COLOR.a;
		pigment *= 0.69 + facet * 0.65;
		pigment = mix(pigment, vec3(1.0), clamp((facet - 0.48) * 2.0, 0.0, 1.0));
		if (facet > 0.90) {
			pigment = OUTPUT_IS_SRGB ? vec3(1.2, 0.71, 0.92) : vec3(1.35, 0.43, 0.84);
		}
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
	EMISSION = paint * (0.18 + 0.29 * metallic + 0.31 * key + (diamond ? 0.23 : 0.0))
		+ reflection * gloss * (1.0 - roughness) * 0.56;
}
