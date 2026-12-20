shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

// 局部包围盒随抽屉移动。按正交相机投影到设计像素，保留倒角切口。
uniform vec3 center;
uniform vec3 half_extent;
uniform float corner;
varying vec3 local;

void vertex() {
	local = VERTEX - center;
}

void fragment() {
	vec3 inset = (half_extent - abs(local)) * 100.0;
	float side = inset.x;
	float edge = inset.z * 0.984808;
	float cut = (side + edge - corner) * 0.707107;
	float rim = min(min(side, edge), cut);
	float bottom = (half_extent.y + local.y) * 17.3648;
	float depth = (half_extent.y - local.y) * 17.3648;
	// 正面保留侧壁色，只勾顶棱、左右边和底棱。
	float dist = rim;
	if (depth >= 1.0) {
		// 斜切面离正面越远，edge 越大。按切角平面一起判断，避免下角断线。
		if (min(edge, cut) > 2.0) discard;
		float seam = abs(side - corner) * 2.0;
		float slope = side < corner ? 0.707107 : 1.0;
		dist = min(min(side, seam), min(bottom, depth) * slope);
	}
	if (dist >= 2.0) discard;
	ALBEDO = vec3(0.036, 0.007, 0.006);
	if (OUTPUT_IS_SRGB) ALBEDO = vec3(0.21, 0.075, 0.064);
}
