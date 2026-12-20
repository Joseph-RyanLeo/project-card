shader_type spatial;
render_mode unshaded;
#include "res://shaders/pixel_shadow.gdshaderinc"

uniform float reveal = 0.0; // 宝藏反光强度，闭合为 0
uniform float samples_per_pixel = 2.0; // 透明视口相对逻辑画布的倍率

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 key = normalize(vec3(-0.58, 0.64, 0.68));
	vec3 rim = normalize(vec3(0.63, 0.74, -0.34));
	vec3 front = vec3(0.0, 0.0, 1.0);
	vec2 pixel = FRAGCOORD.xy / samples_per_pixel;
	float wrap = clamp(0.26 + 0.79 * dot(n, key), 0.0, 1.0);
	float level = 0.39 + 0.82 * wrap;
	float light = mix(level, pixel_light(level, pixel), 1.0 - smoothstep(0.68, 1.0, level));
	vec3 paint = COLOR.rgb * (vec3(0.94, 0.97, 1.06) * light + vec3(0.20, 0.08, 0.0) * wrap);

	// 手绘底色和倒角保留连续采样，高光只在上光的亮色部位加强。
	float coat = smoothstep(0.04, 0.58, max(COLOR.g, COLOR.b));
	float crystal = smoothstep(0.08, 0.44, COLOR.b - COLOR.r);
	float key_gloss = max(dot(n, normalize(key + front)), 0.0);
	float rim_gloss = max(dot(n, normalize(rim + front)), 0.0);
	paint += vec3(1.0, 0.93, 0.73) * (0.035 + 0.40 * coat) * pow(key_gloss, 38.0 + 48.0 * crystal);
	paint += vec3(0.60, 0.83, 1.0) * (0.07 + 0.40 * coat) * pow(rim_gloss, 22.0);
	paint += vec3(0.12, 0.18, 0.23) * max(dot(n, rim), 0.0) * (1.0 - wrap);

	// 点光源随模型坐标固定在金币上方，开盖过程中内衬和珠宝逐渐照亮。
	vec3 source = (VIEW_MATRIX * vec4(0.0, 0.90, 0.0, 1.0)).xyz - VERTEX;
	float incidence = max(0.0, dot(n, normalize(source)));
	float bounce = (0.10 + incidence) / (1.0 + 6.0 * dot(source, source));
	vec3 reflection = mix(vec3(1.0, 0.52, 0.09), vec3(0.17, 0.71, 0.95), crystal);
	paint += reflection * reveal * bounce * (0.32 + 0.60 * COLOR.rgb);
	ALBEDO = OUTPUT_IS_SRGB ? max(vec3(0.0), 1.055 * pow(paint, vec3(1.0 / 2.4)) - 0.055) : paint;
}
