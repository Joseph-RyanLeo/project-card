shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/cel_marks.gdshaderinc"
uniform vec4 body_color : source_color = vec4(0.2,0.8,0.7,1.0);
uniform vec4 edge_color : source_color = vec4(1.0,0.96,0.8,1.0);
uniform vec4 fragment_color : source_color = vec4(0.6,0.9,0.4,1.0);
uniform float density = 2.0; // 与共用光带视口的采样倍率一致
void fragment() {
	// 连续的截面横坐标让亮边随曲面翻转。两组元素保持明确分界。
	float side = UV.x;
	float role = UV.y;
	float along = UV2.x;
	float age = UV2.y;
	float seam = (role < 0.5 ? 0.54 : (role < 1.5 ? 0.35 : 0.06))
			+ 0.13 * sin(6.4 * along + role - age * 4.0);
	bool shard = age > 0.58 && (along > 0.78 || along < 0.31);
	vec3 accent = role > 1.5 || shard ? fragment_color.rgb : edge_color.rgb;
	vec3 base = side > seam || shard ? accent : body_color.rgb;
	// 一条向前游走的短亮芯先收，随后暗面断开。网点只落在明暗过渡。
	float sweep = abs(along - (0.17 + 1.16 * age));
	float shine = (1.0 - smoothstep(0.38, 0.63, age)) * max(0.0, 1.0 - sweep * 2.2);
	float ridge = seam - 0.08;
	vec3 rgb = base;
	if (side < -0.64) rgb = base * 0.38;
	else if (side < -0.27) rgb = base * 0.73;
	else if (side > 0.83) rgb = mix(accent, vec3(1.0), 0.38);
	if (abs(side - ridge) < 0.24 * shine) rgb = mix(base, vec3(1.0), 0.78);
	float shadow = max(0.0, 1.0 - abs(side + 0.51) * 3.5);
	rgb = event_ink(rgb, vec4(0.46 * shadow, rgb * 0.52), FRAGCOORD.xy / density);
	ALBEDO = OUTPUT_IS_SRGB ? mix(12.92 * rgb, 1.055 * pow(rgb, vec3(1.0/2.4))-0.055,step(vec3(0.0031308),rgb)) : rgb;
}
