shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
#include "res://scripts/ui/table_maps/styx_tomb/stone_noise.gdshaderinc"

uniform float seconds = 0.0;
uniform float density = 0.1;
uniform vec4 tint : source_color = vec4(0.45, 0.64, 0.55, 1.0);
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float envelope = 1.0 - smoothstep(0.25, 1.0, dot(p, p));
	float billow = styx_noise(world.xz * 2.1 + vec2(seconds * 0.026, seconds * 0.009));
	float detail = styx_noise(world.xz * 5.0 + vec2(seconds * 0.012, 0.0));
	ALBEDO = tint.rgb;
	ALPHA = envelope * density * smoothstep(0.19, 0.83, billow * 0.7 + detail * 0.3);
}
