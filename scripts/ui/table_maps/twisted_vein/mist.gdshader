shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float seconds = 0.0; // 灵雾由公共可见秒数驱动
uniform float opacity = 0.0; // 局部雾带强度，由整批雾带共用
varying flat float local_time;

void vertex() {
	// 实例顺序沿用原来的五个位置，每条雾仍相隔 3.7 秒。
	local_time = seconds + float(INSTANCE_ID) * 3.7;
}

void fragment() {
	float edge = pow(max(0.0, 1.0 - length((UV - 0.5) * 2.0)), 1.6);
	float wisps = 0.45 + 0.25 * sin(UV.x * 21.0 + UV.y * 7.0 - local_time * 0.51)
		+ 0.19 * sin(UV.x * 38.0 - UV.y * 16.0 + local_time * 0.23);
	ALBEDO = vec3(0.26, 0.44, 0.68);
	ALPHA = edge * max(0.0, wisps) * opacity;
}
