// 由 CollectionPageCurl 的等弧长采样驱动。横截面为离书脊距离和向镜头抬起的高度。
uniform vec2 columns[41];
uniform float direction = 1.0;
uniform vec2 page_size;
uniform float turn;

vec3 surface_point(vec2 px, float lift, out vec2 tangent) {
	float sample_x = clamp(px.x / page_size.x, 0.0, 1.0) * float(columns.length() - 1);
	int i = min(int(sample_x), columns.length() - 2);
	vec2 edge = mix(columns[i], columns[i+1], sample_x - float(i));
	tangent = normalize(columns[min(i+2, columns.length()-1)] - columns[max(i-1, 0)]);
	edge += vec2(-tangent.y, tangent.x) * lift;
	return vec3(direction * edge.x, edge.y, px.y);
}

float paper_light(vec2 tangent, bool front, float distance_to_fold) {
	float tilt = (front ? 1.0 : -1.0) * direction * tangent.y;
	float shade = 0.31 * (1.0 - abs(tangent.x)) + 0.15 * exp(-distance_to_fold * 12.0);
	return 1.0 - sin(turn * PI) * (shade - 0.09 * tilt);
}
