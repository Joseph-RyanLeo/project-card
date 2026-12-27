shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/pixel_shadow.gdshaderinc"

uniform float samples_per_pixel = 1.0; // 查看器开启超采样时，每格使用相同的阈值

varying vec2 canvas_density;

void vertex() {
	canvas_density = shadow_canvas_density(CANVAS_MATRIX);
}

void fragment() {
	// 无纹理多边形用负 U 表示投影，用负 V 传入骰面背光量。数字和文字不参与。
	vec2 pixel = FRAGCOORD.xy / canvas_density / samples_per_pixel;
	if (UV.x < 0.0) {
		COLOR.a = pixel_shadow(COLOR.a, pixel);
	} else if (UV.y < 0.0) {
		float shade = -UV.y;
		COLOR.rgb *= 1.0 + (shade - pixel_shadow(shade, pixel)) * 0.68 * smoothstep(0.16, 0.56, shade);
	}
}
