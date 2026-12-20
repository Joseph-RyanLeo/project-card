#include "res://shaders/card_finish.gdshaderinc"

// 五列均为双色，暗底最亮通道不超过 138，图案最亮通道至少为 195。
bool rune_ink(vec3 source) {
	return max(max(source.r, source.g), source.b) > 0.65;
}

// 揭晓和成牌共用弯曲的斜向色带，坐标以符文中心为原点。
float laser_sweep(vec2 uv, float phase) {
	float wave = sin(TAU * (uv.x * 0.63 - uv.y * 0.48 + phase));
	return dot(uv, vec2(0.58, 0.82)) + 0.09 * wave;
}

vec3 laser_foil(vec3 base, vec2 p, float phase, bool follow_element) {
	float grain = finish_hash(floor(p)) - 0.5;
	float sweep = laser_sweep(p / 23.0 - 0.5, phase);
	float peak = 0.5 + 0.5 * cos(TAU * (sweep - phase));
	float silver = pow(peak, 23.0);
	float spectrum = 1.13 * sweep + phase + 0.035 * grain;
	if (follow_element) {
		// 由当前图集亮纹反推光谱相位，战斗中临时换元素也能跟随。两侧偏色随光带移动。
		float hue = atan(1.73205 * (base.b - base.g), 2.0 * base.r - base.g - base.b) / TAU;
		vec3 foil = finish_spectrum(hue + 0.11 * sin(TAU * spectrum));
		foil = mix(foil, vec3(1.0), 0.05 + silver * 0.61);
		return mix(base, foil, 0.40 + 0.46 * peak + 0.07 * grain);
	}
	vec3 foil = mix(finish_spectrum(spectrum), vec3(1.0), 0.16 + silver * 0.65);
	return mix(base, foil, 0.54 + 0.42 * peak + 0.08 * grain);
}
