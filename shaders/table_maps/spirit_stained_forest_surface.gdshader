shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/woodland_weather.gdshaderinc"
#include "res://shaders/woodland_foliage.gdshaderinc"

uniform int surface_kind = 0; // 0 林床、2 浅浮雕、3 原 woodland 摆件、4 芦苇
uniform vec3 phase_tint = vec3(0.72, 0.88, 0.83);
uniform float glow = 0.0;
uniform float polish = 0.0;
uniform float night_amount = 0.0;
uniform vec4 drawers = vec4(0.0); // 依次为左上资源、左下法术、右上法术、右下资源
varying vec3 world_point;

void vertex() {
	if (grove_foliage) VERTEX = leaf_breeze(VERTEX, COLOR.rgb, MODEL_MATRIX);
	if (surface_kind == 4) {
		// 每株草共用根部到箱沿的距离。前缘抵达前开始弯折，抽屉退回即沿原路弹起。
		float amount = drawers[int(UV.x + 0.5)];
		float press = smoothstep(max(0.0, UV.y - 0.30), max(0.07, UV.y), amount);
		float side = UV.x < 1.5 ? -1.0 : 1.0;
		float height = max(VERTEX.y - 9.0, 0.0);
		float x = (VERTEX.x - 640.0) * 0.01;
		float gust = grove_wind(x + VERTEX.z * 0.007, VERTEX.z * 0.034);
		VERTEX.x += height * (0.16 * gust * (1.0 - press) + side * press * 0.72);
		VERTEX.z += height * (press * 0.26 + 0.038 * gust);
		VERTEX.y -= height * press * 0.92;
	}
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	// GLB 的 COLOR_0 已是线性涂装；Compatibility 的 ALBEDO 要还原到 sRGB，不能再压暗一遍。
	if (surface_kind == 3 && OUTPUT_IS_SRGB) paint = max(vec3(0.0), 1.055 * pow(max(paint, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055);
	vec2 p = floor(world_point.xz * 100.0);
	if (surface_kind == 0) {
		float grain = grove_seed(floor(p * 0.5));
		// 短绒苔、湿腐殖土与压在地面的叶屑共用低反差层次，不卡牌下方铺草坪。
		float moss = sin(p.x * 0.048 + sin(p.y * 0.065)) + sin(p.y * 0.089 + p.x * 0.02);
		paint *= 0.93 + grain * 0.10 + 0.055 * step(0.4, moss + grain * 0.47);
		float leaf = step(0.974, grove_seed(floor(p / 5.0))) * step(0.5, grain);
		paint = mix(paint, vec3(0.28, 0.32, 0.25), leaf * 0.22);
	}
	paint *= phase_tint * (1.0 - vec3(0.10, 0.06, 0.02) * grove_rain);
	// 雨后只有物体的朝上表面形成疏密不同的光斑；不把整屏染成黄色。
	float clearing = smoothstep(0.48, 0.96, sin(p.x * 0.026 - p.y * 0.013 + grove_time * 0.12));
	paint *= 1.0 + clearing * grove_sunbreak * 0.11;
	if (surface_kind != 3 && !OUTPUT_IS_SRGB) paint = pow(max(paint, vec3(0.0)), vec3(2.2));
	ALBEDO = paint;
	ROUGHNESS = 0.91 - polish - grove_rain * 0.13;
	SPECULAR = 0.18;
	EMISSION = paint * glow * (0.25 + 0.40 * night_amount);
	// 叶团背面保留来自雾和湿地的少量青色反光，真实主灯继续决定树冠明暗和投影。
	if (surface_kind == 3) EMISSION += paint * vec3(0.045, 0.065, 0.07) * (1.0 - 0.65 * night_amount);
	if (surface_kind == 4) EMISSION += paint * (0.19 - 0.08 * night_amount);
}
