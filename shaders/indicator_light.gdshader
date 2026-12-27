shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/pixel_shadow.gdshaderinc"

varying vec4 tint;

varying vec2 canvas_density;

void vertex() {
	canvas_density = shadow_canvas_density(CANVAS_MATRIX);
	// 只根据原图判断背光。保留节点的染色、悬停和淡出，最后再合成。
	tint = COLOR;
	COLOR = vec4(1.0);
}

void fragment() {
	// 沿用引擎对图格的单次采样。看最亮通道，避免把饱和蓝、红等底色当暗面。
	float value = max(max(COLOR.r, COLOR.g), COLOR.b);
	float shade = 0.40 * (1.0 - smoothstep(0.12, 0.64, value));
	// 烘焙图没有单独的光照通道。平涂区减弱，优先在背光转折和接触处表现网点。
	float strength = mix(0.18, 0.62, smoothstep(0.015, 0.10, fwidth(value) * canvas_density.x));
	strength *= smoothstep(0.05, 0.16, value) * smoothstep(0.96, 1.0, COLOR.a);
	COLOR.rgb *= 1.0 + (shade - pixel_shadow(shade, FRAGCOORD.xy / canvas_density)) * strength;
	COLOR *= tint;
}
