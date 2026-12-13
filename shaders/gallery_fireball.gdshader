shader_type canvas_item;
render_mode unshaded;

uniform vec2 extent = vec2(168.0, 132.0); // 光栅大小与预览飞行精灵一致
uniform vec2 heading = vec2(1.0, 0.0); // 火球前进切线
uniform float tick = 0.0; // 动画每次推进一个逻辑帧
uniform float growth : hint_range(0.0, 1.0) = 1.0; // 蓄势时由小火星长成完整火球

// 三股流动的焰舌共用一个亮芯，边界和热度直接落到离散颜色。
void fragment() {
	vec2 p = floor(UV * extent) + vec2(0.5) - extent * 0.5;
	vec2 local = vec2(dot(p, heading), dot(p, vec2(-heading.y, heading.x))) / max(growth, 0.01);
	float tail = max(-local.x, 0.0);
	float time = tick * 0.54;
	float bend = sin(tail * 0.095 - time) * min(tail * 0.11, 7.0);
	vec2 head = vec2(local.x - 2.0, (local.y - bend * 0.2) * 1.16);
	float cap = 20.0 - length(head);
	float tapered = 17.0 * pow(max(1.0 - tail / 78.0, 0.0), 1.45);
	float y = local.y - bend;
	float wake = min(tapered - abs(y), 78.0 - tail) - max(local.x, 0.0) * 1.25;
	float top_lobe = min(8.0 - abs(y + 10.0 + sin(tail * 0.13 - time) * 7.0), min(tail - 9.0, 55.0 - tail) * 0.48);
	float low_lobe = min(6.0 - abs(y - 9.0 - cos(tail * 0.15 - time) * 6.0), min(tail - 13.0, 65.0 - tail) * 0.44);
	float turbulence = sin(local.x * 0.36 + local.y * 0.54 + time)
		+ sin(local.x * 0.23 - local.y * 0.68 + time * 1.7) * 0.66;
	float field = max(cap, max(wake, max(top_lobe, low_lobe))) + turbulence * 1.55;
	float hotter = field - tail * 0.095 + sin(local.x * 0.27 - time * 2.0);
	vec3 rgb = vec3(0.27, 0.07, 0.15);
	if (field > 2.3) rgb = vec3(0.71, 0.13, 0.20);
	if (hotter > 4.0) rgb = vec3(0.97, 0.30, 0.14);
	if (hotter > 7.0) rgb = vec3(1.0, 0.59, 0.22);
	if (hotter > 10.5) rgb = vec3(1.0, 0.82, 0.44);
	if (hotter > 13.6) rgb = vec3(1.0, 0.95, 0.74);
	COLOR = vec4(rgb, step(0.0, field) * step(0.01, growth));
}
