shader_type spatial;
render_mode diffuse_burley, cull_disabled;

uniform vec4 atmosphere : source_color = vec4(1.0);
uniform vec4 pigment : source_color = vec4(1.0);
uniform float ivory = 0.0;
uniform float flame = 0.0;
uniform float seconds = 0.0;
uniform float night = 0.0;
uniform float rain = 0.0;
uniform float wind = 0.0;
uniform float roughness_value = 0.85;
uniform float metallic_value = 0.0;
varying float tip;
varying float clock;
varying float fire_bounce;

void vertex() {
	tip = smoothstep(0.71, 1.4, VERTEX.y);
	clock = seconds + sign(MODEL_MATRIX[3].x) * 0.73;
	// 下侧盆沿和器皿承接焰心的暖反光，不增加需要每帧重绘的阴影灯。
	fire_bounce = smoothstep(3.32, 3.98, MODEL_MATRIX[3].z) * (0.5 + 0.5 * max(NORMAL.y, 0.0));
	if (flame > 0.0) {
		VERTEX.x += (sin(clock * 7.8 + VERTEX.y * 5.2) * 0.123 + 0.16 * wind) * tip;
		VERTEX.z += (cos(clock * 5.9 + VERTEX.y * 7.0) * 0.082 - 0.38) * tip;
		VERTEX.y += (sin(clock * 9.1 + VERTEX.x * 6.0) * 0.082 - 0.15 * rain) * tip;
	}
}

void fragment() {
	vec3 paint = COLOR.rgb * pigment.rgb;
	float lightness = dot(paint, vec3(0.34, 0.45, 0.21));
	vec3 bleached = vec3(0.94, 0.88, 0.77) * clamp(lightness * 1.19, 0.035, 1.0);
	paint = mix(paint, bleached, ivory);
	ALBEDO = paint * atmosphere.rgb;
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
	SPECULAR = 0.22;
	float lift = 0.47 + 0.53 * max(0.0, dot(NORMAL, normalize(vec3(-0.62, 0.53, 0.61))));
	EMISSION = paint * vec3(0.49, 0.43, 0.38) * night * ivory * lift;
	EMISSION += paint * vec3(0.63, 0.28, 0.078) * fire_bounce * (0.21 + night);
	if (flame > 0.0) {
		float pulse = 0.94 + 0.08 * sin(clock * 8.4) + 0.05 * sin(clock * 13.7);
		vec3 core = mix(pigment.rgb, vec3(1.0, 0.89, 0.31), 0.93 * (1.0 - tip));
		EMISSION = mix(core, vec3(1.0, 0.21, 0.025), 0.92 * tip) * pulse * (1.0 - rain * 0.11);
	}
}
