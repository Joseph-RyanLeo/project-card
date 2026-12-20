shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/pixel_gold_foil.gdshaderinc"

uniform float night;
uniform vec3 sky;
uniform vec3 sunlight;
uniform float sun_x;
uniform vec2 flame;
uniform vec4 lamps;
varying vec4 tint;
varying vec2 local;
varying vec2 board;

void vertex() {
	tint = COLOR;
	local = VERTEX / vec2(166.0, 136.0);
	board = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	// 悬停时牌背在独立的小画布合成，还原到牌堆的桌面位置。
	vec2 pos = SCREEN_PIXEL_SIZE.x > 1.0 / 400.0 ? vec2(557.0, 88.0) + local * vec2(166.0, 136.0) : board;
	vec2 dist = vec2(distance(pos, lamps.xy), distance(pos, lamps.zw));
	float warmth = dot(flame, 1.0 - smoothstep(vec2(0.0), vec2(580.0), dist));
	vec3 incident = sky + sunlight + warmth * vec3(0.19, 0.09, 0.025);
	// 纸张只接收漫反射，塔罗金墨额外反射流光。
	if (distance(src.rgb, vec3(207.0, 163.0, 69.0) / 255.0) < 0.008) {
		float sweep = pixel_gold_foil_weight(local * 0.76, vec2(sun_x * 0.55 - TIME * 0.37, 0.0));
		float band = 0.5 + 0.5 * cos(dot(local, vec2(4.2, 6.1)) + sun_x * 2.8 - TIME * 1.57);
		vec3 gold = mix(vec3(0.82, 0.48, 0.13), vec3(1.0, 0.81, 0.34), band);
		src.rgb = gold * (0.69 - night * 0.20 + incident * 0.31)
			+ vec3(1.0, 0.94, 0.76) * sweep * (0.43 + incident * 0.21) * (1.0 - 0.66 * night);
	} else {
		src.rgb *= sqrt(0.18 + 0.70 * incident);
	}
	COLOR = src * tint;
}
