shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/book_shadow.gdshaderinc"

uniform sampler2D spread : source_color, filter_nearest, repeat_disable;
uniform vec2 region;
uniform bool left_page;
uniform float angle;
uniform float page_width;

void fragment() {
	vec4 paper = texture(spread, vec2(region.x + UV.x * region.y, UV.y));
	if (paper.a < 0.4) discard;
	float height = max(0.0, sin(angle));
	float distance_to_fold = left_page ? 1.0 - UV.x : UV.x;
	float crease = exp(-distance_to_fold * 17.0);
	float shadow = left_page ? 0.24 * height :
		0.32 * (1.0 - smoothstep(cos(angle) - 0.04, cos(angle) + 0.38, distance_to_fold));
	float span = distance_to_fold * region.y * float(textureSize(spread, 0).x) - page_width;
	if (left_page && span >= 0.0) shadow += tab_shadow(span, FRAGCOORD.xy);
	float light = 1.0 - shadow - (0.13 + 0.13 * height) * crease;
	ALBEDO = paper.rgb * light * (1.0 - page_shadow(FRAGCOORD.xy, VIEWPORT_SIZE));
}
