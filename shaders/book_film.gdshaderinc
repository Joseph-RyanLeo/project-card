uniform vec3 lamp_direction = vec3(-0.76, -0.26, 0.88); // 灯固定在书本左上方

// 平铺扫光淡出后，薄膜反射由纸面的朝向和卡袋局部褶皱共同决定。
float pocket_glint(vec3 film, vec2 normal_xz, float phase) {
	vec3 normal = normalize(vec3(normal_xz.x + (film.g * 2.0 - 1.0) * 0.20, 0.0, normal_xz.y));
	vec3 light = normalize(lamp_direction);
	vec3 halfway = normalize(light + vec3(0.0, 0.0, 1.0));
	float alignment = max(dot(normal, halfway), 0.0);
	float specular = 0.69 * pow(alignment, 105.0) + 0.20 * pow(alignment, 26.0);
	float front_light = smoothstep(0.0, 0.18, dot(normal, light));
	float turn_weight = smoothstep(0.02, 0.13, phase) * (1.0 - smoothstep(0.82, 1.0, phase));
	float flat_light = film.b * (1.0 - smoothstep(0.0, 0.13, phase));
	return min(0.73, flat_light + film.r * specular * front_light * turn_weight);
}
