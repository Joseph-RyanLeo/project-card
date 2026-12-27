shader_type spatial;
render_mode cull_disabled;

uniform bool fault = false; // 双面断壁和朝上的石灰岩地面共用光照程序
uniform float glow = 0.0; // 公共时段的矿石发光量
uniform float seconds = 0.0; // 与手和浮尘同步的可见时间
uniform float wet = 0.0; // 渗水使台阶低处积水，保留高处干燥石皮
varying vec2 plane;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.x, p.y, p.x) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), f.x), f.y);
}

void vertex() {
	plane = VERTEX.xz;
}

void fragment() {
	if (fault) {
		// UV.x 是距裂口中心的相对距离，UV.y 为沿岩壁的距离。保留纵深暗带。
		float d = abs(UV.x);
		float tide = 0.70 + 0.18 * sin(UV.y * 3.3 - seconds * 1.45)
			+ 0.12 * sin(UV.y * 7.6 + seconds * 0.85);
		float core = 1.0 - smoothstep(0.0, 0.62, d);
		float shelf = 1.0 - smoothstep(0.0, 0.042, abs(d - 0.79));
		float silica = 1.0 - smoothstep(0.0, 0.018, abs(d - 0.91));
		float scatter = 1.0 - smoothstep(0.71, 1.23, d);
		vec3 pigment = COLOR.rgb;
		ALBEDO = pigment + vec3(0.024, 0.09, 0.15) * (shelf + 0.7 * silica + core);
		ROUGHNESS = 0.88 - 0.32 * core;
		SPECULAR = 0.13;
		EMISSION = glow * (vec3(0.012, 0.095, 0.34) * scatter + vec3(0.18, 0.56, 0.69) * (1.0 - smoothstep(0.018, 0.094, d))
			+ tide * (vec3(0.04, 0.56, 0.86) * core * core + vec3(0.04, 0.53, 0.91) * (shelf + silica * 0.38)));
	} else {
		vec2 p = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * plane;
		float broad = noise(p * 1.63);
		float chip = noise(p * 12.0);
		float grain = hash(floor(p * 76.0));
		// 两组斜向节理切开大块页岩；同一条节理分出背光、亮边与薄夹层。
		vec2 seam = p * vec2(0.92, 1.61) + broad * vec2(0.57, -0.45) + 0.074 * chip;
		seam.x += floor(seam.y) * 0.42;
		vec2 slab = fract(seam);
		float stone = hash(floor(seam));
		float split = min(min(slab.x, 1.0 - slab.x), min(slab.y, 1.0 - slab.y));
		float edge = 1.0 - smoothstep(0.003, 0.023, split);
		float glint = 1.0 - smoothstep(0.016, 0.050, min(slab.x, slab.y));
		float layers = noise(p * vec2(3.6, 20.0) + broad * 3.0);
		vec3 limestone = mix(vec3(0.235, 0.254, 0.33), vec3(0.39, 0.42, 0.48), broad);
		limestone += (stone - 0.5) * vec3(0.085, 0.072, 0.057);
		limestone += vec3(0.079 * (chip - 0.5) + 0.054 * (grain - 0.5) + 0.06 * (layers - 0.5));
		limestone += (glint * 0.067 - edge * 0.13) * smoothstep(0.2, 0.72, chip + 0.25 * stone);
		float pool = smoothstep(0.45, 0.72, broad + 0.25 * layers - 0.12 * stone) * wet;
		ALBEDO = limestone * mix(vec3(1.0), vec3(0.55, 0.71, 0.89), pool);
		ROUGHNESS = mix(0.94, 0.29, pool);
		SPECULAR = mix(0.16, 0.65, pool);
	}
}
