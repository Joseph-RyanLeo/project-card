// 实验薄膜工艺；纹理固定在卡面坐标，反光随鼠标运动，不依赖时间或游戏随机数。
uniform int film_kind = 0; // 0停用、1磨砂闪、2指纹闪、3星砂闪试样、4 Poke 闪试样
uniform float film_strength = 0.8; // 膜层反射幅度
uniform float film_density = 140.0; // 颗粒或刻纹的重复密度
uniform float film_detail = 0.65; // 颗粒起伏或曲纹弯曲程度
uniform float film_iridescence = 0.55; // 指纹闪的彩色反射比例
uniform float film_angle = 0.0; // 固定刻纹方向的整体旋转角度
uniform float frosted_shadow_visibility = 0.20; // 磨砂闪在未受光处保留的颗粒强度比例
uniform sampler2D starsand_background_pattern : hint_default_white, filter_nearest, repeat_disable;
uniform sampler2D starsand_pattern_4x : hint_default_white, filter_nearest, repeat_disable;
uniform bool starsand_use_pattern_4x = false;
uniform float starsand_saturation = 0.95; // 底膜和星砂的荧光饱和度
uniform float starsand_painted_mix = 1.0; // 卡面底材从原抖动过渡到手绘纹样的比例
uniform float starsand_ambient = 0.19; // 光带以外的低亮反光强度
uniform float starsand_pattern_contrast = 0.70; // 星砂闪受光区的像素纹路对比
uniform float starsand_edge_coverage = 0.25; // 柔边的亮像素占比
uniform float starsand_core_coverage = 0.75; // 核心的亮像素占比
uniform float starsand_band_angle = 73.0; // 光带起始角度，90度时垂直于指向方向
uniform float starsand_band_core = 0.075; // 光带核心半宽
uniform float starsand_band_feather = 0.20; // 核心每侧的柔边宽度
uniform float starsand_travel_x = 0.42; // 左右倾斜带来的光带移动量
uniform float starsand_travel_y = -0.30; // 上下倾斜带来的光带移动量
uniform float starsand_rest_light = 0.40; // 正视时的相对反光亮度
uniform float starsand_full_tilt = 0.55; // 光带达到满亮所需的倾斜量
uniform float starsand_core_density = 0.75; // 光带中心用细密点阵替代星砂的程度
uniform float starsand_grain_size = 1.5; // 星砂基准宽度，单位为卡面原生像素
uniform float starsand_size_variation = 0.85; // 星砂大小的混合幅度
uniform float starsand_bright_fraction = 0.22; // 可以出现强反光的星砂占比
uniform float starsand_grain_response = 0.44; // 单颗星砂可见反光的倾斜范围
const int FILM_ART_LAYER = 0;
const int FILM_BACKGROUND_LAYER = 1;
const int FILM_FRAME_LAYER = 2;
float frosted_grain_mask(vec2 point) {
	float footprint = max(length(dFdx(point)), length(dFdy(point)));
	if (footprint >= 1.05) { return 0.0; }
	const float SITE_JITTER = 0.65; // 颗粒中心的最大偏移跨度，打散边界而不露出方格
	const float GRAIN_CUTOFF = 0.60; // 亮颗粒约占四成，相邻亮区自然连片
	vec2 cell = floor(point);
	vec2 local = fract(point);
	vec2 winner = cell;
	float nearest = 8.0;
	for (int row = -1; row <= 1; row++) {
		for (int column = -1; column <= 1; column++) {
			vec2 step_cell = vec2(float(column), float(row));
			vec2 candidate = cell + step_cell;
			vec2 site = step_cell + vec2(0.5) + SITE_JITTER *
				(vec2(finish_hash(candidate + vec2(17.0, 0.0)), finish_hash(candidate + vec2(0.0, 41.0))) - vec2(0.5));
			vec2 delta = local - site;
			float distance_squared = dot(delta, delta);
			if (distance_squared < nearest) {
				nearest = distance_squared;
				winner = candidate;
			}
		}
	}
	float resolved = 1.0 - smoothstep(0.50, 1.05, footprint);
	return step(GRAIN_CUTOFF, finish_hash(winner)) * resolved;
}

// 抗锯齿细纹：缩回收藏中的小卡时，逐渐取平均，避免细线变成闪烁摩尔纹。
float film_ridge(float phase) {
	float footprint = max(fwidth(phase), 0.001);
	float ridge = smoothstep(0.38 - footprint, 0.38 + footprint, abs(fract(phase) - 0.5));
	return mix(ridge, 0.24, smoothstep(0.3, 0.9, footprint));
}

vec3 starsand_tint(float hue) {
	const float COLOR_STEPS = 18.0; // 沿色环分出的荧光色档数
	vec3 rainbow = card_rainbow_palette(floor(fract(hue) * COLOR_STEPS) / COLOR_STEPS);
	return mix(vec3(1.0), rainbow, starsand_saturation);
}

float starsand_matrix_weight(float distance_from_band) {
	const float TRANSITION_WIDTH = 0.80; // 点阵向外围过渡的距离相对于光带柔边的比例
	float edge = starsand_band_core + starsand_band_feather * TRANSITION_WIDTH;
	float fade = 1.0 - smoothstep(starsand_band_core, edge, distance_from_band);
	return smoothstep(0.0, 0.75, starsand_core_density * fade);
}

float starsand_dither_threshold(ivec2 index) {
	// Bayer 4×4：两个2×2的像素位组合成16档固定阈值。
	ivec2 low_bit = index & ivec2(1);
	ivec2 high_bit = (index >> 1) & ivec2(1);
	int inner_rank = 2 * (low_bit.x ^ low_bit.y) + low_bit.y;
	int outer_rank = 2 * (high_bit.x ^ high_bit.y) + high_bit.y;
	return (float(4 * inner_rank + outer_rank) + 0.5) / 16.0;
}

vec3 starsand_finish(vec3 base, vec2 uv, vec2 force) {
	vec2 pixel = uv * card_size;
	float pixel_span = max(length(dFdx(pixel)), length(dFdy(pixel)));
	ivec2 index = ivec2(floor(pixel));
	float threshold = starsand_dither_threshold(index);
	float angle = radians(starsand_band_angle - 90.0);
	vec2 pointer_direction = normalize(card_flash_gradient(force, flash_direction_force, card_size, vec2(1.0, 0.0)));
	vec2 band_normal = pointer_direction * cos(angle) + vec2(-pointer_direction.y, pointer_direction.x) * sin(angle);
	// 底膜与点阵在同一个原生像素中心计算光带和色相。
	vec2 centered_pixel = (vec2(index) + vec2(0.5) - card_size * 0.5) / card_size.x;
	// 扫光位置跟随卡面坐标，法线掉头时亮区仍在鼠标这一侧。
	vec2 sweep_position = force * vec2(starsand_travel_x, -starsand_travel_y);
	float across_band = dot(centered_pixel - sweep_position, band_normal);
	float band = 1.0 - smoothstep(starsand_band_core, starsand_band_core + starsand_band_feather, abs(across_band));
	const float EDGE_START = 0.28; // 到此强度才达到设定的柔边覆盖率，外围继续渐隐
	float coverage = mix(starsand_edge_coverage, starsand_core_coverage, smoothstep(EDGE_START, 1.0, band))
		* smoothstep(0.0, EDGE_START, band);
	float lit_pixel = step(threshold, coverage);
	float dither = 1.0 - smoothstep(0.65, 1.25, pixel_span);
	// 覆盖率越高，一个 4×4 格里达到阈值的像素就越多；缩小时平滑回同等覆盖的平均亮度。
	float film = mix(coverage, lit_pixel, dither * starsand_pattern_contrast);
	float ambient_pattern = mix(0.33, step(threshold, 0.33), dither * starsand_pattern_contrast);
	if (starsand_painted_mix > 0.0) {
		// 背景、卡框和名牌共用整张裸卡的坐标，纹样沿底材连续取样。
		float coarse_pattern = texture(starsand_background_pattern, uv).a;
		ambient_pattern = mix(ambient_pattern, coarse_pattern, starsand_painted_mix);
		float painted_reflection = coverage * coarse_pattern;
		if (starsand_use_pattern_4x) {
			// 每组 2×2 个细像素共用阈值，使点亮阈值不偏向棋盘纹样的某一半。
			ivec2 fine_block = ivec2(floor(uv * vec2(textureSize(starsand_pattern_4x, 0)))) >> 1;
			float replace_amount = starsand_matrix_weight(abs(across_band));
			if (replace_amount >= starsand_dither_threshold(fine_block)) {
				// 光带越靠中心越多细点亮起。平方曲线在较高覆盖率下也留下暗点。
				float reveal_threshold = starsand_dither_threshold(fine_block + ivec2(1, 2));
				float fine_lit = step(reveal_threshold, coverage * coverage);
				painted_reflection = texture(starsand_pattern_4x, uv).a * fine_lit;
			}
		}
		film = mix(film, painted_reflection, starsand_painted_mix);
	}
	float tilt = smoothstep(0.0, starsand_full_tilt, length(force));
	float intensity = film_strength * mix(starsand_rest_light, 1.0, tilt);
	float color_shift = dot(force, vec2(0.30, -0.22)); // 光带倾斜时的色相偏移
	vec2 pixel_uv = (vec2(index) + vec2(0.5)) / card_size;
	vec3 light_color = starsand_tint(card_rainbow_phase(pixel_uv) + color_shift);
	float neon_gain = mix(1.0, 1.25 + band * 0.20, starsand_saturation);
	float base_reflection = min(film * intensity * neon_gain, 1.0);
	if (starsand_core_density > 0.0 && starsand_painted_mix < 1.0) {
		// 交错点阵逐个点亮整像素，缩小时按占空比取平均。
		ivec2 low_bit = index & ivec2(1);
		float dot_mask = mix(0.5, 1.0 - float(low_bit.x ^ low_bit.y), dither);
		float dot_brightness = mix(0.14, 0.42, tilt) * film_detail * sqrt(film_density);
		float dot_reflection = dot_mask * dot_brightness * starsand_matrix_weight(abs(across_band)) * (1.0 - starsand_painted_mix);
		base_reflection = mix(base_reflection, 1.0, dot_reflection);
	}
	// 外围反射使用原生底纹，主光带移走后仍会随倾角换色。
	float ambient = ambient_pattern * (1.0 - band) * starsand_ambient * intensity;
	vec3 reflected_color = base + (vec3(1.0) - base) * light_color * mix(base_reflection, 1.0, ambient);
	if (film_density == 0.0 || film_detail == 0.0) { return reflected_color; }

	const float CELL_SIZE = 4.0; // 颗粒候选格宽，给大小方块保留间距
	const float MAX_GRAIN_RADIUS = 1.5; // 颗粒中心离格边至少这么远，避免大块被截断
	const float CENTER_STEP = 0.25; // 颗粒中心对齐到四倍合成的像素网格
	vec2 cell = floor(pixel / CELL_SIZE);
	if (finish_hash(cell + vec2(43.0, 3.0)) >= film_density) { return reflected_color; }
	vec2 center_noise = vec2(finish_hash(cell + vec2(11.0, 31.0)), finish_hash(cell + vec2(71.0, 7.0)));
	float center_steps = (CELL_SIZE - 2.0 * MAX_GRAIN_RADIUS) / CENTER_STEP + 1.0;
	vec2 center = vec2(MAX_GRAIN_RADIUS) + floor(center_noise * center_steps) * CENTER_STEP;
	vec2 center_on_card = (cell * CELL_SIZE + center - card_size * 0.5) / card_size.x;
	float center_distance = abs(dot(center_on_card - sweep_position, band_normal));
	// 按颗粒中心交接，过渡带里的大块会整块淡出。
	float grain_weight = 1.0 - starsand_matrix_weight(center_distance);
	if (grain_weight <= 0.0) { return reflected_color; }
	float size_seed = finish_hash(cell + vec2(83.0, 43.0));
	float size_ratio = mix(1.0, mix(0.48, 1.90, pow(size_seed, 1.5)), starsand_size_variation);
	float grain_size = clamp(round(starsand_grain_size * size_ratio / CENTER_STEP) * CENTER_STEP, 0.5, 2.0 * MAX_GRAIN_RADIUS);
	vec2 delta = mod(pixel, CELL_SIZE) - center;
	vec2 half_size = vec2(grain_size * 0.5);
	if (any(lessThan(delta, -half_size)) || any(greaterThanEqual(delta, half_size))) { return reflected_color; }

	// 每颗砂有自己的反光方向，鼠标倾斜只改变亮度，不移动或重抽砂点。
	vec2 direction_noise = vec2(finish_hash(cell + vec2(53.0, 17.0)), finish_hash(cell + vec2(5.0, 97.0)));
	vec2 grain_direction = (direction_noise * 2.0 - 1.0) * 0.92;
	vec2 reflection_direction = force * 0.88 + vec2(-0.10, -0.10);
	float glint = 1.0 - smoothstep(0.10, starsand_grain_response, distance(reflection_direction, grain_direction));
	float bright_grain = step(1.0 - starsand_bright_fraction, finish_hash(cell + vec2(29.0, 61.0)));
	// 少量亮砂对准反光方向时整块高亮，色相随倾斜偏移。
	float reflection = glint * 0.35 + bright_grain * glint * glint;
	float grain_resolved = 1.0 - smoothstep(0.68, 1.50, pixel_span / grain_size);
	vec3 grain_color = starsand_tint(finish_hash(cell + vec2(37.0, 73.0)) + color_shift);
	return reflected_color + grain_color * (reflection * grain_resolved * grain_weight * film_detail);
}

#include "res://shaders/card_poke_foil.gdshaderinc"

vec3 card_film_finish(vec3 base, vec2 uv, vec2 region_uv, vec2 force, int layer) {
	if (film_kind == 3) { return layer == FILM_ART_LAYER ? base : starsand_finish(base, uv, force); }
	if (film_kind == 4) { return poke_finish(base, uv, force, layer); }
	if (film_kind == 1 && layer == FILM_ART_LAYER) { return base; }
	vec2 point = (uv - vec2(0.5)) * vec2(1.0, 1.3);
	float angle = radians(film_angle);
	mat2 rotation = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec2 p = rotation * point;
	// 反光方向使用闪卡的真实像素梯度，刻纹旋转只影响固定纹理。
	float rest_angle = radians(flash_angle_degrees);
	vec2 rest_direction = vec2(cos(rest_angle), sin(rest_angle));
	vec2 gradient = card_flash_gradient(force, flash_direction_force, card_size + foil_padding * 2.0, rest_direction);
	float phase = dot((uv - vec2(0.5)) * card_size, gradient) - dot(force, vec2(0.38, -0.26));
	float beam = pow(0.5 + 0.5 * cos(phase * 6.283185), 4.0);
	vec2 light_delta = point - force * vec2(0.48, 0.62);
	float glare = exp(-dot(light_delta, light_delta) * 5.0);
	float tilt = min(length(force), 1.0);
	vec3 tint = vec3(1.0);
	float relief;
	float reflection;
	if (film_kind == 1) {
		const float GRAIN_REFLECTION = 0.16; // 分辨得出的亮颗粒使用同一白色反射强度
		float illumination = smoothstep(0.20, 0.70, max(beam, glare * 0.65));
		float grain_visibility = mix(frosted_shadow_visibility, 1.0, illumination);
		float grain = frosted_grain_mask(p * film_density) * GRAIN_REFLECTION * film_detail * grain_visibility;
		relief = 1.0;
		reflection = beam * 0.3 + glare * 0.18 + 0.02 + grain;

	} else {
		float grooves;
		float orientation;
		if (layer == FILM_ART_LAYER) {
			// 整个人物只使用同一套连续弧纹，不再按上／左／右切换纹理中心。
			vec2 center = vec2(0.44, 0.12);
			vec2 local = rotation * ((region_uv - center) * vec2(1.0, 1.2));
			float bend = local.x + film_detail * (local.y * local.y * 0.7 + sin(local.y * 2.8) * 0.14);
			grooves = film_ridge(bend * film_density);
			orientation = atan(local.y * film_detail, 0.65);
		} else {
			// 背景与外框共用整卡坐标下的放射交织纹。
			vec2 radial = p - vec2(-0.12, 0.2);
			float radius = length(radial);
			float polar = atan(radial.y, radial.x);
			grooves = film_ridge((polar * 0.13 + radius * film_detail * 0.35) * film_density);
			grooves = max(grooves, film_ridge(radius * film_density * 0.7) * 0.4);
			orientation = polar;
		}
		float directional = 0.45 + 0.55 * pow(0.5 + 0.5 * cos(orientation * 2.0 - force.x * 2.4 + force.y * 1.6), 2.0);
		relief = 1.0 - (1.0 - grooves) * 0.1 * film_strength;
		reflection = (0.04 + beam * 0.3 + glare * 0.1) * (0.2 + grooves * 1.1) * directional;
		tint = mix(vec3(1.0), finish_spectrum(phase * 1.8 + orientation * 0.12), film_iridescence);
	}
	return base * relief + tint * reflection * film_strength * (0.65 + tilt * 0.35);
}
