// 无贴图的局部色斑。三种地表共用格点噪声，避免每次采样执行四次三角函数。
float styx_hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float styx_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(styx_hash(i), styx_hash(i + vec2(1, 0)), f.x),
		mix(styx_hash(i + vec2(0, 1)), styx_hash(i + vec2(1)), f.x), f.y);
}
