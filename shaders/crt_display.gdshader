shader_type canvas_item;
render_mode unshaded;

uniform sampler2D game_screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.42; // 扫描线与亮部微光的混合强度
uniform float output_scale = 1.0; // 游戏逻辑像素到窗口像素的显示倍率
uniform vec2 curvature = vec2(0.0); // 横向与纵向的曲面变形，由显示壳同步给鼠标坐标换算
uniform sampler2D resume_preview : filter_nearest, repeat_disable; // 放大后显像管最后一帧
uniform float resume_reveal : hint_range(0.0, 1.0) = 1.0; // 从关卡预览切换到稳定局内画面的进度
uniform float resume_palette : hint_range(0.0, 1.0) = 0.0; // 从锁定九色到恢复原画面色彩的混合权重
uniform float reveal_seam_width : hint_range(0.0, 0.08, 0.001) = 0.026; // 过渡接缝最多占屏幕宽度的比例
uniform float reveal_seam_saturation : hint_range(0.0, 1.0) = 0.22; // 接缝保留底图色彩的比例
uniform float reveal_seam_brightness : hint_range(0.0, 1.0) = 0.68; // 接缝的相对亮度

const float SCANLINE_MODULATION = 0.078; // 满强度时横纹围绕原亮度上下波动的最大比例
const float SCANLINE_CHROMA = 0.09; // 满强度时红蓝彩纹的幅度
const vec3 SCANLINE_COLOR_PHASES = vec3(-1.15, 0.24, 1.85); // 红绿蓝亮峰在同一横纹周期内的错位，单位为弧度
const vec3 LUMINANCE_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);
const float SCANLINE_MIN_PERIOD = 6.0; // 一组横纹占据的最小屏幕像素数，给明暗过渡留足像素
const float SCANLINE_PERIOD_PER_SCALE = 4.0; // 窗口放大时横纹周期随倍率增加的系数
const float SCANLINE_STRENGTH_CURVE = 1.6; // 减缓低档起步，给微弱横纹保留更多刻度
const float SPILL_GAIN = 0.09; // 满强度时邻近亮部的微光比例
const float BORDER_FEATHER_PIXELS = 0.85; // 曲面外缘的像素过渡，减少弧线的锯齿
const vec3 BEZEL_COLOR = vec3(0.014, 0.012, 0.016); // 弯曲画面外的深色边框

// 电视机色板.aseprite 中不透明的九个条目，使用窗口帧的 RGB 通道值。
const vec3 RESUME_PALETTE[9] = {
	vec3(34.0, 28.0, 46.0) / 255.0,
	vec3(32.0, 21.0, 51.0) / 255.0,
	vec3(42.0, 43.0, 64.0) / 255.0,
	vec3(29.0, 93.0, 117.0) / 255.0,
	vec3(51.0, 94.0, 106.0) / 255.0,
	vec3(106.0, 177.0, 167.0) / 255.0,
	vec3(142.0, 229.0, 201.0) / 255.0,
	vec3(170.0, 224.0, 199.0) / 255.0,
	vec3(232.0, 232.0, 232.0) / 255.0
};
const float REVEAL_BAND_EDGES[4] = {0.0, 0.28, 0.66, 1.0}; // 上中下三段的分界
const float REVEAL_STAGGER = 0.20; // 最后一区比第一区晚启动的动画比例
const float REVEAL_SLIDE = 0.25; // 前后画面在各自遮罩内横移的幅度
const float REVEAL_EDGE_STEP = 0.021; // 每段切片内部的阶梯状横移幅度

vec3 closest_resume_color(vec3 rgb) {
	vec3 closest = RESUME_PALETTE[0];
	float best_distance = 4.0;
	for (int i = 0; i < 9; i++) {
		vec3 difference = rgb - RESUME_PALETTE[i];
		float distance_squared = dot(difference, difference);
		if (distance_squared < best_distance) {
			best_distance = distance_squared;
			closest = RESUME_PALETTE[i];
		}
	}
	return closest;
}

// 曲面变换只移动采样点。兼容渲染器的屏幕拷贝即使标有 nearest 也可能按小数坐标插值。
vec3 signal_pixel(vec2 uv) {
	ivec2 extent = textureSize(game_screen, 0);
	ivec2 pixel = clamp(ivec2(uv * vec2(extent)), ivec2(0), extent - ivec2(1));
	return texelFetch(game_screen, pixel, 0).rgb;
}

vec3 gameplay_signal(vec2 uv, vec2 pixel_size, float pixel_row) {
	// crt_projection.gd 使用同一公式把可见的指针位置换回原画布。
	vec2 centered = uv * 2.0 - 1.0;
	vec2 source_uv = (centered * (1.0 + curvature * centered.yx * centered.yx) + 1.0) * 0.5;
	vec3 original = signal_pixel(source_uv);
	vec3 picture = original;
	if (scanline_strength > 0.0) {
		float amount = pow(scanline_strength, SCANLINE_STRENGTH_CURVE);
		float period = max(SCANLINE_MIN_PERIOD, round(output_scale * SCANLINE_PERIOD_PER_SCALE));
		float phase = TAU * (pixel_row - 0.5) / period;
		vec2 source_step = pixel_size * max(1.0, output_scale);
		vec3 neighbors = (
			signal_pixel(source_uv + vec2(source_step.x, 0.0))
			+ signal_pixel(source_uv - vec2(source_step.x, 0.0))
			+ signal_pixel(source_uv + vec2(0.0, source_step.y))
			+ signal_pixel(source_uv - vec2(0.0, source_step.y))
		) * 0.25;
		vec3 spill = max(neighbors - max(original, vec3(0.48)), vec3(0.0)) * SPILL_GAIN;
		// 围绕原画面的亮度交替增减，使纯色区域的横纹柔和并保持平均亮度。
		float modulation = SCANLINE_MODULATION * cos(phase);
		vec3 chroma = cos(vec3(phase) + SCANLINE_COLOR_PHASES);
		// 扣去色纹带来的亮度增量，使红蓝变化与横纹原有的明暗各自成立。
		chroma -= vec3(dot(chroma, LUMINANCE_WEIGHTS));
		float luma = dot(original, LUMINANCE_WEIGHTS);
		float color_light = luma * (1.0 - smoothstep(0.83, 1.0, luma));
		picture += amount * (original * modulation + chroma * (color_light * SCANLINE_CHROMA) + spill);
	}
	if (curvature.x > 0.0 || curvature.y > 0.0) {
		vec2 overshoot = max(-source_uv, source_uv - 1.0) / pixel_size;
		float bezel = smoothstep(-BORDER_FEATHER_PIXELS, BORDER_FEATHER_PIXELS, max(overshoot.x, overshoot.y));
		picture = mix(picture, BEZEL_COLOR, bezel);
	}
	// 局内帧的扫描线、卡牌、HUD 和边缘一起锁色。
	if (resume_palette > 0.0) {
		picture = mix(picture, closest_resume_color(picture), resume_palette);
	}
	return picture;
}

vec3 resume_panel_reveal(vec2 uv, vec2 pixel_size, float pixel_row) {
	// 各段独立滑入。段内三层遮罩略微错开，切口呈阶梯状，源画面保持原比例。
	int band = int(step(REVEAL_BAND_EDGES[1], uv.y) + step(REVEAL_BAND_EDGES[2], uv.y));
	float top = REVEAL_BAND_EDGES[band];
	float bottom = REVEAL_BAND_EDGES[band + 1];
	float tier = floor((uv.y - top) / (bottom - top) * 3.0) - 1.0;
	float delay = float(band) * REVEAL_STAGGER * 0.5;
	float travel = smoothstep(0.0, 1.0 - REVEAL_STAGGER, resume_reveal - delay);
	float motion = sin(PI * travel);
	bool from_right = band == 1;
	float direction = from_right ? -1.0 : 1.0;
	float along = from_right ? 1.0 - uv.x : uv.x;
	float edge = travel + direction * tier * REVEAL_EDGE_STEP * motion;
	vec3 picture;
	if (along >= edge) {
		vec2 outgoing = uv - vec2(direction * travel * REVEAL_SLIDE, 0.0);
		picture = texture(resume_preview, outgoing).rgb;
	} else {
		vec2 incoming = uv + vec2(direction * (1.0 - travel) * REVEAL_SLIDE, 0.0);
		picture = gameplay_signal(incoming, pixel_size, pixel_row);
	}
	// 复用接缝下的画面像素作局部降饱和与压暗，保留像素纹理。
	if (abs(along - edge) < reveal_seam_width * motion * 0.5) {
		float luminance = dot(picture, LUMINANCE_WEIGHTS);
		picture = mix(vec3(luminance), picture, reveal_seam_saturation) * reveal_seam_brightness;
	}
	return picture;
}

void fragment() {
	vec3 picture = resume_reveal < 1.0
		? resume_panel_reveal(SCREEN_UV, SCREEN_PIXEL_SIZE, FRAGCOORD.y)
		: gameplay_signal(SCREEN_UV, SCREEN_PIXEL_SIZE, FRAGCOORD.y);
	COLOR = vec4(picture, 1.0);
}
