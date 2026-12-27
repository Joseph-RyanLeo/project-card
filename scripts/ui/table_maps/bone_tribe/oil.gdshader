shader_type spatial;
render_mode diffuse_burley;

uniform float seconds = 0.0;
uniform float wind = 0.0;
uniform float rain = 0.0;
uniform float night = 0.0;
uniform int kind = 0; // 油层、鼓起的气泡、破裂的薄环共用时钟与反射色
varying vec3 world;
varying vec3 dome_normal;
varying float strength;

void vertex() {
	strength = 1.0;
	dome_normal = NORMAL;
	if (kind != 0) {
		// 同一落点的球冠和环使用同一份相位，跨过破裂帧后只剩扩张的油膜。
		float age = fract(seconds * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x);
		if (kind == 1) {
			float swell = smoothstep(0.01, 0.21, age) * (0.68 + 0.32 * smoothstep(0.3, 0.61, age));
			float pop = 1.0 - smoothstep(0.6, 0.635, age);
			VERTEX.xz *= swell * (1.24 - 0.24 * pop);
			VERTEX.y *= swell * (0.62 + 0.28 * sin(5.0 * age)) * pop;
			VERTEX.y -= (1.0 - pop) * 0.25;
		} else {
			float wave = clamp((age - 0.59) / 0.41, 0.0, 1.0);
			VERTEX.xz *= 0.9 + wave * (2.8 - 1.1 * wave);
			strength = smoothstep(0.59, 0.63, age) * (1.0 - smoothstep(0.69, 1.0, age));
			VERTEX.y = VERTEX.y * strength + 0.055 * strength - 0.04;
		}
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float t = seconds * 0.51;
	// 缓慢扭曲的等厚线在沥青黑、靛紫、孔雀绿间换色，保留大片接近黑色的泥面。
	vec2 q = p * vec2(6.4, 8.3) + vec2(0.19 * t, 0.0);
	q += vec2(sin(q.y * 0.83 + t), cos(q.x * 0.81 - t * 0.54));
	float folds = sin(q.x + sin(q.y * 1.1 + t * 0.45)) + 0.64 * cos(q.y + sin(q.x + t * 0.6));
	float streak = sin(5.1 * folds + 0.8 * sin(2.3 * q.x - t) + 0.7 * cos(q.y * 3.0 + t));
	float line = smoothstep(0.93, 1.0, streak) * smoothstep(-0.5, 1.6, folds);
	vec3 film = mix(vec3(0.17, 0.096, 0.235), vec3(0.047, 0.256, 0.245), 0.5 + 0.5 * sin(folds * 2.6 + t * 0.8));
	vec3 tar = mix(vec3(0.025, 0.021, 0.042), film, 0.27 + 0.15 * streak + 0.10 * folds);
	float band = smoothstep(0.6, 1.0, streak) * smoothstep(0.1, 1.5, abs(folds));
	tar += film * (0.98 * line + 0.27 * band);
	tar += vec3(0.17, 0.095, 0.034) * smoothstep(0.97, 1.0, streak) * smoothstep(0.91, 1.71, -folds);
	float glint = 0.0;
	if (kind == 1) {
		float rim = 1.0 - smoothstep(0.0, 0.57, dome_normal.y);
		float catchlight = dot(dome_normal, normalize(vec3(-0.62, 0.8, -0.55)));
		glint = smoothstep(0.93, 0.985, catchlight) + 0.4 * smoothstep(0.77, 0.89, catchlight) + 0.32 * rim;
		tar = mix(vec3(0.028, 0.014, 0.038), film * 1.4, 0.5 + 0.4 * dome_normal.y + 0.42 * rim);
	} else if (kind == 2) {
		glint = strength * (0.29 + 0.21 * cos(UV.x * TAU * 2.0));
	} else {
		NORMAL = normalize(NORMAL + vec3(0.045 * cos(q.x + folds), 0.036 * sin(q.y * 1.3 - t), 0.0) * (1.0 + 0.55 * wind));
	}
	tar = mix(tar, tar.bgr * vec3(1.4, 0.78, 0.84), 0.36 * rain);
	vec3 shine = vec3(0.59, 0.90, 0.94) * glint;
	ALBEDO = tar + shine;
	EMISSION = (tar * (0.58 - 0.11 * night + 0.18 * rain) + shine * (0.62 - 0.23 * night));
	ROUGHNESS = 0.35;
	SPECULAR = 0.24;
}
