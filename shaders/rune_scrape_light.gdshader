shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/rare_rune_foil.gdshaderinc"

uniform sampler2D scrape_mask : filter_nearest, repeat_disable;
uniform sampler2D rune_sheet : source_color, filter_nearest, repeat_disable;
uniform vec2 rune_origin;
uniform vec2 burst_size;
uniform float progress = -1.0; // 负值为刮擦中，0～1 包括揭晓和余光淡出
uniform float spread_end = 1.0; // 扩散与震动同步结束，亮度单独衰减
uniform bool elemental = false; // II 级只发出当前元素的光
const int CUT_SPREAD = 4; // 边光向剩余涂层扩散的原生像素数

vec4 rune_pixel(vec2 p) {
	if (min(p.x, p.y) < 0.0 || max(p.x, p.y) >= 23.0) { return vec4(0.0); }
	return texelFetch(rune_sheet, ivec2(rune_origin + p), 0);
}

// 16 种图案顶边的中点都是元素亮纹，暗底和未刮部分也取同一列的亮色。
vec3 element_ink() {
	return rune_pixel(vec2(11.5, 0.5)).rgb;
}

// 相反状态的像素才可能形成切口。圆形轮廓外的透明区既不是涂层也不是切口。
bool on_side(vec2 p, bool open_side) {
	if (min(p.x, p.y) < 0.0 || max(p.x, p.y) >= 23.0) { return false; }
	bool scraped = texture(scrape_mask, p / 23.0).r > 0.5;
	return scraped == open_side && (scraped || rune_pixel(p).a > 0.5);
}

// 在检视遮罩上逐像素找切口，距离换回原画单位，保持亮边宽度和粒子行程。
float distance_to_cut(vec2 p, bool open_side, float unit) {
	float nearest = float(CUT_SPREAD);
	for (int i = 1; i <= 16; i++) {
		float gap = (float(i) - 0.5) * unit;
		if (gap >= nearest) { break; }
		float step_size = float(i) * unit;
		vec2 dx = vec2(step_size, 0.0);
		vec2 dy = dx.yx;
		if (on_side(p + dx, !open_side) || on_side(p - dx, !open_side) ||
				on_side(p + dy, !open_side) || on_side(p - dy, !open_side)) {
			return gap;
		}
		if (gap * 1.414 < nearest && (on_side(p + dx + dy, !open_side) ||
				on_side(p - dx - dy, !open_side) || on_side(p + dx - dy, !open_side) ||
				on_side(p - dx + dy, !open_side))) {
			nearest = gap * 1.414;
		}
	}
	return nearest;
}

// 逆着飞行方向寻找切口，两侧独立错峰发光。图案一侧飞行距离更短。
float cut_mote(vec2 p, vec2 outward, bool open_side) {
	vec2 tangent = vec2(-outward.y, outward.x);
	vec2 q = vec2(dot(p, tangent), dot(p, outward));
	float lane = floor(q.x / 3.0);
	vec2 key = vec2(lane, dot(outward, vec2(1.0, 2.0)));
	float seed = finish_hash(key);
	float age = fract(TIME * (1.35 + seed * 0.65) + finish_hash(key + 0.5));
	float travel = mix(0.4, open_side ? 4.2 : 6.0, age);
	float across = lane * 3.0 + 1.5;
	float edge = q.y - travel;
	vec2 origin = tangent * across + outward * edge;
	if (!on_side(origin - outward * 0.36, !open_side) ||
			!on_side(origin + outward * 0.36, open_side)) {
		return 0.0;
	}
	float gap = abs(q.x - across - (seed - 0.5) * 1.6 * age);
	float spark = 1.0 - smoothstep(0.21, 0.50, gap);
	return spark * smoothstep(0.0, 0.16, age) * (1.0 - smoothstep(0.55, 1.0, age));
}

vec4 cut_light(vec2 p, vec3 base, bool open_side) {
	// 亮纹、逸散光与光粒共用同一条呼吸镭射色带。
	vec3 ink = element_ink();
	float breath = 0.57 + 0.23 * sin(TAU * TIME * 0.78);
	vec3 light = mix(ink, laser_foil(ink, p, TIME * 0.37, false), breath);
	float unit = 23.0 / float(textureSize(scrape_mask, 0).x);
	float d = distance_to_cut(p, open_side, unit);
	// 白芯跨过切口，向涂层一侧稍宽地柔化。远处的光晕和粒子只取亮纹色。
	float lip = 1.0 - smoothstep(0.05, open_side ? 0.45 : 0.82, d);
	light = mix(light, vec3(0.94, 1.0, 1.0), 0.96 * lip);
	if (open_side && rune_ink(base)) {
		return vec4(light, 1.0);
	}
	float glow = 1.0 - smoothstep(0.0, open_side ? 2.6 : float(CUT_SPREAD), d);
	float motes = max(max(cut_mote(p, vec2(1, 0), open_side), cut_mote(p, vec2(-1, 0), open_side)),
			max(cut_mote(p, vec2(0, 1), open_side), cut_mote(p, vec2(0, -1), open_side)));
	float edge = mix((open_side ? 0.26 : 0.52) * glow, 1.0, lip);
	return vec4(light, max(edge, motes));
}

vec4 reveal_bloom(vec2 p) {
	vec4 rune = rune_pixel(p + 11.5);
	float radius = length(p);
	float spread = 1.0 - pow(1.0 - min(progress / spread_end, 1.0), 3.0);
	float fade = (1.0 - progress) * (1.0 - 0.22 * spread);
	vec3 ink = elemental ? element_ink() : vec3(0.0);
	// 卡面只接收符文内部散出的颜色。同一方向的光越远越淡，斜纹和高光止于图案轮廓。
	if (rune.a < 0.5) {
		float reach = mix(11.5, elemental ? 22.0 : 26.0, spread);
		if (radius >= reach) { return vec4(0.0); }
		float falloff = 1.0 - smoothstep(8.0, reach, radius);
		if (elemental) {
			return vec4(mix(ink, vec3(1.0), 0.22), 0.48 * falloff * spread * fade);
		}
		vec2 direction = p / radius;
		float tint_phase = 0.14 + 0.10 * spread + 0.36 * progress;
		float hue = laser_sweep(direction * 0.23, tint_phase) + tint_phase;
		vec3 tint = 0.50 + 0.50 * finish_spectrum(hue);
		return vec4(tint, 0.64 * falloff * spread * fade);
	}
	float grain = finish_hash(floor(p)) - 0.5;
	float reach = mix(12.0, 27.0, spread) + grain * spread * 1.8;
	float field = 1.0 - smoothstep(0.0, reach, radius);
	// 震动时色带快速掠过，随后减速流动。压住最暗的色通道，让峰值仍保留色相。
	float phase = 0.14 + 0.14 * spread + 0.84 * progress;
	float sweep = laser_sweep(p / 23.0, phase);
	float glint = pow(0.5 + 0.5 * cos(TAU * (sweep - phase)), 14.0);
	if (elemental) {
		bool mark = rune_ink(rune.rgb);
		float shine = mark ? 0.32 + 0.18 * field + 0.20 * glint : 0.12;
		return vec4(mix(ink, vec3(1.0), shine), (mark ? 0.78 : 0.18 + 0.32 * field) * fade);
	}
	vec3 spectrum = finish_spectrum(1.13 * sweep + phase + grain * 0.025);
	float lift = 0.20 + 0.18 * field;
	vec3 glow = lift + (1.0 - lift) * smoothstep(vec3(0.10), vec3(0.66 - glint * 0.10), spectrum);
	// 亮纹完整映出光谱，暗底透出元素原色，保持图案可读。
	float intensity = rune_ink(rune.rgb) ? 1.0 : 0.28 + 0.32 * field;
	return vec4(glow, intensity * fade);
}

void fragment() {
	vec4 light;
	if (progress < 0.0) {
		vec2 p = UV * 23.0;
		vec4 rune = rune_pixel(p);
		if (rune.a < 0.5) { discard; }
		light = cut_light(p, rune.rgb, texture(scrape_mask, UV).r > 0.5);
	} else {
		light = reveal_bloom((UV - 0.5) * burst_size);
	}
	COLOR = light * COLOR;
}
