shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/pixel_shadow.gdshaderinc"

void fragment() {
	COLOR.a = pixel_shadow(COLOR.a, FRAGCOORD.xy);
}
