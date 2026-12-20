#include "res://shaders/pixel_shadow.gdshaderinc"

uniform vec2 shadows[3]; // 活动纸外缘相对书脊的横坐标与离纸高度

// 阴影浓度也取同一个 2×2 网点的中心，避免渐变把单个网点拆成两种亮度。
float dot_center(float x) {
	return floor(x * 0.5) * 2.0 + 1.0;
}

// 书脊固定在视口中央，纸叠、纸面与凸起的剪贴纸使用同一套网点。
float page_shadow(vec2 pixel, vec2 viewport) {
	if (max(shadows[0].y, max(shadows[1].y, shadows[2].y)) <= 0.0) return 0.0;
	float px = dot_center(pixel.x) - viewport.x * 0.5;
	float shade = 0.0;
	for (int i = 0; i < 3; i++) {
		float lift = shadows[i].y;
		if (lift <= 0.0) continue;
		float width = 3.0 + lift * 0.19;
		float distance_to_edge = abs(px - shadows[i].x - lift * 0.045);
		shade += (1.0 - smoothstep(0.0, width, distance_to_edge)) * min(0.32, lift * 0.006);
	}
	return pixel_shadow(min(0.52, shade), pixel);
}

// 纸边下的签根最暗，向外逐渐疏开；正面压在纸上时不投这层影。
float tab_shadow(float span, vec2 pixel) {
	float shade = 0.31 * (1.0 - smoothstep(0.0, 16.0, dot_center(span)));
	return pixel_shadow(shade, pixel);
}
