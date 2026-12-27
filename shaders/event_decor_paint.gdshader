shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/pixel_shadow.gdshaderinc"
#include "res://shaders/woodland_weather.gdshaderinc"
#include "res://shaders/woodland_foliage.gdshaderinc"

// 各种涂装共用柔光方向，单独控制高光和轮廓反射，保留暗部的体积感。
uniform float gloss_strength : hint_range(0.0, 1.0);
uniform vec3 sun_dir = vec3(-0.64, 0.46, 0.61);
uniform vec3 sun_tint = vec3(0.86, 0.80, 0.71);
uniform vec3 sky_tint = vec3(0.37, 0.40, 0.51);
uniform vec3 torch_tint;
uniform vec4 lamps;
uniform vec2 torch_energy = vec2(0.0);
varying float base_height;
void vertex() {
	base_height = VERTEX.y;
	if (grove_foliage) VERTEX = leaf_breeze(VERTEX, COLOR.rgb, MODEL_MATRIX);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 key = normalize(sun_dir);
	// 前景为两倍采样，换算为战场坐标后按两侧火源距离衰减。
	vec2 pos = vec2(640.0, 174.0) + (FRAGCOORD.xy - VIEWPORT_SIZE * 0.5) * vec2(0.5, -0.5);
	vec2 dist = vec2(distance(pos, lamps.xy), distance(pos, lamps.zw));
	vec3 fire = torch_tint * dot(torch_energy, 1.0 - smoothstep(vec2(0.0), vec2(420.0), dist)) * 0.22;
	vec3 back = normalize(vec3(0.50, 0.83, -0.31));
	vec3 front = vec3(0.0, 0.0, 1.0);
	float wrap = max(dot(n, key) * 0.79 + 0.21, 0.0);
	float edge = max(dot(n, back), 0.0);
	float gloss = max(dot(n, normalize(key + front)), 0.0);
	float strip = max(dot(n, normalize(back + front)), 0.0);
	float rim = pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0);
	// 背光和根部接触处一起过渡，高光仍在涂装之后叠加。
	float contact = 1.0 - smoothstep(0.03, 0.56, base_height); // 从摆件底面向上逐渐减轻遮蔽，单位为模型米
	float shadow = 1.0 - wrap * (1.0 - 0.45 * contact);
	vec2 pixel = FRAGCOORD.xy * 0.5; // 先把事件板两倍采样坐标换算成游戏像素
	float weight = smoothstep(0.32, 0.68, shadow + 0.38 * contact);
	wrap = 1.0 - mix(shadow, pixel_shadow(shadow, pixel), weight);
	vec3 fill = sky_tint * (1.0 + 0.45 * edge) + fire;
	// 背光面与托盘共用两像素网点，太阳落山后仍保留暗部层次。
	float shade = 0.78 * weight * shadow;
	fill *= 1.0 + (shade - pixel_shadow(shade, pixel)) * 0.54;
	vec3 paint = COLOR.rgb * (fill + sun_tint * wrap);
	paint *= 1.0 - 0.22 * contact;
	float coating = smoothstep(0.0, 0.16, max(COLOR.r, max(COLOR.g, COLOR.b)));
	vec3 shine = vec3(1.0, 0.95, 0.83) * (0.29 * pow(gloss, 51.0) + 0.058 * pow(gloss, 10.0));
	shine += vec3(0.73, 0.86, 1.0) * (0.40 * pow(strip, 52.0) + 0.10 * pow(strip, 14.0) + 0.16 * edge * rim);
	vec3 color = paint + shine * (sun_tint + fire + sky_tint * 0.24) * gloss_strength * (0.35 + 0.65 * coating);
	if (grove_foliage) color = leaf_glaze(color, COLOR.rgb, n, key);
	color = OUTPUT_IS_SRGB ? max(vec3(0.0), 1.055 * pow(color, vec3(1.0 / 2.4)) - 0.055) : color;
	if (grove_enabled) {
		// 视口中心与托盘中心重合，雨丝和斜光使用从上往下的屏幕坐标。
		vec2 board = vec2(451.0, 174.0) + (FRAGCOORD.xy - VIEWPORT_SIZE * 0.5) * 0.5;
		color = grove_weather(color, board, clamp(wrap, 0.0, 1.0));
	}
	ALBEDO = color;
}
