shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/tray_shadow.gdshaderinc"
#include "res://shaders/woodland_weather.gdshaderinc"

void vertex() {
	if (UV.y < -1.5) {
		// 本地单位是设计像素。叶根不动，中脊轻弯，叶尖随阵风倒伏。
		float x = (MODEL_MATRIX * vec4(VERTEX, 1.0)).x;
		float bend = grove_wind(x, VERTEX.z * 0.042) * UV.x;
		VERTEX.xz += vec2(1.75, 0.40) * bend;
		VERTEX.y -= 0.45 * abs(bend);
	}
	tray_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// 沿用木托盘的双倍采样和投影。只在水面、草皮表面着色，保留小物件的手工涂色。
vec3 creek(vec2 p, vec3 tint, float edge) {
	float time = grove_time;
	float wave = sin(p.x * 0.103 + p.y * 0.34 + time * 1.7);
	float glint = sin(p.x * 0.21 - time * 1.25 + wave) + sin(p.y * 1.25 + wave * 0.63);
	// 岸边釉面较浅，中央保留几道顺流移动的断续亮痕。
	tint *= 1.0 + 0.05 * wave + 0.08 * step(0.47, edge + 0.06 * wave);
	float fleck = smoothstep(1.72, 1.98, glint);
	float rim = smoothstep(0.88, 0.99, edge) * smoothstep(0.12, 0.8, wave);
	tint += vec3(0.24, 0.23, 0.19) * max(fleck, rim) * (0.45 + grove_light * 0.55);
	if (grove_rain > 0.01) {
		vec2 grid = p / vec2(27.0, 24.0);
		float phase = grove_seed(floor(grid));
		float age = fract(phase + time * 1.6);
		float d = length(fract(grid) - 0.32 - 0.36 * vec2(phase, fract(phase * 7.0)));
		float ring = 1.0 - smoothstep(0.008, 0.043, abs(d - 0.29 * age));
		tint += ring * 0.25 * (1.0 - age) * grove_rain;
	}
	return tint;
}

void fragment() {
	// 四个子像素使用同一处纹理，避免把水光错当成投影。
	vec2 p = floor(FRAGCOORD.xy * 0.5);
	vec3 paint = COLOR.rgb;
	if (UV.y > 0.5) {
		paint = creek(p, paint, abs(UV.x));
	} else if (UV.y > -0.5) {
		// 深浅两种苔绒交错，草皮不在卡堆下堆砌高对比细节。
		float moss = sin(p.x * 0.048 + sin(p.y * 0.065)) + sin(p.y * 0.089 + p.x * 0.02);
		float grain = grove_seed(floor(p * 0.5));
		paint *= 0.95 + grain * 0.055 + 0.045 * step(0.38, moss + 0.47 * grain);
		// 风梢掠过成片的细草时依次露出明暗两面，沿苔纹弯折，避免整块草皮平移。
		float gust = grove_wind(tray_position.x + 0.18 * moss, p.y * 0.042);
		float crest = smoothstep(0.52, 1.12, gust + 0.15 * grain);
		paint *= 1.0 + UV.x * (vec3(0.22, 0.15, 0.045) * crest - 0.065 * smoothstep(0.1, 1.1, -gust));
	}
	paint *= mix(vec3(0.82, 0.91, 1.0), vec3(1.0), grove_light);
	paint *= 1.0 - vec3(0.12, 0.07, 0.025) * grove_rain;
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(max(paint, vec3(0.0)), vec3(2.2));
}
