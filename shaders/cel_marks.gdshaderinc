#include "res://shaders/pixel_shadow.gdshaderinc"

// shade 包含暗面覆盖率和相邻的暗色。每条色带只在相邻两色之间过渡。
vec3 event_ink(vec3 ink, vec4 shade, vec2 pixel) {
	float amount = 2.0 * pixel_shadow(0.5 * shade.x, pixel);
	return mix(ink, shade.yzw, amount);
}

// 以方粒的三维中心测试深度。转动相机只改变投影位置，始终占一个完整网点。
vec4 spark_clip(vec4 center, vec2 corner, vec2 viewport, float scale) {
	vec2 cells = viewport / (SHADOW_DOT_SIZE * scale);
	vec2 origin = floor((center.xy / center.w * 0.5 + 0.5) * cells);
	center.xy = ((origin + corner) / cells * 2.0 - 1.0) * center.w;
	return center;
}
