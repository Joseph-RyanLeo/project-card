shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/rare_rune_foil.gdshaderinc"

uniform bool holographic = false;
uniform float phase = -1.0; // 负值等待同步，II 级使用一级帧号，III 级使用 0～1 的连续相位
varying vec2 local_pixel;
varying vec4 tint;

// 一级图集中前八帧的亮带范围，按左上角起算的像素横纵坐标之和取样。
const vec2 BANDS[8] = {
	vec2(7., 13.), vec2(9., 16.), vec2(13., 21.), vec2(17., 30.),
	vec2(24., 33.), vec2(29., 33.), vec2(34., 37.), vec2(35., 37.)
};

void vertex() {
	local_pixel = VERTEX;
	tint = COLOR;
}

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	if (phase >= 0.0 && rune_ink(source.rgb)) {
		if (holographic) {
			source.rgb = laser_foil(source.rgb, local_pixel, phase, true);
		} else if (phase < 8.0) {
			vec2 band = BANDS[int(phase)];
			float diagonal = floor(local_pixel.x) + floor(local_pixel.y);
			if (diagonal >= band.x && diagonal <= band.y) {
				source.rgb = mix(source.rgb, vec3(1.0), 0.43);
			}
		}
	}
	COLOR = source * tint;
}
