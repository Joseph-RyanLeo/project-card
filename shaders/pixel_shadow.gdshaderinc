#include "res://shaders/battle_sample_dither.gdshaderinc"

const float SHADOW_DOT_SIZE = 2.0; // 事件、卡牌投影和光带共用的网点边长，单位为游戏像素

// 只换算视口像素密度。物品移动、旋转或悬停放大时，屏幕上的点距保持不变。
vec2 shadow_canvas_density(mat4 canvas) {
	return max(vec2(length(canvas[0].xy), length(canvas[1].xy)), vec2(0.001));
}

// 一个网点占 2×2 个游戏像素，4×4 个网点覆盖一个完整的明暗周期。
float pixel_coverage(float amount, vec2 pixel) {
	float threshold = battle_sample_threshold(ivec2(floor(pixel / SHADOW_DOT_SIZE)));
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
