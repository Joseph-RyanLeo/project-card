// 只在本视口内树木和软茎植物的涂装副本上启用。
uniform bool grove_foliage = false;
uniform bool grove_herb = false;

float leaf_paint(vec3 pigment) {
	// 按青绿与木色分组。同一位置的相邻面角涂装亮度不同，用连续亮度驱动会拉开接缝。
	return step(1.13 * pigment.r, pigment.g);
}

vec3 leaf_breeze(vec3 p, vec3 pigment, mat4 model) {
	// 软茎整株随高度弯曲，木本只摆绿色树冠。使用局部高度，缩放后仍固定根部。
	float bend = grove_herb ? 0.058 * smoothstep(0.03, 0.69, p.y)
		: 0.016 * leaf_paint(pigment) * smoothstep(0.12, 1.55, p.y);
	vec3 axis = normalize(transpose(mat3(model)) * vec3(1.0, 0.0, 0.23));
	float x = (model * vec4(p, 1.0)).x;
	return p + axis * (bend * grove_wind(x, p.y * 4.0));
}

vec3 leaf_glaze(vec3 color, vec3 pigment, vec3 normal, vec3 key) {
	// 大块亮面稍偏黄绿，底部留青色。保留原涂装和背光上的像素网点。
	float lit = smoothstep(0.56, 0.69, dot(normal, key));
	vec3 shade = mix(vec3(0.90, 0.97, 1.04), vec3(1.17, 1.06, 0.96), lit);
	return color * mix(vec3(1.0), shade, leaf_paint(pigment) * grove_light);
}
