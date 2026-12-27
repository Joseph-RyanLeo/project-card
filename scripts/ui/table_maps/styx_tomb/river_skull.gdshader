shader_type spatial;

uniform float surface_height = 0.252; // 与冥河水面共面，沿水线染色
varying vec3 local;
varying float depth;

void vertex() {
	local = VERTEX;
	depth = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - surface_height;
}

void fragment() {
	// 雕刻自带眼窝、鼻腔和牙齿的遮蔽涂装，保留凹处暗色，眼窝深处反射磷光。
	vec3 ivory = sqrt(max(COLOR.rgb, vec3(0.0))) * vec3(0.82, 1.08, 1.15);
	float rim = 1.0 - smoothstep(0.0, 0.036, depth);
	vec2 eye = vec2(abs(local.x) - 0.084, local.y - 0.17);
	float ember = (1.0 - smoothstep(0.007, 0.032, length(eye))) * step(0.07, local.z);
	ALBEDO = ivory;
	ROUGHNESS = 0.58;
	EMISSION = ivory * vec3(0.42, 0.56, 0.57) + vec3(0.10, 0.87, 0.72) * (0.42 * rim + ember);
}
