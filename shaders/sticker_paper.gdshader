shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_always;

// UV始终是原生195×148纸面坐标，纤维与暗纹不随展开倍率改变尺寸。
uniform bool shadow = false;
varying float layer_tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

float stroke(float d, float width) {
	return 1.0 - smoothstep(width, width + 0.16, abs(d));
}

float rect_distance(vec2 p, vec2 size, float radius) {
	vec2 q = abs(p - size * 0.5) - size * 0.5 + radius;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
}

vec3 linear_from_srgb(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	layer_tint = COLOR.r;
}

void fragment() {
	vec2 p = UV * vec2(195.0, 148.0);
	vec3 color;
	float opacity = 1.0;
	if (shadow) {
		float distance_to_paper = rect_distance(p - vec2(1.8, 2.4), vec2(195.0, 148.0), 1.6);
		distance_to_paper = max(distance_to_paper, (p.x - p.y - 184.0) * 0.7);
		float close = 1.0 - smoothstep(-0.5, 2.3, distance_to_paper);
		float soft = 1.0 - smoothstep(-0.7, 4.6, distance_to_paper);
		color = vec3(0.17, 0.105, 0.065);
		opacity = close * 0.17 + soft * 0.12;
	} else {
		float edge = min(min(p.x, 195.0 - p.x), min(p.y, 148.0 - p.y));
		float cloud = noise(p * 0.037) * 0.55 + noise(p * 0.094 + 8.4) * 0.29 + noise(p * 0.29) * 0.16;
		float fibers = noise(vec2(p.x * 0.30, p.y * 5.6)) - 0.5;
		fibers += (noise(vec2(p.x * 5.0, p.y * 0.39) + 21.0) - 0.5) * 0.35;
		float grain = noise(p * 3.2) - 0.5;
		color = mix(vec3(0.835, 0.699, 0.503), vec3(0.933, 0.820, 0.633), cloud);
		color += fibers * 0.023 + grain * 0.014;
		float foxing = smoothstep(0.73, 0.94, noise(p * 0.49 + 41.0)) * 0.035;
		color -= vec3(0.68, 0.48, 0.25) * foxing;
		color *= 1.0 - (1.0 - smoothstep(0.0, 3.5, edge)) * 0.13;
		color *= 1.0 - (1.0 - smoothstep(0.0, 0.48, edge)) * 0.11;
		// 磨损金棕发丝边：窄到原生不到一个像素，不形成生硬面板。
		float line = stroke(edge - 3.3, 0.08) * smoothstep(0.12, 0.48, noise(p * 0.82));
		color = mix(color, vec3(0.55, 0.395, 0.204), line * 0.27);
		// 若隐若现的星月罗盘，只在留白上提供材质层次。
		vec2 compass = p - vec2(88.0, 80.0);
		float radius = length(compass);
		float angle = atan(compass.y, compass.x);
		float rings = stroke(radius - 43.0, 0.09) + stroke(radius - 40.7, 0.07) * 0.52;
		float star_radius = 8.0 + 29.0 * pow(abs(cos(angle * 4.0)), 9.0);
		float star = stroke(radius - star_radius, 0.10);
		float tick = stroke(sin(angle * 16.0) * radius, 0.08) * smoothstep(39.0, 40.0, radius) * (1.0 - smoothstep(42.0, 43.0, radius));
		float emblem = rings * 0.065 + star * 0.050 + tick * 0.055;
		color = mix(color, vec3(0.49, 0.342, 0.165), emblem);
		// 刮刀预留位的残金小月饰，位置不占用贴纸区。
		vec2 moon = p - vec2(176.5, 19.0);
		float crescent = max(length(moon) - 6.2, -(length(moon - vec2(2.8, -1.8)) - 5.6));
		float crescent_fill = 1.0 - smoothstep(-0.10, 0.12, crescent);
		float moon_outline = stroke(length(moon) - 8.0, 0.06) * (1.0 - smoothstep(0.45, 1.0, moon.x / 8.0));
		vec2 spark = abs(p - vec2(185.0, 26.8));
		float sparkle = 1.0 - smoothstep(0.92, 1.06, spark.x / 1.4 + spark.y / 2.7);
		color = mix(color, vec3(0.54, 0.382, 0.182), crescent_fill * 0.34 + moon_outline * 0.2 + sparkle * 0.32);
		// 曲率来自真实网格法线；卷过90°的纸背与三层切边各自吃侧光。
		vec3 normal = normalize(NORMAL);
		float face_light = 0.76 + 0.27 * max(0.0, dot(normal, normalize(vec3(-0.43, 0.64, 0.96))));
		if (!FRONT_FACING) face_light *= 0.86;
		color *= face_light * layer_tint;
		float curl = p.x - p.y;
		// 翘边下面留一条窄的暖色接触影，反卷的纸背比正面稍浅。
		if (curl > 160.0) {
			color *= 1.0 - 0.24 * smoothstep(162.0, 170.0, curl) * (1.0 - smoothstep(171.0, 176.0, curl));
			color = mix(color, vec3(1.0, 0.908, 0.722), 0.72 * smoothstep(183.0, 194.0, curl));
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? color : linear_from_srgb(color);
	ALPHA = opacity;
}
