shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/pixel_shadow.gdshaderinc"

uniform float cut = 100.0; // 骨壳局部坐标里的风化前沿，其余物件不切除
uniform float floor_y = -100.0; // 颅骨自下而上露出时，隐藏尚在卡面以下的部分
uniform float density = 2.0; // 卡面逻辑像素对应的视口采样边长
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float edge = cut + 1.7 * sin(local_position.y * 1.13) + 0.8 * sin(local_position.z * 2.7 + local_position.y * 0.44);
	if (local_position.x > edge || local_position.y < floor_y) discard;
	float marks = 0.11 * (1.0 - abs(NORMAL.y));
	vec3 rgb = COLOR.rgb * (1.0 - 0.17 * pixel_shadow(marks, FRAGCOORD.xy / density));
	ALBEDO = OUTPUT_IS_SRGB ? mix(12.92 * rgb, 1.055 * pow(rgb, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), rgb)) : rgb;
}
