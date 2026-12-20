shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/card_finish.gdshaderinc"

uniform sampler2D remaining_mask : filter_nearest, repeat_disable;
uniform sampler2D coating : source_color, filter_nearest, repeat_disable;
uniform float progress = 0.0; // 从裂开到散尽的进度

void vertex() {
	int width = textureSize(remaining_mask, 0).x;
	ivec2 pixel = ivec2(INSTANCE_ID % width, INSTANCE_ID / width);
	vec2 p = vec2(pixel) + 0.5 - float(width) * 0.5;
	if (texelFetch(remaining_mask, pixel, 0).r < 0.5) {
		VERTEX = vec2(0.0);
	} else {
		// 每块残片先整体弹起、翻转。裂缝从碎片边缘向内部崩解。
		vec2 shard;
		vec2 center;
		float gap = finish_shard(p / 10.0, shard, center);
		float seed = finish_hash(shard + 17.0);
		float grain = finish_hash(p + 3.0);
		float split = 0.12 + seed * 0.13 + min(gap, 0.7) * 0.18 + grain * 0.08;
		float dust = max(progress - split, 0.0);
		float launch = 1.0 - exp(-5.0 * progress);
		vec2 outward = normalize(center + vec2(0.01));
		vec2 offset = (outward * (9.0 + 13.0 * seed) + vec2(0.0, -12.0)) * launch;
		float spin = (seed - 0.5) * 2.5 * launch;
		mat2 turn = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin)));
		vec2 local = p - center * 10.0;
		offset += turn * local - local;
		// 细粉继承碎片方向，各自受微小横风和重力影响，错开消失时间。
		vec2 scatter = vec2(grain, finish_hash(p + 71.0)) - 0.5;
		offset += (scatter * 66.0 + outward * 12.0) * dust;
		offset.y += 53.0 * progress * progress;
		float fleck = finish_hash(p + 27.0);
		float life = mix(0.04, 0.56, pow(fleck, 4.0));
		float fade = 1.0 - smoothstep(0.0, life, dust);
		// 原位取一次色，残片移动和粉化都保留这格涂层的颜色。
		COLOR = vec4(texelFetch(coating, pixel, 0).rgb, fade);
		VERTEX += round(offset);
	}
}
