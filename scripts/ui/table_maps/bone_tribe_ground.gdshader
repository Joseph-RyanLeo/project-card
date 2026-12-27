shader_type spatial;
render_mode diffuse_burley;

uniform vec4 atmosphere : source_color = vec4(1.0);
uniform float rain = 0.0;
uniform float seconds;
uniform float night;
uniform vec4 hearths; // 从两只颅骨火盆的世界落点传入
varying vec3 soil_position;

float grain(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void vertex() {
	soil_position = VERTEX;
}

void fragment() {
	vec2 p = soil_position.xz;
	EMISSION = vec3(0.0);
	float coarse = grain(floor(p * 31.0));
	float fine = grain(floor(p * 133.0));
	vec3 clay = COLOR.rgb * (0.87 + coarse * 0.16 + fine * 0.09);
	// 风蚀土层沿真实断面弯曲，背光处留出深色窄缝，避免用整块黑色表示坑底。
	if (UV.x > -35.0) {
		float d = UV.x + (coarse - 0.5) * 1.9 + (fine - 0.5) * 0.85;
		float ledge = smoothstep(-17.0, 0.5, d) * (1.0 - smoothstep(0.5, 4.0, d));
		float seams = smoothstep(0.39, 0.89, sin(d * 0.92 + coarse * 1.75));
		float wall = smoothstep(0.8, 4.5, d) * (1.0 - smoothstep(19.0, 24.0, d));
		float chipped = grain(floor(vec2((p.x * 0.69 + p.y) * 6.4, d * 0.12)));
		clay *= 1.0 + 0.33 * ledge - wall * (0.07 + 0.22 * seams + 0.34 * chipped);
		clay *= 1.0 - 0.46 * smoothstep(0.8, 0.98, chipped) * ledge;
		vec3 bed = mix(vec3(0.213, 0.137, 0.12), vec3(0.404, 0.25, 0.183), 0.39 * coarse + 0.31 * fine + 0.3 * smoothstep(25.0, 76.0, d));
		clay = mix(clay, bed, smoothstep(4.0, 20.0, d));
		clay *= 1.0 - 0.49 * smoothstep(12.0, 20.0, d) * (1.0 - smoothstep(22.0, 44.0, d));
		clay = mix(clay, vec3(0.056, 0.043, 0.067), UV.y * smoothstep(6.0, 17.0, d));
	}
	// 炭灰、陶土刻线和摇动的反照只在两个火塘附近计算，无额外阴影灯。
	if (p.y > 2.86) {
		vec2 q = p - (p.x < 0.0 ? hearths.xy : hearths.zw);
		float r = length(q);
		if (r < 1.15) {
			float pulse = seconds * 5.7 + sign(p.x) * 1.7;
			float light = 0.89 + 0.07 * sin(pulse) + 0.06 * sin(pulse * 1.67);
			float ash = 1.0 - smoothstep(0.39, 0.76, r + (coarse - 0.5) * 0.11);
			clay = mix(clay, vec3(0.115, 0.056, 0.071), ash * 0.91);
			float teeth = abs(fract(atan(q.y, q.x) * 4.0 / PI) - 0.5);
			float cuts = min(abs(r - 0.743), abs(r - 0.75 - 0.13 * (0.5 - teeth)));
			clay *= 1.0 + 0.51 * (1.0 - smoothstep(0.002, 0.016, cuts));
			float glow = (1.0 - smoothstep(0.16, 0.96, r)) * light * (1.0 - 0.19 * rain);
			EMISSION = vec3(0.52, 0.146, 0.032) * glow * (0.53 + 0.95 * night);
		}
	}
	EMISSION += vec3(0.13, 0.096, 0.089) * night * clay;
	float wet = rain * smoothstep(0.58, 0.87, coarse) * (0.55 + 0.45 * fine);
	ALBEDO = clay * atmosphere.rgb * (1.0 - wet * 0.23);
	ROUGHNESS = mix(0.96, 0.38, wet);
	SPECULAR = mix(0.12, 0.29, wet);
}
