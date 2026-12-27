shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/pixel_shadow.gdshaderinc"

varying vec2 canvas_density;

void vertex() {
	canvas_density = shadow_canvas_density(CANVAS_MATRIX);
}

void fragment() {
	COLOR.a = pixel_shadow(COLOR.a, FRAGCOORD.xy / canvas_density);
}
