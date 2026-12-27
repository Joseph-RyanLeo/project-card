shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/ui/table_maps/styx_tomb/stone_noise.gdshaderinc"

uniform int finish = 0; // 0 苔石，1 湿泥，2 木砖，3 寒冰
varying vec2 ground;
void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	float grain = styx_noise(ground * 82.0);
	float weathering = styx_noise(ground * 6.0);
	vec3 pigment = COLOR.rgb * mix(0.84, 1.13, grain) * mix(0.84, 1.11, weathering);
	ROUGHNESS = 0.86;
	SPECULAR = 0.13;
	if (finish == 3) {
		// 冰内斜向晶层，窄小的高光仅出现在断口与霜花上。
		float strata = styx_noise(vec2(ground.x + ground.y * 0.77, ground.y) * vec2(8.0, 3.0));
		float frost = smoothstep(0.44, 0.82, strata * 0.22 + weathering * 0.56 + grain * 0.22);
		vec3 ice = mix(COLOR.rgb, vec3(0.84, 0.97, 1.0), frost * 0.37);
		ALBEDO = ice;
		EMISSION = ice * vec3(0.17, 0.20, 0.29);
		ROUGHNESS = 0.38 + frost * 0.27;
		SPECULAR = 0.22;
	} else if (finish == 2) {
		float fibre = styx_noise(vec2(ground.x * 3.0, (ground.y + 0.03 * weathering) * 72.0));
		ALBEDO = pigment * (0.64 + 0.64 * fibre);
	} else if (finish == 1) {
		ALBEDO = mix(vec3(0.095, 0.103, 0.128), vec3(0.24, 0.23, 0.22), weathering) * mix(0.76, 1.12, grain);
	} else {
		float moss = smoothstep(0.56, 0.84, styx_noise(ground * 2.7));
		ALBEDO = mix(pigment, pigment * vec3(0.68, 1.02, 0.56), moss * 0.51);
		EMISSION = pigment * vec3(0.045, 0.026, 0.065);
	}
}
