shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float seconds = 0.0; // 点击后的秒数
uniform float reveal = 0.0; // 和箱内反光同步的金光强度

// 有长短两轴和软光心的四芒星，沿不同的弧线错开上浮。
float glint(vec2 p, vec2 at, float start, float radius) {
	float t = clamp((seconds - start) / 0.46, 0.0, 1.0);
	float pulse = sin(t * PI);
	at += vec2(at.x * 0.19, -44.0) * t;
	vec2 d = abs(p - at) / vec2(0.73, 1.0);
	float cross_section = d.x + d.y + 1.7 * d.x * d.y;
	return pulse * (1.0 - smoothstep(0.0, 1.0 + radius * pulse, cross_section));
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.60)) * vec2(288.0, 200.0);
	// 扇形光束从箱口发出，保持锁孔及箱身正面可读。
	float h = max(0.0, -p.y);
	float slope = p.x / (34.0 + h);
	float beam = pow(0.5 + 0.5 * cos(19.0 * slope + seconds * 2.8), 5.0);
	beam *= 1.0 - smoothstep(0.48, 0.97, abs(slope));
	beam *= smoothstep(1.0, 24.0, h) * (1.0 - smoothstep(16.0, 119.0, h));
	float halo = 1.0 - smoothstep(0.0, 1.0, length(p / vec2(102.0, 57.0)));
	float glints = glint(p, vec2(-52.0, -6.0), 0.16, 18.0)
		+ glint(p, vec2(41.0, -10.0), 0.22, 21.0)
		+ glint(p, vec2(-21.0, -29.0), 0.28, 13.0)
		+ glint(p, vec2(63.0, -33.0), 0.37, 11.0)
		+ glint(p, vec2(-74.0, -30.0), 0.46, 14.0)
		+ glint(p, vec2(12.0, -6.0), 0.54, 19.0)
		+ glint(p, vec2(-28.0, 8.0), 0.67, 12.0);
	vec3 gold = vec3(1.0, 0.57, 0.08) * (0.49 * beam + 0.32 * halo * halo) * reveal;
	COLOR = vec4(gold + vec3(1.0, 0.91, 0.51) * glints * 2.2, 1.0);
}
