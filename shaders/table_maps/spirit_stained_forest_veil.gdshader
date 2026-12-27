shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float seconds = 0.0;
uniform float density = 0.3;
uniform vec3 mist_tint = vec3(0.48, 0.77, 0.76);
uniform bool spirit = false;
uniform bool rain = false;
varying vec3 world_point;

void vertex() {
	if (rain) {
		float life = fract(seconds * (1.2 + INSTANCE_CUSTOM.y * 0.45) + INSTANCE_CUSTOM.x);
		VERTEX.y += (1.0 - life) * 1.15;
		VERTEX.x += life * 0.10;
		VERTEX.z += life * 0.09;
	}
	if (spirit) {
		float skirt = pow(1.0 - UV.y, 2.0);
		VERTEX.x += sin(seconds * 1.3 + VERTEX.z * 18.0) * skirt * 0.035;
		VERTEX.z += cos(seconds * 0.9 + VERTEX.x * 16.0) * skirt * 0.022;
	}
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_point.xz;
	float curl = sin(p.x * 5.7 + sin(p.y * 1.7 - seconds * 0.11) * 1.8 + seconds * 0.17);
	float wisps = sin(p.y * 7.0 + p.x * 2.7 - seconds * 0.19 + curl * 0.7);
	float edge = pow(sin(UV.x * 3.14159), 1.1) * smoothstep(0.0, 0.055, UV.y) * (1.0 - smoothstep(0.94, 1.0, UV.y));
	edge *= 0.60 + 0.40 * abs(sin(UV.x * 6.28318)); // 溪心略薄，两岸较浓，水光仍可穿过晨雾
	float lace = smoothstep(-0.92, 0.95, curl * 0.64 + wisps * 0.36);
	ALBEDO = mist_tint;
	ROUGHNESS = 1.0;
	EMISSION = mist_tint * 0.35;
	ALPHA = density * edge * lace * 0.48;
	if (spirit) {
		vec3 tint = mix(vec3(0.20, 0.59, 0.64), vec3(0.62, 0.91, 0.84), smoothstep(0.12, 0.9, UV.y));
		ALBEDO = tint;
		EMISSION = tint * 0.52;
		ALPHA = density * smoothstep(0.02, 0.32, UV.y) * (0.72 + 0.14 * lace);
	}
	if (rain) {
		ALBEDO = vec3(0.43, 0.75, 0.79);
		EMISSION = vec3(0.08, 0.16, 0.17);
		ALPHA = density * sin(clamp(UV.y, 0.0, 1.0) * 3.14159);
	}
}
