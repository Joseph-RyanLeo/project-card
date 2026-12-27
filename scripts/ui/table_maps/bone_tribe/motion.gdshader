shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform int kind; // 火星、草叶、沙尘、雨滴、落点依次为 0 到 4
uniform float seconds;
uniform vec4 drawers;
uniform float wind;
uniform float night;
uniform float rain;
varying vec3 dye;
varying float heat;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	vec3 offset = vec3(0.0);
	heat = 0.0;
	if (kind == 0) {
		float life = fract(seconds * (0.59 + seed.y * 0.44) + seed.x);
		float a = seed.z * TAU;
		float drift = sin(6.4 * life + a + seconds * 1.1) * 0.075;
		VERTEX *= (1.0 - life * life) * (1.0 - 0.47 * rain);
		VERTEX += vec3(cos(a) * (0.15 + life * 0.27) + drift + life * (0.08 + 0.19 * wind),
			life * 1.42, sin(a) * 0.24 - life * 0.22);
		dye = mix(vec3(1.0, 0.87, 0.34), vec3(1.0, 0.23, 0.045), life);
		heat = 1.2 - 0.67 * life + 0.14 * night;
	} else if (kind == 1) {
		VERTEX.x += VERTEX.y * (0.25 + wind * 0.73) * sin(seconds * 2.7 + seed.x * TAU);
		dye = mix(vec3(0.22, 0.11, 0.036), vec3(0.85, 0.53, 0.14), smoothstep(0.0, 0.04, VERTEX.y));
	} else if (kind == 2) {
		float age = fract(seconds * (0.82 + 0.33 * seed.y) + seed.x);
		VERTEX *= sin(age * PI);
		offset = vec3((age - 0.5) * 1.67, 0.14 + 0.08 * sin(6.0 * age), age * 0.27);
		dye = vec3(0.78, 0.57, 0.35);
	} else {
		float age = fract(seconds * (1.41 + seed.y * 0.46) + seed.x);
		if (kind == 3) {
			float fall = 1.0 - min(1.0, age / 0.78);
			VERTEX *= smoothstep(0.0, 0.07, fall);
			VERTEX.x -= VERTEX.y * 0.14;
			offset = vec3(-fall * 0.27, fall * 1.82, 0.0);
			dye = vec3(0.57, 0.052, 0.096);
		} else {
			float splash = max(0.0, (age - 0.78) / 0.22);
			VERTEX.xz *= step(0.01, splash) * (0.38 + 1.53 * splash);
			VERTEX.y -= 0.018 * splash;
			dye = vec3(0.38, 0.036, 0.071);
		}
	}
	if (kind >= 2) {
		// 整粒用中心投影判定，避免个别顶点经过抽屉边缘时被拉成长三角形。
		vec3 pos = MODEL_MATRIX[3].xyz + offset;
		vec2 pixel = vec2(640.0 + pos.x * 100.0, 620.0 + pos.z * 98.480775 - (pos.y - 0.17) * 17.365);
		float left = pixel.y < 364.0 ? drawers.x : drawers.y;
		float right = pixel.y < 364.0 ? drawers.z : drawers.w;
		bool covered = pixel.x > 183.0 - 183.0 * left && pixel.x < 1097.0 + 183.0 * right;
		bool book = pixel.x > 193.0 && pixel.x < 1113.0;
		VERTEX = (pixel.y < 705.0 ? covered : book) ? vec3(0.0) : VERTEX + offset;
	}
}

void fragment() {
	ALBEDO = dye;
	EMISSION = dye * heat;
	ROUGHNESS = 0.84;
	SPECULAR = 0.12;
}
