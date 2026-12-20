shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

#include "res://shaders/pixel_shadow.gdshaderinc"

uniform bool projected = false;
uniform bool vertex_shadow = false; // 月辉矿脉使用模型自带的接触阴影，其余模型用底面椭圆
void fragment() {
	if (projected) discard;
	float opacity = vertex_shadow ? COLOR.a : (1.0 - smoothstep(0.14, 0.5, length(UV - vec2(0.5)))) * 0.48;
	ALBEDO = vertex_shadow ? COLOR.rgb : vec3(0.022, 0.009, 0.028);
	ALPHA = pixel_shadow(opacity, FRAGCOORD.xy * 0.5);
}
