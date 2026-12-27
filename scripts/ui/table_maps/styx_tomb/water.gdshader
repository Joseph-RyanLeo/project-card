shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/ui/table_maps/styx_tomb/stone_noise.gdshaderinc"

uniform float seconds = 0.0; // 与花瓣共用的积分时间
uniform float night = 0.0; // 入夜后浅滩泛磷光

void fragment() {
	// UV.y 自右向左增长，沿程减去水时。流心有长丝，浅滩有更细的回波。
	vec2 p = vec2(UV.y * 14.4, UV.x * 4.4);
	float edge = min(UV.x, 1.0 - UV.x) * 4.4;
	float t = seconds * 0.14;
	float pool = styx_noise(p * vec2(1.3, 2.8) - vec2(t, 0.0));
	vec2 flow = p - vec2(t * 1.3, 0.0);
	flow.y += 0.15 * pool + 0.045 * sin(flow.x * 3.7 + flow.y * 6.0);
	float vein = styx_noise(flow * vec2(2.3, 21.0));
	float gleam = styx_noise((flow + vec2(t * 0.28, 0.0)) * vec2(4.3, 58.0));
	float shoal = 1.0 - smoothstep(0.0, 0.87, edge + (pool - 0.5) * 0.35);
	float ripple = smoothstep(0.62, 0.83, vein) * (0.38 + 0.62 * pool);
	float glint = smoothstep(0.81, 0.92, gleam) * (0.26 + 0.74 * ripple);
	float foam = 1.0 - smoothstep(0.008, 0.028, abs(edge - 0.022 - 0.08 * vein));
	float thread = foam * smoothstep(0.20, 0.60, gleam) + glint + ripple * 0.21;
	vec3 depths = mix(vec3(0.017, 0.124, 0.176), vec3(0.028, 0.32, 0.30), pool);
	vec3 jade = mix(depths, vec3(0.13, 0.56, 0.46), shoal * 0.84);
	ALBEDO = jade * (0.79 + 0.29 * vein) + vec3(0.44, 0.77, 0.66) * thread;
	ROUGHNESS = 0.45;
	SPECULAR = 0.18;
	EMISSION = jade * (0.16 + 0.15 * night) + vec3(0.25, 0.79, 0.68) * thread * (0.28 + 0.26 * night);
}
