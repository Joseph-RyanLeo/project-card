shader_type canvas_item;
render_mode unshaded;

// 只有封口向上的光束使用连续采样。贴图、卡背、粒子与检视光环不经过这张材质。
uniform vec4 gold : source_color; // 外围金色及单层不透明度
uniform vec4 core : source_color; // 主轴亮色及核心不透明度
uniform float taper; // 封口宽度占上端宽度的比例
uniform float reach; // 此矩形占完整光束高度的比例，稀有包在屏幕顶端仍有亮度
uniform int layers; // 渐变层数，第一层是主轴，后续每层增加一道明暗不同的侧光
uniform float seconds; // 共用开包计时，暂停时不会继续漂移

varying vec3 sway;

void vertex() {
	// 只在矩形四角计算缓慢摆动，三种速度打破平行光束的同步感。
	sway = sin(seconds * vec3(2.4, 3.7, 5.1) + vec3(0.0, 1.7, 4.2));
}

float shaft(float x, float width) {
	float v = x / width;
	return exp2(-v * v);
}

void fragment() {
	float rise = 1.0 - UV.y;
	float height = rise * reach;
	float aperture = mix(taper, 1.0, rise);
	float x = (2.0 * UV.x - 1.0) / max(aperture, 0.0001);
	// 以完整高度衰减，短光束在顶端自然消散，根部收束到包装内侧。
	float fade = (1.0 - smoothstep(0.48, 1.0, height)) * (1.0 - 0.54 * height);
	fade *= (1.0 - smoothstep(0.72, 1.0, abs(x))) * smoothstep(0.0, 0.024, rise);
	float axis = x - 0.052 * sway.x * rise;
	float spine = shaft(axis, 0.147 + 0.021 * sway.z);
	float hot = 0.55 * spine + 0.35 * shaft(axis, 0.038) + 0.10 * shaft(axis, 0.45);

	// 扇面按左右交替展开，宽的薄雾衬窄的透光缝。用平滑衰减替代逐层硬切。
	float haze = 0.0;
	for (int i = 1; i < 12; i++) {
		if (i >= layers) { break; }
		float k = float(i);
		float side = mod(k, 2.0) * 2.0 - 1.0;
		float offset = (k + 0.4) / float(layers);
		float broad = mod(k, 3.0) * 0.5;
		float center = side * (0.06 + offset * 0.82) + 0.045 * rise * mix(sway.y, sway.z, broad);
		float ray = shaft(x - center, mix(0.036, 0.137, broad));
		haze += (1.65 - offset * 0.55) * ray + 0.67 * shaft(x, 0.36 + offset * 0.52);
	}
	float veil = 1.0 - exp2(-1.65 * gold.a * haze);
	float light = core.a * hot;
	float opacity = light + (1.0 - light) * veil;
	vec3 color = mix(gold.rgb, core.rgb, light / max(opacity, 0.0001));
	COLOR = vec4(color * COLOR.rgb, COLOR.a * opacity * fade);
}
