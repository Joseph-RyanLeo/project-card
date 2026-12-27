shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/cel_marks.gdshaderinc"

// Action.track 的 64 段等弧长路径。xy 是中心，zw 是沿卡面展开的截面宽轴。
uniform vec4 frames[65];
uniform vec4 head_color : source_color = vec4(1.0);
uniform vec4 tail_color : source_color = vec4(1.0);
uniform bool action_palette = false; // 主行动按截面分色，独立光带保留原参数
uniform vec4 side_color : source_color = vec4(1.0);
uniform float density = 2.0;
uniform float beam_height = 28.0;
uniform float soul_taper = 0.75;
uniform float soul_core_width = 0.30;
uniform float trail_length = 0.5;
uniform float trail_softness = 0.035;
uniform float flow_speed = 1.5;
uniform float flow_frequency = 4.0;
uniform float flow_strength = 0.18;
uniform float warp_speed = -1.0;
uniform float warp_frequency = 6.0;
uniform float twirl_frequency = 4.0;
uniform float warp_strength = 0.015;
uniform float release = 1.0; // 发出弧即将裂开时才展露飞行段
uniform float travel_progress = 0.0;
uniform float effect_time = 0.0;
uniform bool impact_flash = true; // 基础新版由专属三维命中接替短闪
uniform float hit_age = -1.0;
uniform bool paint = true;
uniform bool sparks = true;

varying vec3 section;
varying float light_shift;
varying float filament; // 亮芯被拉成细线的程度
varying float erosion; // 仅在旧尾和残片末段按格熄灭

vec4 frame_at(float p) {
	float sample_at = clamp(p, 0.0, 1.0) * 64.0;
	int i = min(int(sample_at), 63);
	return mix(frames[i], frames[i+1], sample_at - float(i));
}

void vertex() {
	float tip = hit_age >= 0.0 ? 1.0 : min(1.0, travel_progress);
	float span = min(1.0, trail_length + trail_softness);
	// 用原始弧长计算拉伸和断裂，沿弹道的跟进位移单独计算，避免改变断开时刻。
	float draw_span = 0.54 * span;
	float root = max(tip * (1.0 - release), min(tip - draw_span, 1.0 - span));
	float coast = clamp(hit_age / 0.14, 0.0, 1.0);
	float follow = 0.28 * max(0.0, tip - root - draw_span) + 0.15 * span * coast * (2.0 - coast);
	// 前锋走过这段轨迹的比例。命中后只继续收旧迹，不推进落点。
	float beat = 1.0 + (tip - 1.0) / span + max(hit_age, 0.0) * 4.0;
	float grow = smoothstep(0.0, min(0.18, span), tip);
	float width = beam_height * 0.46 * sqrt(grow) * release;
	bool mote = UV.x == 1.0;
	bool active = true;
	vec3 pos;
	section = VERTEX;
	light_shift = 0.0;
	erosion = 0.0;
	filament = 0.0;
	if (UV.x == 0.0) {
		// 沿弧长从尾到头布置四道缝。前锋远离 1/4 尾长时拉开主缝，再从剩下的长线中间断开。
		const vec4 knots = vec4(0.115, 0.284, 0.415, 0.59);
		vec4 seams = root + min((tip - root) * vec4(0.22, 0.53, 0.62, 0.74), span * knots);
		vec4 snap = knots + vec4(0.54, 0.25, 0.54, 0.25);
		vec4 pinch = smoothstep(snap - 0.12, snap, vec4(beat));
		vec4 open = smoothstep(snap, snap + 0.34, vec4(beat));
		int part = int(UV.y);
		int left = max(part - 1, 0);
		int right = min(part, 3);
		float start = part == 0 ? root : seams[left];
		float end = part == 4 ? tip : seams[right];
		float v = VERTEX.x;
		float collapse = smoothstep(0.0, 0.082 + 0.014 * UV.y, hit_age);
		// 相邻片段先在同一处收成一点，再沿弧长缩向各自的亮部。
		float anchor = part == 4 ? 1.0 : (part == 1 ? 0.60 : 0.43);
		float cut_a = part == 0 ? smoothstep(0.55, 0.93, beat) : open[left];
		float cut_b = part == 4 ? 0.0 : open[right];
		float t = mix(0.44 * anchor * cut_a, 1.0 - 0.44 * (1.0 - anchor) * cut_b, v);
		float p = mix(start, end, mix(t, anchor, collapse));
		float u = clamp((p - root) / max(0.0001, tip - root), 0.0, 1.0);
		float back = part == 0 ? 1.0 : pinch[left];
		float fore = part == 4 ? 0.0 : pinch[right];
		float edge = (1.0 - back * (1.0 - smoothstep(0.0, 0.29, v)))
			* (1.0 - fore * smoothstep(0.76, 1.0, v));
		// 前锋把带身从后向前拉细，裂口只出现在已经拉细的地方。
		float lag = (tip - p) / span + max(hit_age, 0.0) * 5.0;
		filament = smoothstep(0.065, 0.245, lag) * smoothstep(0.09, 0.42, beat);
		erosion = collapse * collapse;
		if (part == 0) erosion += 0.85 * (1.0 - smoothstep(0.0, 0.42, v)) * filament;
		// 余线边缩边飞，命中后逐渐减速。同一接缝共用位移，前锋的位移始终为零。
		p += (1.0 - u) * follow;
		vec4 f = frame_at(p);
		float phase = effect_time * warp_speed;
		float bend = sin(PI * u);
		float wave = sin(u * warp_frequency * 0.65 - phase * 2.0);
		float roll = 0.12 + 0.69 * sin(u * 4.8 - 1.9 + tip * 1.9)
			+ warp_strength * sin(twirl_frequency * u - phase * 2.5);
		// 短圆头按光带粗细定长，长弹道也不会拉成针尖。刚出手时限制在前端一小段。
		float cap_length = beam_height * (0.73 + trail_softness);
		float distance_back = distance(f.xy, frame_at(tip).xy);
		float cap = 1.0 - min(1.0, max(distance_back / cap_length, (1.0 - u) / 0.18));
		float nose = sqrt(1.0 - cap * cap) * (1.0 - 0.23 * cap * cap);
		float taper = pow(mix(0.45, 1.0, u), soul_taper);
		float strand = min(width * 0.32, 3.95);
		float radius = mix(width * 0.68, strand, filament) * taper * edge * nose * sqrt(1.0 - collapse);
		// 从实际弹道和卡心连线求外侧。所有余迹沿同一条弧，直线弹道不会旁移。
		vec2 chord = mix(frames[0].xy, frames[64].xy, p);
		float arc = dot(f.xy - chord, f.zw);
		float outward = arc * inversesqrt(arc * arc + width * width + 0.001);
		float sway = width * outward * mix(bend * (0.10 + warp_strength * wave), 0.48, filament);
		vec2 axis = vec2(cos(roll), sin(roll));
		vec2 oval = vec2(VERTEX.y, VERTEX.z * 0.52) * radius;
		vec2 cross_section = mat2(axis, vec2(-axis.y, axis.x)) * oval;
		pos = vec3(f.xy + f.zw * (cross_section.x + sway), cross_section.y + bend * width * 0.87);
		section.x = u;
		light_shift = flow_strength * sin(u * flow_frequency - effect_time * flow_speed * 3.0);
		active = end > start && width > 0.0 && collapse < 1.0;
	} else if (mote) {
		// 原有方粒仅伴随前半段，不从断口喷出。命中时只留下四颗。
		float id = UV.y;
		float seed = fract(id * 0.618 + 0.14);
		float u = 0.12 + seed * 0.78;
		vec4 f = frame_at(mix(root + follow, tip, 0.55 + 0.45 * u));
		float side = mod(id, 2.0) < 1.0 ? 1.0 : -1.0;
		float drift = 0.5 + 0.5 * sin(effect_time * 10.0 + id * 2.4);
		pos = vec3(f.xy + f.zw * side * (width * (0.62 + 0.38 * u) + 3.0 + 9.0 * drift), width * (seed - 0.5));
		active = sparks && release > 0.75 && tip > 0.08 + 0.31 * seed && root < tip;
		if (hit_age >= 0.0) {
			float life = hit_age / (0.09 + 0.06 * seed);
			float angle = 0.52 + id * 1.59;
			float r = 5.0 + (12.0 + seed * 10.0) * (1.0 - pow(1.0 - min(life, 1.0), 2.0));
			pos = vec3(frames[64].xy + vec2(cos(angle), sin(angle)) * r, 8.0 * side);
			active = sparks && id < 4.0 && life < 1.0;
		}
	} else {
		// 小幅四尖闪光，在目标中心只亮一拍。
		float pulse = (0.75 + 0.25 * smoothstep(0.0, 0.018, hit_age)) * (1.0 - smoothstep(0.018, 0.105, hit_age));
		vec2 ray = VERTEX.xy * vec2(13.0, 18.0);
		ray = mat2(vec2(0.966, 0.259), vec2(-0.259, 0.966)) * ray;
		pos = vec3(frames[64].xy + ray * pulse, 120.0 + VERTEX.z * 6.0);
		active = impact_flash && hit_age >= 0.0 && pulse > 0.0;
	}
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(pos, 1.0));
	if (mote) clip = spark_clip(clip, VERTEX.xy, VIEWPORT_SIZE, density);
	POSITION = active ? clip : vec4(2.0, 2.0, 2.0, 1.0);
}

// 裂口由三维截面形成。仅余辉使用与投影等大的固定网点，倒拖到同一帧也不会闪烁。
float cell_rank(vec2 cell) {
	vec3 h = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

void fragment() {
	vec3 color;
	if (UV.x < 0.5) {
		// 颜色沿截面翻转，亮芯比体色起得晚。只有侧面向背光色过渡时才用事件网点。
		float u = section.x;
		float side = section.y + 0.08 * section.z;
		float light = smoothstep(0.01, 0.85, u);
		vec3 tint = mix(tail_color.rgb, head_color.rgb, mix(light, 0.82, 0.81 * filament));
		if (action_palette) tint = side > 0.22 ? side_color.rgb : head_color.rgb;
		vec3 body = tint * vec3(0.88, 0.95, 1.0);
		vec3 shade = tint * vec3(0.28, 0.39, 0.66) + vec3(0.024, 0.046, 0.105);
		float shadow = smoothstep(0.04, 0.88, side + 0.13 * light_shift);
		color = paint ? event_ink(body, vec4(shadow, shade), FRAGCOORD.xy / density) : body;
		float face = 1.0 - smoothstep(-0.36, -0.29, side - 0.22 * (u - 0.5) + 0.10 * light_shift);
		color = mix(color, mix(tint, vec3(1.0), 0.47), face);
		float core = soul_core_width * mix(smoothstep(0.20, 0.76, u), 0.77, filament);
		float distance_to_core = abs(side + 0.56 - 0.11 * u + 0.12 * light_shift);
		float aa = max(fwidth(distance_to_core) * 0.5, 0.012);
		float bright = (1.0 - smoothstep(core - aa, core + aa, distance_to_core)) * min(1.0, core / aa);
		color = mix(color, action_palette ? mix(head_color.rgb, vec3(1.0), 0.55) : vec3(1.0), 0.92 * bright);
		// 只把消散判断移到事件网点中心。曲面轮廓、光泽与亮芯仍连续采样。
		float cell_size = SHADOW_DOT_SIZE * density;
		vec2 grid = FRAGCOORD.xy / cell_size;
		vec2 offset = (vec2(0.5) - fract(grid)) * cell_size;
		float amount = erosion + dot(vec2(dFdx(erosion), dFdy(erosion)), offset);
		if (amount > 0.0) {
			float edge = cell_rank(floor(grid)) - amount;
			if (edge < 0.0) discard;
			float glint = smoothstep(0.0, 0.25, amount) * (1.0 - smoothstep(0.0, 0.22, edge));
			color = mix(color, mix(tint, vec3(1.0), 0.72), glint);
		}
	} else if (UV.x < 1.5) {
		color = mix(tail_color.rgb, head_color.rgb, hit_age >= 0.0 ? 1.0 : 0.80);
		if (action_palette) color = side_color.rgb;
		color *= vec3(0.55, 1.0, 1.0) + vec3(0.45, 0.0, 0.0) * (1.0 - min(color.g, color.b));
	} else {
		color = mix(vec3(1.0), action_palette && UV.y > 0.5 ? side_color.rgb : head_color.rgb, smoothstep(0.24, 0.72, UV.y));
	}
	ALBEDO = color;
}
