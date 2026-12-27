shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform vec2 header_size; // 准备栏按实际显示尺寸传入，含底影留白
uniform float charge : hint_range(0.0, 1.0) = 0.0; // 由未释放令牌数量计算的常态亮度
uniform float brightness_gain = 0.0; // 令牌数趋于饱和时的亮度增幅
uniform float saturation_gain = 0.0; // 令牌数趋于饱和时的饱和度增幅
uniform float release_glow : hint_range(0.0, 1.0) = 0.0; // 释放动画从零到峰值的进度
uniform float release_strength = 0.0; // 峰值边缘光强度倍率
const float GLOW_MARGIN = 3.0; // 四边留出的外发光像素
const vec3 GOLD = vec3(1.0, 0.78, 0.32);
varying vec4 item_tint;

void vertex() {
	item_tint = COLOR;
	VERTEX += (UV * 2.0 - 1.0) * GLOW_MARGIN;
}

void fragment() {
	vec2 pixel = (UV - 0.5) * (header_size + 2.0 * GLOW_MARGIN);
	vec2 source_uv = pixel / header_size + 0.5;
	vec4 source = texture(TEXTURE, clamp(source_uv, vec2(0.0), vec2(1.0)));
	if (any(lessThan(source_uv, vec2(0.0))) || any(greaterThanEqual(source_uv, vec2(1.0)))) {
		source.a = 0.0;
	}
	float luminance = dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 lit_color = clamp(mix(vec3(luminance), source.rgb, 1.0 + saturation_gain * charge) * (1.0 + brightness_gain * charge), 0.0, 1.0);

	// 发光线沿方座的四条直边和四个切角。底影留白不计入方座。
	float cut = header_size.x * 0.12;
	vec2 edge = abs(pixel + vec2(0.0, (header_size.y - header_size.x) * 0.5)) - header_size.x * 0.5;
	float distance_to_frame = max(max(edge.x, edge.y), (edge.x + edge.y + cut) * 0.70710678) + 1.5;
	float glow = release_glow * release_strength;
	float frame_light = (1.0 - smoothstep(0.4, 2.8, abs(distance_to_frame))) * glow;
	float halo = (1.0 - smoothstep(0.0, GLOW_MARGIN + 1.5, max(distance_to_frame, 0.0))) * glow * 0.65;
	// 增饱和度会压暗部分色道，直接输出负差值会被截为零。
	// 预乘混合先保留尽可能多的带网点底图，再补齐每个色道缺少的光。
	vec3 target = mix(lit_color, GOLD, min(frame_light, 1.0));
	vec3 loss = (source.rgb - target) / max(source.rgb, vec3(1.0 / 255.0));
	float cover = max(0.0, max(max(loss.r, loss.g), loss.b));
	float outer = min(halo, 1.0) * (1.0 - source.a);
	vec3 gain = (target - source.rgb * (1.0 - cover)) * source.a;
	COLOR = vec4(gain + GOLD * outer, cover * source.a + outer) * vec4(item_tint.rgb, 1.0) * item_tint.a;
}
