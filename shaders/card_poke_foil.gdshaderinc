uniform int poke_variant = 0;
uniform float poke_saturation = 0.90; // 彩箔的饱和度
uniform float poke_band_width = 0.36; // 彩带半亮处的全宽，占卡牌宽度的比例
uniform float poke_glare = 0.52; // 随鼠标移动的局部白光强度
uniform float poke_regular_angle = 8.0; // 细纹与竖直方向的夹角
uniform float poke_regular_spacing = 3.75; // 主细纹的原生像素间距
uniform float poke_regular_travel = 0.20; // 鼠标带动细纹和光带平移的比例
uniform float poke_cosmos_far_size = 0.75; // 远层星点直径，单位为原生像素
uniform float poke_cosmos_far_light = 0.30; // 远层星点反光强度
uniform float poke_cosmos_mid_size = 1.50; // 中层星点直径，单位为原生像素
uniform float poke_cosmos_mid_light = 0.50; // 中层星点反光强度
uniform float poke_cosmos_near_size = 2.50; // 近层星点直径，单位为原生像素
uniform float poke_cosmos_near_light = 0.75; // 近层星点反光强度
uniform float poke_rainbow_grain_size = 1.0; // 每个细闪颗粒的原生像素格宽度
uniform vec4 poke_rainbow_grain_color : source_color = vec4(0.97, 0.93, 1.0, 1.0); // 浅彩细闪粒子的反光色

// 顺序与 CardFinishSettings.PokeVariant 一致。
const int POKE_RADIANT = 0;
const int POKE_REGULAR = 1;
const int POKE_COSMOS = 2;
const int POKE_REVERSE = 3;
const int POKE_AMAZING = 4;
const int POKE_RAINBOW = 5;

vec3 poke_color_dodge(vec3 base, vec3 light) {
	return min(base / max(vec3(0.12), vec3(1.0) - light), vec3(1.0));
}

vec3 poke_reverse_finish(vec3 base, vec2 pixel, vec2 pixel_uv, vec2 force, float ribbon, float radius, int layer) {
	// 反闪的主彩箔位于印刷框，插画窗内只见单独的柔光反射。
	float near_glare = 1.0 - smoothstep(0.12, 0.47, radius);
	float wide_glare = 1.0 - smoothstep(0.20, 0.92, radius);
	float glare = poke_glare * film_strength;
	if (layer == FILM_BACKGROUND_LAYER) {
		return mix(base, vec3(0.86, 0.93, 1.0), glare * (near_glare * 0.28 + wide_glare * 0.20));
	}
	float phase = dot(pixel_uv - force * vec2(0.30, 0.19), vec2(0.91, -0.59));
	vec3 tint = mix(vec3(1.0), card_rainbow_palette(phase), poke_saturation * 0.88);
	float grain_size = max(1.0, round(card_size.x / (film_density * 1.7))); // 反闪底膜的细微印刷颗粒间距
	float grain = finish_hash(floor(pixel / grain_size) + vec2(4.0, 23.0)) * film_detail * 0.065;
	float foil = (0.18 + wide_glare * 0.26 + ribbon * 0.18 + grain) * film_strength;
	vec3 reflection = poke_color_dodge(base, tint * foil);
	return mix(reflection, vec3(0.97, 0.98, 1.0), glare * (near_glare * 0.72 + wide_glare * 0.17));
}

vec3 poke_amazing_finish(vec3 base, vec2 pixel, vec2 pixel_uv, vec2 force, float ribbon, float radius) {
	// 两层原生像素颗粒与固定方向彩箔分别计算，扫光时各层的强弱不同。
	float pitch = max(1.0, round(card_size.x / (film_density * 2.0))); // 细粒与大片箔纹共用的网格基准
	float fine = pow(finish_hash(floor(pixel / pitch) + vec2(3.0, 73.0)), 8.0);
	float flakes = pow(finish_hash(floor(pixel / (pitch * 2.0)) + vec2(41.0, 9.0)), 6.0);
	vec2 spectrum_uv = pixel_uv - force * vec2(0.27, 0.15);
	float phase = dot(spectrum_uv, vec2(1.42, -0.83));
	vec3 tint = mix(vec3(1.0), card_rainbow_palette(phase), poke_saturation);
	float field = sin(TAU * dot(spectrum_uv, vec2(0.78, 1.56))) * 0.56 + cos(TAU * dot(spectrum_uv, vec2(1.67, -0.51))) * 0.44;
	float foil_detail = mix(0.31, 1.0, smoothstep(-0.22, 0.53, field));
	float core = 1.0 - smoothstep(0.06, 0.34, radius);
	float soft = 1.0 - smoothstep(0.20, 0.76, radius);
	float foil = (0.11 + ribbon * 0.36 + soft * 0.21) * film_strength;
	vec3 spread = base + (vec3(1.0) - base) * tint * foil * 0.61;
	vec3 reflection = poke_color_dodge(spread, tint * foil * 0.66);
	float glints = (fine * (0.30 + soft * 0.58) + flakes * (0.16 + ribbon * 0.54)) * foil_detail * film_detail * film_strength;
	reflection += (vec3(1.0) - reflection) * mix(vec3(1.0, 0.94, 0.79), tint, 0.52) * min(glints, 1.0);
	return mix(reflection, vec3(1.0, 0.95, 0.81), poke_glare * film_strength * (core * 0.63 + soft * 0.20));
}

// 颜色沿用参考方案给出的渐变色标。Godot 侧只使用这些颜色和程序纹理。
const vec3 POKE_RADIANT_PALETTE[6] = {
	vec3(0.992, 0.722, 0.708), vec3(0.680, 0.856, 1.0), vec3(1.0, 0.845, 0.700),
	vec3(0.720, 1.0, 0.907), vec3(0.992, 0.748, 0.956), vec3(0.708, 0.954, 0.992)
};
const vec3 POKE_REGULAR_PALETTE[6] = {
	vec3(0.788, 0.161, 0.945), vec3(0.051, 0.741, 0.914), vec3(0.129, 0.914, 0.522),
	vec3(0.933, 0.875, 0.063), vec3(0.973, 0.055, 0.208), vec3(0.788, 0.161, 0.945)
};
const vec3 POKE_COSMOS_PALETTE[6] = {
	vec3(0.860, 0.799, 0.340), vec3(0.472, 0.780, 0.220), vec3(0.225, 0.755, 0.719),
	vec3(0.284, 0.391, 0.816), vec3(0.667, 0.280, 0.820), vec3(0.799, 0.221, 0.549)
};
const vec3 POKE_RAINBOW_PALETTE[6] = {
	vec3(0.581, 0.159, 0.159), vec3(0.597, 0.459, 0.183), vec3(0.350, 0.560, 0.140),
	vec3(0.140, 0.560, 0.560), vec3(0.168, 0.390, 0.612), vec3(0.367, 0.140, 0.480)
};

struct PokeView {
	vec2 pixel;
	vec2 uv;
	vec2 aspect;
	vec2 background_shift;
	vec2 pointer;
	float radius;
	float tilt;
	float ribbon;
};

float poke_luminance(vec3 color) {
	return dot(color, vec3(0.2126, 0.7152, 0.0722));
}

vec3 poke_saturate(vec3 color, float saturation) {
	return mix(vec3(poke_luminance(color)), color, saturation);
}

vec3 poke_filter(vec3 color, float brightness, float contrast, float saturation) {
	vec3 graded = (color * brightness - vec3(0.5)) * contrast + vec3(0.5);
	return clamp(poke_saturate(graded, saturation), vec3(0.0), vec3(1.0));
}

vec3 poke_dodge(vec3 base, vec3 light) {
	return min(base / max(vec3(0.002), vec3(1.0) - light), vec3(1.0));
}

vec3 poke_overlay(vec3 base, vec3 light) {
	vec3 dark = 2.0 * base * light;
	vec3 bright = vec3(1.0) - 2.0 * (vec3(1.0) - base) * (vec3(1.0) - light);
	return mix(dark, bright, step(vec3(0.5), base));
}

vec3 poke_hard_light(vec3 base, vec3 light) {
	return poke_overlay(light, base);
}

vec3 poke_soft_light(vec3 base, vec3 light) {
	// W3C soft-light 在暗底上采用三次曲线，较亮时改用平方根。
	vec3 curve = mix(((16.0 * base - 12.0) * base + 4.0) * base, sqrt(base), step(vec3(0.25), base));
	vec3 dark = base - (vec3(1.0) - 2.0 * light) * base * (vec3(1.0) - base);
	vec3 bright = base + (2.0 * light - vec3(1.0)) * (curve - base);
	return mix(dark, bright, step(vec3(0.5), light));
}

vec2 poke_normal(float degrees) {
	float angle = radians(degrees);
	return vec2(cos(angle), sin(angle));
}

vec3 poke_palette(float phase, vec3 stops[6], int count, bool mirrored) {
	float position = fract(phase) * float(count);
	if (mirrored) { position = (1.0 - abs(fract(phase) * 2.0 - 1.0)) * float(count - 1); }
	int index = int(floor(position));
	vec3 color = mix(stops[index], stops[(index + 1) % count], fract(position));
	return poke_saturate(color, poke_saturation);
}

float poke_glare_value(float radius, float inner, float outer, float center, float edge, float brightness, float contrast) {
	float radial = mix(center, edge, smoothstep(inner, outer, radius));
	return clamp((radial * brightness - 0.5) * contrast + 0.5, 0.0, 1.0);
}

float poke_glare_alpha(PokeView view) {
	return poke_glare * film_strength * mix(0.35, 1.0, smoothstep(0.0, 0.8, view.tilt));
}

float poke_etched_bar(float phase) {
	float triangle = 1.0 - abs(fract(phase) * 2.0 - 1.0);
	return floor(triangle * 5.0) * 0.10;
}

vec3 poke_radiant_finish(vec3 base, PokeView view) {
	vec2 half_pointer = mix(vec2(0.25), vec2(0.75), view.pointer);
	float half_radius = length((view.uv - half_pointer) * view.aspect);
	vec3 radial = mix(vec3(0.95), vec3(0.686, 1.0, 0.969), smoothstep(0.14, 0.95, half_radius));
	vec2 grid_uv = (view.uv - view.background_shift * 1.5) * view.aspect;
	float grid_frequency = film_density * 0.45; // 交错压纹约每六个原生像素重复
	float bar_a = poke_etched_bar(dot(grid_uv, poke_normal(45.0)) * grid_frequency);
	float bar_b = poke_etched_bar(dot(grid_uv, poke_normal(-45.0)) * grid_frequency);
	vec3 grid = poke_dodge(vec3(bar_b), vec3(bar_a)) * film_detail;
	vec3 exclusion = radial + grid - 2.0 * radial * grid;
	vec3 etch = poke_filter(exclusion, 0.50, 2.0, 1.75 * poke_saturation);
	vec3 color = mix(base, poke_dodge(base, etch), film_strength);

	// 彩色波纹与压纹反向移动，明暗交错在同一张底材上。
	vec2 wave_uv = view.uv * view.aspect * 14.0;
	float wave = abs(sin((wave_uv.x - wave_uv.y) * 1.4 + sin((wave_uv.x + wave_uv.y) * 0.9) * 0.8));
	float grooves = smoothstep(0.35, 0.75, wave) * film_detail;
	vec2 rainbow_uv = (view.uv + view.background_shift * 2.5) * view.aspect;
	vec3 spectrum = poke_palette(dot(rainbow_uv, poke_normal(55.0)) * 0.55, POKE_RADIANT_PALETTE, 6, false);
	vec3 wave_light = poke_filter(abs(vec3(grooves) - spectrum), 0.60, 3.0, 2.0);
	float wave_strength = (0.58 + 0.27 * view.ribbon) * film_strength;
	color = mix(color, poke_dodge(color, wave_light), wave_strength);

	float glints = step(0.92, finish_hash(floor(view.pixel) + vec2(13.0, 71.0))) * film_detail;
	float glitter_radial = mix(0.58, 0.15, smoothstep(0.1, 0.6, half_radius));
	vec3 glitter = poke_filter(poke_dodge(vec3(glitter_radial), vec3(glints)), 0.66, 2.0, 0.5);
	color = mix(color, poke_overlay(color, glitter), film_strength * 0.43 * film_detail);
	float glare = poke_glare_value(view.radius, 0.0, 1.05, 0.78, 0.25, 1.0, 1.5);
	return mix(color, poke_hard_light(color, vec3(glare)), poke_glare_alpha(view));
}

float poke_pillar(float phase) {
	float cycle = fract(phase);
	float first = smoothstep(0.14, 0.20, cycle) * (1.0 - smoothstep(0.21, 0.26, cycle));
	float second = smoothstep(0.27, 0.32, cycle) * (1.0 - smoothstep(0.33, 0.39, cycle));
	return max(first, second) * 0.86;
}

vec3 poke_regular_finish(vec3 base, PokeView view, vec2 normal) {
	float travel = poke_regular_travel / 0.20; // 1 对应参考层的平移幅度
	vec2 shift = view.background_shift * travel;
	vec2 spectrum_uv = (view.uv - shift * vec2(2.6, 3.5)) * view.aspect;
	vec3 spectrum = poke_palette(dot(spectrum_uv, poke_normal(110.0)) * 0.45, POKE_REGULAR_PALETTE, 5, false);
	float stripe_position = dot(view.pixel - shift * card_size * 0.45, normal);
	float stripe = step(0.5, fract(stripe_position / max(poke_regular_spacing * 0.5, 1.5)));
	float scanline = mix(0.20, 0.40, mix(0.5, stripe, film_detail));
	vec3 scan = poke_filter(poke_overlay(vec3(scanline), spectrum), 1.10, 1.10, 1.20);

	// 两组断开的窄亮柱独立扫过插画；明暗间隙用强光混合塑形。
	vec2 point = view.uv * view.aspect;
	vec2 second_normal = poke_normal(poke_regular_angle + 20.0);
	float a = dot(point, normal) / 0.42 + dot(shift, vec2(1.65, -0.50));
	float b = dot(point, second_normal) * film_density / 10.2 + dot(shift, vec2(-0.90, 0.75));
	float bars = 1.0 - (1.0 - poke_pillar(a)) * (1.0 - poke_pillar(b));
	vec3 pillars = mix(vec3(0.36), poke_filter(vec3(bars), 1.15, 1.10, 1.0), 0.74);
	vec3 color = mix(base, poke_hard_light(base, pillars), film_strength * 0.75 * film_detail);
	color = mix(color, poke_dodge(color, scan * (0.62 + 0.24 * view.ribbon)), film_strength);
	float spot = poke_glare_value(view.radius, 0.0, 0.85, 0.85, 0.0, 0.60, 4.0);
	vec3 lit_spot = clamp(color + vec3(spot - poke_luminance(color)), vec3(0.0), vec3(1.0));
	color = mix(color, lit_spot, film_strength * 0.18);
	float glare = poke_glare_value(view.radius, 0.05, 0.95, 0.95, 0.10, 0.75, 2.2);
	return mix(color, poke_overlay(color, vec3(glare)), poke_glare_alpha(view));
}

float poke_pixel_star(vec2 pixel, float cell_size, float diameter, vec2 seed, bool allow_cross) {
	vec2 cell = floor(pixel / cell_size);
	vec2 id = cell + seed;
	vec2 jitter = vec2(finish_hash(id + vec2(11.0, 47.0)), finish_hash(id + vec2(83.0, 19.0)));
	vec2 center = floor((cell + mix(vec2(0.36), vec2(0.64), jitter)) * cell_size);
	vec2 distance = abs(floor(pixel) - center);
	float radius = max(0.5, diameter * 0.52 * mix(0.89, 1.11, finish_hash(id + vec2(17.0, 51.0))));
	float disc = step(length(distance), radius);
	float arm = max(1.0, floor(radius) + 1.0);
	float cross = step(0.86, finish_hash(id + vec2(67.0, 13.0)));
	if (allow_cross && min(distance.x, distance.y) == 0.0 && max(distance.x, distance.y) <= arm) {
		disc = max(disc, cross);
	}
	return disc * min(diameter, 1.0) * step(0.62, finish_hash(id + vec2(37.0, 7.0)));
}

vec3 poke_cosmos_spectrum(PokeView view, float travel) {
	vec2 drifting = (view.uv + view.pointer * travel) * view.aspect;
	return poke_palette(dot(drifting, poke_normal(82.0)) * 0.75, POKE_COSMOS_PALETTE, 6, true);
}

vec3 poke_cosmos_finish(vec3 base, PokeView view) {
	float spacing = card_size.x / film_density;
	// 星体、十字星芒和视差偏移都按整像素寻址，星点边缘保持清晰。
	float distant = poke_pixel_star(view.pixel - round(view.background_shift * 5.0), spacing * 1.8, poke_cosmos_far_size, vec2(0.0), false);
	float middle = poke_pixel_star(view.pixel - round(view.background_shift * 12.0), spacing * 2.6, poke_cosmos_mid_size, vec2(15.0, 27.0), true);
	float nearby = poke_pixel_star(view.pixel - round(view.background_shift * 19.0), spacing * 3.45, poke_cosmos_near_size, vec2(37.0, 12.0), true);
	float central = 1.0 - smoothstep(0.12, 0.90, view.radius);
	vec3 void_tint = vec3(0.29, 0.32, 0.40) + vec3(0.11) * central + vec3(0.10) * view.ribbon;
	vec3 color = mix(base, poke_overlay(base, void_tint), film_strength * 0.64);
	vec3 back = poke_filter(poke_cosmos_spectrum(view, 0.80), 1.0, 1.0, 0.80);
	vec3 mid = poke_filter(poke_cosmos_spectrum(view, 0.70), 1.25, 1.75, 0.80);
	vec3 front = poke_filter(poke_cosmos_spectrum(view, 0.60), 1.25, 1.75, 0.80);
	float shine = film_strength * film_detail;
	color = mix(color, poke_dodge(color, back * distant * poke_cosmos_far_light), shine);
	color = mix(color, poke_overlay(color, mid), middle * poke_cosmos_mid_light * shine * 0.85);
	color = mix(color, poke_dodge(color, front * nearby * poke_cosmos_near_light), shine);
	float glare = poke_glare_value(view.radius, 0.05, 1.20, 0.85, 0.15, 0.75, 2.0);
	return mix(color, poke_overlay(color, vec3(glare)), poke_glare_alpha(view) * (0.25 + view.tilt * 0.75));
}

vec3 poke_rainbow_finish(vec3 base, PokeView view) {
	vec2 travel_a = (view.uv - view.background_shift * 0.5) * view.aspect;
	vec2 travel_b = (view.uv + view.background_shift) * view.aspect;
	vec3 rainbow_a = poke_palette(dot(travel_a, poke_normal(-30.0)) * 0.65, POKE_RAINBOW_PALETTE, 6, false);
	vec3 rainbow_b = poke_palette(dot(travel_b, poke_normal(-60.0)) * 0.75, POKE_RAINBOW_PALETTE, 6, false);
	vec2 grain = floor(view.pixel / poke_rainbow_grain_size);
	float glitter = step(0.91, finish_hash(grain + vec2(3.0, 19.0))) * film_detail;
	vec3 grain_color = poke_rainbow_grain_color.rgb;
	rainbow_a = mix(rainbow_a, poke_soft_light(rainbow_a, grain_color), glitter);
	rainbow_b = mix(rainbow_b, poke_soft_light(rainbow_b, grain_color), glitter);
	vec3 filter_a = poke_filter(rainbow_a, 0.60 + view.tilt * 0.25, 2.20, 0.75);
	vec3 filter_b = poke_filter(rainbow_b, 0.68 + view.tilt * 0.24, 2.00, 1.0);
	// 亮纸上的墨字也要保持可读，压暗由刻槽承担，底层硬光保留中灰。
	vec3 foil_grade = mix(vec3(0.5), filter_a, 0.62);
	vec3 color = mix(base, poke_hard_light(base, foil_grade), film_strength * 0.85);
	color = mix(color, poke_dodge(color, filter_b), film_strength * (0.60 + 0.40 * view.ribbon));

	// 菱形刻纹只在暗槽削减反射，亮面保持连续。
	vec2 point = (view.uv - vec2(0.5)) * view.aspect;
	vec2 axis = poke_normal(31.5);
	vec2 diamond = vec2(dot(point, axis), dot(point, vec2(-axis.y, axis.x)));
	float warp = sin(point.x * 7.0) * cos(point.y * 7.0) * 0.08;
	float contour = max(abs(diamond.x), abs(diamond.y)) + 0.35 * length(point) + warp;
	float groove = smoothstep(0.38, 0.62, abs(fract(contour * film_density * 0.32) - 0.5) * 2.0);
	vec3 cap = mix(color * 0.35, vec3(1.0), groove);
	color = mix(color, min(color, cap), (view.tilt + 0.40) * 0.60 * film_detail * film_strength);
	float glare = poke_glare_value(view.radius, 0.0, 1.15, 0.80, 0.25, 0.90, 1.75);
	return mix(color, poke_hard_light(color, vec3(glare)), poke_glare_alpha(view) * clamp(view.tilt * 0.9, 0.25, 0.9));
}

vec3 poke_finish(vec3 base, vec2 uv, vec2 force, int layer) {
	if (layer == FILM_ART_LAYER || (poke_variant == POKE_REGULAR && layer != FILM_BACKGROUND_LAYER)) { return base; }
	PokeView view;
	view.pixel = floor(uv * card_size) + vec2(0.5);
	view.uv = view.pixel / card_size;
	view.aspect = card_size / card_size.x;
	view.pointer = clamp(vec2(0.5) + force * 0.5, vec2(0.0), vec2(1.0));
	view.background_shift = mix(vec2(0.37, 0.33), vec2(0.63, 0.67), view.pointer) - vec2(0.5);
	view.radius = length((view.uv - view.pointer) * view.aspect);
	view.tilt = min(length(force), 1.0);
	vec2 normal = poke_normal(poke_variant == POKE_REGULAR ? poke_regular_angle : 32.0);
	float travel = poke_variant == POKE_REGULAR ? poke_regular_travel : 0.18; // 宽光带平移幅度，各纹理层另有各自的视差
	vec2 foil_delta = (view.uv - vec2(0.5) - force * travel) * card_size / card_size.x;
	float across_band = abs(dot(foil_delta, normal));
	float half_width = poke_band_width * 0.5;
	view.ribbon = 1.0 - smoothstep(half_width * 0.45, half_width * 1.55, across_band);

	// 反闪与晕染保留已经验收的版本，用原有的浮点计算顺序保留基准画面。
	if (poke_variant == POKE_REVERSE || poke_variant == POKE_AMAZING) {
		float baseline_radius = length((view.uv - vec2(0.5) - force * 0.5) * card_size / card_size.x);
		if (poke_variant == POKE_REVERSE) { return poke_reverse_finish(base, view.pixel, view.uv, force, view.ribbon, baseline_radius, layer); }
		return poke_amazing_finish(base, view.pixel, view.uv, force, view.ribbon, baseline_radius);
	}
	if (poke_variant == POKE_REGULAR) { return poke_regular_finish(base, view, normal); }
	if (poke_variant == POKE_COSMOS) { return poke_cosmos_finish(base, view); }
	if (poke_variant == POKE_RAINBOW) { return poke_rainbow_finish(base, view); }
	return poke_radiant_finish(base, view);
}
