uniform float torch_height;
uniform float torch_range;
uniform float torch_decay;
varying vec3 tray_position;

void light() {
	// 点光源的距离衰减也含在 ATTENUATION 中，先还原无遮挡的照度。
	float direct = 1.0;
	if (!LIGHT_IS_DIRECTIONAL) {
		float rise = (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).y;
		float dist = max(0.001, (torch_height - tray_position.y) / max(rise, 0.001));
		float falloff = max(0.0, 1.0 - pow(dist / torch_range, 4.0));
		direct = falloff * falloff * pow(dist, -torch_decay);
	}
	// 复用托盘的双倍分辨率。左列保留原色，右列分别记录背光和实际投影。
	ivec2 sub = ivec2(FRAGCOORD.xy) & ivec2(1);
	float power = sub.x == 0 ? direct : (sub.y == 0 ? 0.0 : ATTENUATION);
	DIFFUSE_LIGHT += LIGHT_COLOR * max(dot(NORMAL, LIGHT), 0.0) * power / PI;
}
