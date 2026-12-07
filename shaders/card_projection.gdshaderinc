// 整卡与全息前后层共用同一旋转；内层只改变深度，不再叠加自己的角度。
mat3 card_inverse_rotation(vec2 force, float tilt_degrees) {
	float y_angle = radians(force.x * tilt_degrees);
	float x_angle = radians(-force.y * tilt_degrees);
	float sin_y = sin(y_angle);
	float cos_y = cos(y_angle);
	float sin_x = sin(x_angle);
	float cos_x = cos(x_angle);
	return mat3(
		vec3(cos_y, 0.0, -sin_y),
		vec3(sin_y * sin_x, cos_x, cos_y * sin_x),
		vec3(sin_y * cos_x, -sin_x, cos_y * cos_x)
	);
}

// 检视画布的采样坐标，供透视后的轮廓光和遮罩共用。
vec2 card_projected_sample(vec2 uv, mat3 rotation) {
	float perspective = tan(radians(72.0) * 0.5);
	float distance = 0.5 / perspective + 0.5;
	vec3 projected = rotation * vec3((uv - 0.5) / (1.0 + perspective), 0.5 / perspective);
	return projected.xy * (distance * rotation[2].z / max(projected.z, 0.001))
		- distance * rotation[2].xy + 0.5;
}

// 卡牌靠袋底的一端近乎平直，露出的一端有更明显的弯曲。
vec2 card_pocket_sample(vec2 point, float canvas_height, float bend_px) {
	float upper = 1.0 - clamp(point.y / max(canvas_height, 1.0), 0.0, 1.0);
	return point - vec2(bend_px * upper * upper, 0.0);
}
