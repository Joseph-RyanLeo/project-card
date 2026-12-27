shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/pixel_shadow.gdshaderinc"

uniform sampler2D pocket_reflection : filter_nearest, repeat_disable;
uniform ivec2 page_atlas_size;
uniform bool reflective = false; // 普通书页只计算纸面和投影
#include "res://shaders/book_film.gdshaderinc"
varying vec4 page_light;

varying vec2 canvas_density;

void vertex() {
	canvas_density = shadow_canvas_density(CANVAS_MATRIX);
	page_light = COLOR;
}

void fragment() {
	// 同一个 CanvasItem 也画投影和书签。只有取样纸面图集时读取网格的光照数据。
	if (UV.x < 0.0) {
		COLOR.a = pixel_shadow(COLOR.a, FRAGCOORD.xy / canvas_density);
	} else if (textureSize(TEXTURE, 0) == page_atlas_size) {
		vec4 page = texture(TEXTURE, UV);
		float reflection = 0.0;
		if (reflective) {
			vec3 film = texture(pocket_reflection, UV).rgb;
			reflection = pocket_glint(film, page_light.gb * 2.0 - vec2(1.0), page_light.a);
		}
		COLOR = vec4(mix(page.rgb * pixel_light(page_light.r, FRAGCOORD.xy / canvas_density), vec3(1.0, 0.98, 0.92), reflection), page.a);
	}
}
