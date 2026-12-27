shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float seconds = 0.0; // 点击后的秒数
uniform float reveal = 0.0; // 箱内反光的包络
uniform int tier = 0; // 木、银、金箱依次增加光束与扩散环
uniform int edition = 0; // 本次锁定的颜色、风向和闪点位置

float star(vec2 p, float r) {
	vec2 d = abs(p) / max(0.01, r);
	return 1.0 - smoothstep(0.05, 1.0, d.x + d.y + 11.0*d.x*d.y);
}

vec3 sparks(vec2 p, float side, float start, vec3 tint) {
	// 光点从宝物周围升起。较大的星芒落在轮廓两侧，留出中心主件。
	float t = clamp((seconds-start) / 0.44, 0.0, 1.0);
	float flash = sin(t*PI);
	vec2 q = p - vec2(side*(32.0 + 28.0*t), -4.0 - (24.0 + 10.0*float(tier))*t);
	return tint * flash * star(q, flash * (9.0 + 5.0*float(tier)));
}

vec3 shower(vec2 p, vec3 tint, float wind) {
	vec3 dust = vec3(0.0);
	// 两组错时的碎光先向外喷射，再沿独立弧线落下。
	for (int i=0; i<18; i++) {
		if (i >= 8 && tier == 1) break;
		float index = float(i) + 7.0 * float(edition);
		float step_id = fract(index * 0.618034);
		float side = 2.0 * step_id - 1.0;
		float strength = fract(index * 0.34468 + 0.25);
		float age = clamp((seconds - 0.195 - 0.29 * fract(index * 0.2857)) / 0.57, 0.0, 1.0);
		float k = (tier == 2) ? 1.0 : 0.72;
		vec2 at = vec2(side*(42.0 + 119.0*age*k) + 12.0*age*wind,
			-k*(235.0 + 192.0*strength) * age * (1.0 - 0.93*age) - 10.0);
		float pulse = sin(PI*age);
		float r = k*(3.0 + 6.0*strength)*pulse;
		vec2 d = abs(p-at);
		float mote = 1.0-smoothstep(0.0, 0.6+r, 1.74*d.x + d.y);
		dust += mix(tint, vec3(1.0, 0.91, 0.57), strength) * pulse * mote;
	}
	return dust;
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.67)) * vec2(392.0, 320.0) + vec2(0.0, 15.0);
	float wind = float(edition) - 1.0;
	vec3 amber = vec3(1.0, 0.51, 0.08);
	vec3 jewel = edition == 0 ? vec3(0.12, 0.95, 0.87) : (edition == 1 ? vec3(1.0, 0.22, 0.41) : vec3(0.53, 0.32, 1.0));
	if (tier == 2) jewel = edition == 0 ? vec3(1.0, 0.13, 0.34) : (edition == 1 ? vec3(1.0, 0.39, 0.08) : vec3(0.10, 0.73, 1.0));
	vec3 tint = tier == 0 ? amber : jewel;
	float halo = 1.0 - smoothstep(0.0, 1.0, length(p / vec2(82.0, 42.0)));
	vec3 light = mix(amber, tint, 0.42)*0.26*halo*halo*reveal;
	light += sparks(p, -1.0 + 0.21*wind, 0.16+wind*0.04, vec3(1.0, 0.85, 0.47));
	light += sparks(p, 1.05+wind*0.15, 0.41-wind*0.09, vec3(1.0, 0.92, 0.58));
	if (tier > 0) {
		// 银箱的彩色光束随主件摆向一侧。金箱在两边追加逆向扇光和脉冲环。
		float h = max(0.0, -p.y);
		float slope = p.x / (32.0 + h) - 0.09*wind;
		float fan = pow(0.5 + 0.5*cos(17.0*slope + 3.2*seconds + wind), 6.0);
		float span = (tier == 2) ? 171.0 : 116.0;
		float mask = (1.0 - smoothstep(0.55, 0.98, abs(slope))) * smoothstep(12.0, 47.0, h)
			* (1.0 - smoothstep(33.0, span, h));
		light += mix(vec3(1.0, 0.87, 0.59), tint, 0.65) * mask*reveal*(0.11 + 0.53*fan);
		light += shower(p, tint, wind);
		light += sparks(p, -1.35, 0.55, tint) + sparks(p, 1.52, 0.26, vec3(1.0, 0.94, 0.82));
		if (tier == 2) {
			float u = clamp((seconds-0.205)/0.53, 0.0, 1.0);
			float wave = 1.0 - (1.0-u)*(1.0-u);
			vec2 q = p*vec2(1.0, 1.48);
			float distance_to_ring = abs(length(q)-(19.0+154.0*wave));
			float pulse = sin(PI*pow(u, 0.68));
			float ring = 0.67*(1.0-smoothstep(0.3, 3.8, distance_to_ring))
				+ 0.19*(1.0-smoothstep(0.0, 14.0, distance_to_ring));
			float side = smoothstep(0.28, 0.81, abs(q.x)/max(1.0, length(q)));
			light += mix(tint, amber, 0.58)*pulse*ring*(0.13+side);
			light += amber*mask*reveal*pow(0.5+0.5*cos(30.0*slope-4.0*seconds), 7.0)*0.59;
			for (int i=0; i<8; i++) {
				float a = PI*(float(i)+0.5)/8.0+0.07*wind;
				vec2 point = vec2(cos(a), -sin(a))*(30.0 + 132.0*wave);
				light += mix(amber, vec3(1.0), 0.40)*pulse*star(p-point, 14.0*pulse);
			}
		}
	}
	COLOR = vec4(light, 1.0);
}
