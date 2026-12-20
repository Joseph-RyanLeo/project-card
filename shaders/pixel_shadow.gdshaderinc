#include "res://shaders/battle_sample_dither.gdshaderinc"

// 一个网点占 2×2 个游戏像素，4×4 个网点覆盖一个完整的明暗周期。
float pixel_coverage(float amount, vec2 pixel) {
	const float DOT_SIZE = 2.0; // 每个网点的边长，单位为游戏像素
	float threshold = battle_sample_threshold(ivec2(floor(pixel / DOT_SIZE)));
	// 16 个点依次显现，临界点连续淡入，避免动画中成片闪烁。
	return clamp((amount - threshold) * 16.0 + 0.5, 0.0, 1.0);
}

float pixel_shadow(float amount, vec2 pixel) {
	float level = clamp(amount, 0.0, 1.0) * 2.0;
	float coverage = pixel_coverage(fract(level), pixel);
	float stepped = (floor(level) + coverage) * 0.5;
	const float CONTRAST = 0.68; // 点阵与原阴影的混合比例，保留浅色边缘和淡出
	return mix(amount, stepped, CONTRAST);
}

// 折痕和纸面的明暗系数可以大于 1，受光处与叠加的高光原样保留。
float pixel_light(float light, vec2 pixel) {
	float shade = max(0.0, 1.0 - light);
	return light + (shade - pixel_shadow(shade, pixel)) * 0.5;
}
