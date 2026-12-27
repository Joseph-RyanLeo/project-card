shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;

varying vec2 wave;
void vertex() {
	wave = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float scale = wave.x;
	float angle = atan(p.y, p.x);
	float scallop = 0.022 * sin(5.0 * angle + scale * 6.0) + 0.019 * sin(9.0 * angle - scale * 8.0);
	float trail = max(0.0, sin(3.0 * angle + 7.0 * r + scale * 3.0));
	float crest = abs(r + scallop - (0.38 + 0.52 * scale));
	float ripple = (1.0 - smoothstep(0.008, 0.044, crest)) * (0.26 + 0.74 * trail);
	float pool = 1.0 - smoothstep(0.27, 0.84, r);
	ALBEDO = mix(vec3(0.03, 0.65, 0.57), vec3(0.59, 1.0, 0.89), ripple);
	ALPHA = (0.36 * pool + 0.92 * ripple * (1.0 - scale)) * wave.y;
}
