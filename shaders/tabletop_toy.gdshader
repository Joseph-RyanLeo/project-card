shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/pixel_shadow.gdshaderinc"

uniform vec2 board_offset; // 独立托盘在桌面上的原点
uniform bool tray = false;
uniform float night = 0.0;
uniform vec2 origins[96]; // 与 EventDecor.MAX_PROPS 相同，只传可见摆件的落点
uniform int origin_count = 0;
uniform vec4 deck_rect;
uniform float sun_x;
varying vec2 logical_pixel;

// 只用投影上游的落点控制虚实，避免靠近下一个摆件时远端突然变硬。
float shadow_distance(vec2 pos) {
	float nearest = 220.0;
	for (int i = 0; i < origin_count; i++) {
		vec2 delta = pos - origins[i];
		nearest = min(nearest, length(delta * vec2(1.0, 1.45)) + max(0.0, delta.x * sun_x) * 2.5);
	}
	if (deck_rect.z > 0.0) {
		vec2 delta = pos - deck_rect.xy;
		vec2 gap = max(abs(delta) - deck_rect.zw, vec2(0.0));
		nearest = min(nearest, length(gap) + max(0.0, delta.x * sun_x) * 2.5);
	}
	return smoothstep(18.0, 139.0, nearest);
}

void vertex() {
	logical_pixel = VERTEX;
}

// 只在事件板有直射光的槽底采样。按网点中心取邻域，颜色和轮廓本身不做模糊。
float shadow_density(sampler2D board, ivec2 center, float base) {
	float distance_fade = shadow_distance(vec2(center) * 0.5);
	float radius = mix(9.0, 29.0, distance_fade); // 渐隐半径，单位为游戏像素
	ivec2 limit = textureSize(board, 0) - ivec2(2);
	float sum = 0.0;
	float weights = 0.0;
	for (int i = 0; i < 21; i++) {
		float r = float(i) / 21.0;
		float angle = float(i) * 2.399963;
		ivec2 p = center + 2 * ivec2(round(vec2(cos(angle), sin(angle)) * sqrt(r) * radius));
		p = clamp(p, ivec2(0), limit);
		float lit = texelFetch(board, p, 0).r;
		// 排除跨越木框和倒角的样本，避免把材质色差当成遮挡。
		if (abs(lit - base) > 0.035) continue;
		float dark = texelFetch(board, p + ivec2(1, 0), 0).r;
		float actual = texelFetch(board, p + ivec2(1, 1), 0).r;
		float range_r = lit - dark;
		float w = (1.0 - r * 0.8) * step(0.009, range_r);
		sum += w * clamp((lit - actual) / max(0.009, range_r), 0.0, 1.0);
		weights += w;
	}
	return weights < 3.0 ? 0.0 : sum / weights * (1.0 - 0.68 * distance_fade); // 孤立的倒角不足以构成投影
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (tray) {
		ivec2 p = ivec2(floor(logical_pixel)) * 2;
		vec3 lit = texelFetch(TEXTURE, p, 0).rgb;
		vec3 dark = texelFetch(TEXTURE, p + ivec2(1, 0), 0).rgb;
		paint = lit;
		const float coverage = 0.625; // 实影保留每 16 个网点中的 10 个
		if (lit.r - dark.r > 0.009 && battle_sample_threshold(ivec2(floor(logical_pixel * 0.5))) < coverage) {
			float density = shadow_density(TEXTURE, (p / 4) * 4 + ivec2(2), lit.r);
			paint = mix(lit, dark * 0.84, pixel_coverage(density * coverage, logical_pixel)); // 只加深投影点，不改变覆盖率
		}
	}
	float value = max(max(paint.r, paint.g), paint.b);
	// 亮面保留连续光照，点阵只进入暗部。
	float shade = 1.0 - smoothstep(0.12, 0.52, value);
	// 为投影最深处保留少量亮点，避免整片树影变成实色。
	shade *= tray ? 0.0 : 0.78;
	float dots = pixel_shadow(shade, logical_pixel);
	// 暗点沿原材质色相增饱和，亮面和像素 UI 不参与调色。
	float luma = dot(paint, vec3(0.299, 0.587, 0.114));
	paint = max(vec3(0.0), mix(vec3(luma), paint, 1.0 + 0.42 * dots));
	paint *= 1.0 + (shade - dots) * 0.42;
	// 夜里给暗木补蓝色反射光，保留火把直射处和高亮火星的暖色。
	float cool = night * (1.0 - smoothstep(0.24, 0.58, paint.r));
	// 纸边已在三维场景中受光，保留暗色轮廓。
	if (tray && deck_rect.z > 0.0) {
		vec2 inset = deck_rect.zw - abs(logical_pixel - deck_rect.xy);
		if (min(inset.x, inset.y) >= 0.0) {
			cool = 0.0;
			if (min(inset.x, inset.y) < 1.0) paint = vec3(0.105, 0.035, 0.024);
		}
	}
	paint = mix(paint, paint * vec3(0.72, 0.94, 1.0) + vec3(0.026, 0.05, 0.112), cool);
	paint = mix(paint, vec3(dot(paint, vec3(0.299, 0.587, 0.114))), 0.17 * cool);
	// 无火把的右上、左下两角缓慢压暗，避开棋盘中央与像素界面。
	vec2 pos = logical_pixel + board_offset;
	float corner = min(length(pos - vec2(1280.0, 0.0)), length(pos - vec2(0.0, 720.0)));
	float falloff = 1.0 - 0.24 * night * (1.0 - smoothstep(0.0, 456.0, corner));
	COLOR.rgb = falloff * max(vec3(0.0), paint + (shade - dots) * smoothstep(0.52, 0.76, shade) * mix(0.14, 0.05, night));
}
