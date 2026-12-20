shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never;

varying vec2 pane;
varying float height;

void vertex() {
	// 模型坐标按桌面比例还原为逻辑像素，旋转、缩放画布时窗影仍贴在玻璃上。
	pane = VERTEX.xz * 100.0;
	height = VERTEX.y * 100.0;
}

void fragment() {
	// 管壁有实际厚度，只让朝向镜头的外表面叠加反光，空管不会多透一层白。
	if (height < 7.25) {
		discard;
	}
	vec3 n = normalize(NORMAL);
	float x = pane.x + pane.y * 0.76;
	float light = 0.49 + 0.17 * cos(x * 0.056) + 0.15 * cos(x * 0.12);
	float rim = pow(1.0 - max(0.0, n.z), 1.6);
	float window = 1.0 - smoothstep(0.0, 0.29, abs(n.y - 0.60));
	float bounce = 1.0 - smoothstep(0.0, 0.19, abs(n.y + 0.73));
	// 破开的长高光和成对斜窗格，在六像素的液柱上留出中心纯色。
	float part = mod(x + 13.0 * sin(x * 0.019), 114.0);
	float stripe = 1.0 - smoothstep(2.5, 4.0, abs(part - 9.0));
	stripe += 0.8 * (1.0 - smoothstep(0.35, 1.4, abs(part - 17.0)));
	float shine = window * light + bounce * 0.16 + stripe * (0.16 + 0.30 * window);
	ALBEDO = mix(vec3(0.38, 0.64, 0.78), vec3(0.94, 1.0, 1.0), min(1.0, shine * 2.0));
	ALPHA = min(0.87, 0.035 + rim * 0.47 + shine);
}
