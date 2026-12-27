shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

uniform vec3 sun_dir = vec3(-0.64, 0.46, 0.61); // 由事件视口相机换算的公共主光方向
uniform vec3 sky_tint = vec3(0.37, 0.40, 0.51); // 公共环境光，默认值仅供独立模型查看
uniform vec3 sun_tint = vec3(0.86, 0.80, 0.71); // 已乘能量的公共主光
uniform vec3 torch_tint; // 两处英雄火光的线性色
uniform vec2 torch_energy; // 当前时段的真实火光能量
uniform vec4 lamps; // 与事件涂装共用桌面像素坐标

// 透明瓶壁只反射同一组灯光；不再固定叠加蓝白亮边。
void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0);
	float key = pow(max(dot(n, normalize(normalize(sun_dir) + vec3(0.0, 0.0, 1.0))), 0.0), 56.0);
	float side = pow(max(dot(n, normalize(vec3(0.42, 0.70, 0.57))), 0.0), 44.0);
	float shine = 0.72 * key + 0.52 * side;
	vec2 pos = vec2(640.0, 174.0) + (FRAGCOORD.xy - VIEWPORT_SIZE * 0.5) * vec2(0.5, -0.5);
	vec2 dist = vec2(distance(pos, lamps.xy), distance(pos, lamps.zw));
	vec3 fire = torch_tint * dot(torch_energy, 1.0 - smoothstep(vec2(0.0), vec2(420.0), dist)) * 0.22;
	vec3 reflected = sky_tint * (0.35 + 0.65 * rim) + sun_tint * (0.72 * key + 0.35 * side) + fire;
	float energy = clamp(max(max(reflected.r, reflected.g), reflected.b) * 1.5, 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? max(vec3(0.0), 1.055 * pow(reflected, vec3(1.0 / 2.4)) - 0.055) : reflected;
	ALPHA = min(0.88, 0.03 + 0.48 * rim + shine) * energy;
}
