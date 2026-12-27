shader_type spatial;
#include "res://shaders/pixel_shadow.gdshaderinc"

// 直接沿用 GLB 的顶点涂装和表面参数。单位为米，正交相机覆盖每米 100 个设计像素。
uniform vec3 finish = vec3(0.78, 0.14, 0.0); // 粗糙度、镜面反射强度、金属度
uniform float sample_scale = 0.0; // 正数为取样倍率，零由投影推导，负数用连续明暗
varying vec2 logical_pixel;

void vertex() {
	vec2 plane = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xy;
	vec2 half_extent = 1.0 / abs(vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]));
	vec2 uv = 0.5 + 0.5 * vec2(plane.x, -plane.y) / half_extent;
	logical_pixel = uv * (sample_scale > 0.0 ? VIEWPORT_SIZE / sample_scale : 200.0 * half_extent);
	// Compatibility 以 sRGB 输出，GLB 与程序底座的顶点色均为线性值。
	if (OUTPUT_IS_SRGB) {
		vec3 srgb = 1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055;
		COLOR.rgb = mix(12.92 * COLOR.rgb, srgb, step(vec3(0.0031308), COLOR.rgb));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = finish.x;
	SPECULAR = finish.y;
	METALLIC = finish.z;
}

void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	float diffuse = facing;
	float visibility = ATTENUATION;
	if (sample_scale >= 0.0) {
		diffuse = mix(pixel_light(facing, logical_pixel), facing, smoothstep(0.28, 0.72, facing));
		// 窗光按遮挡取网点。火把的距离衰减会扫过亮面，不把距离当成阴影。
		if (LIGHT_IS_DIRECTIONAL) {
			visibility = 1.0 - pixel_shadow(1.0 - ATTENUATION, logical_pixel);
		}
	}
	// 桌面另有天光和抽屉补光，给亮色涂装和镜面留出余量。
	DIFFUSE_LIGHT += LIGHT_COLOR * (0.64 * diffuse * visibility / PI);
	float gloss = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	float exponent = max(2.0 / pow(max(0.2, finish.x), 4.0) - 2.0, 1.0);
	vec3 spec = mix(vec3(0.08 * finish.y), ALBEDO, finish.z);
	SPECULAR_LIGHT += LIGHT_COLOR * spec * ((exponent + 2.0) / (8.0 * PI)) * pow(gloss, exponent) * facing * ATTENUATION;
}
