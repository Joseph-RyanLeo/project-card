shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 仅在拼块轮廓内沿高反差斜边取样。UI、火星、抽屉面板及平坦的阴影点阵不参与。
uniform sampler2D board : hint_screen_texture, filter_linear, repeat_disable;

varying float edge_mix;

void vertex() {
	// 抽屉以桌面像素密度绘制。分辨率越高越少混合相邻像素，保留亮边和细纹。
	edge_mix = 0.62 / max(1.0, length(MODEL_MATRIX[0].xy));
}

void fragment() {
	const vec3 luma = vec3(0.299, 0.587, 0.114);
	vec2 p = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;
	vec4 center = textureLod(board, uv, 0.0);
	float left = dot(textureLod(board, uv - vec2(p.x, 0.0), 0.0).rgb, luma);
	float right = dot(textureLod(board, uv + vec2(p.x, 0.0), 0.0).rgb, luma);
	float up = dot(textureLod(board, uv - vec2(0.0, p.y), 0.0).rgb, luma);
	float down = dot(textureLod(board, uv + vec2(0.0, p.y), 0.0).rgb, luma);
	vec2 along = vec2(up - down, right - left);
	float slope = min(abs(along.x), abs(along.y));
	float span = max(abs(along.x), abs(along.y));
	// 同时有横纵分量才做亚像素混合，保留水平锯口、金属高光和原色块。
	float weight = smoothstep(0.05, 0.28, slope) * smoothstep(0.15, 0.4, span);
	vec2 offset = along * (0.6 / max(0.01, span)) * p;
	vec4 edge = 0.5 * (textureLod(board, uv - offset, 0.0) + textureLod(board, uv + offset, 0.0));
	COLOR = mix(center, edge, edge_mix * weight);
}
