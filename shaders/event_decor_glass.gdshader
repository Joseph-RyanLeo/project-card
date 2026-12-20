shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

// 透明瓶壁只叠加边缘反射和柔光，保留瓶内独立液面的颜色。
void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0);
	float key = pow(max(dot(n, normalize(vec3(-0.36, 0.26, 0.90))), 0.0), 56.0);
	float side = pow(max(dot(n, normalize(vec3(0.42, 0.70, 0.57))), 0.0), 44.0);
	float shine = 0.72 * key + 0.52 * side;
	ALBEDO = mix(vec3(0.52, 0.70, 0.95), vec3(1.0), min(1.0, shine + rim));
	ALPHA = min(0.88, 0.09 + 0.48 * rim + shine);
}
