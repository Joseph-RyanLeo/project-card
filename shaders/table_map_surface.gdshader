shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/table_map_surface.gdshaderinc"

uniform vec4 base_color : source_color = vec4(1.0); // 保留源材质底色，敌我软垫各自传入
uniform sampler2D base_texture : source_color, filter_nearest, repeat_enable;
uniform bool has_texture = false; // 原木材质有贴图时继续采样
uniform bool use_vertex_color = false; // 保留模型烘焙的边沿压暗
uniform bool fabric = false; // 毡面降低地图染色，优先维持敌我区分
uniform float base_roughness = 0.9; // 沿用原材质粗糙度，雨天略微润湿
varying vec2 surface_position;

void vertex() {
	surface_position = VERTEX.xz;
}

void fragment() {
	vec3 paint = base_color.rgb;
	if (has_texture) paint *= texture(base_texture, UV).rgb;
	paint = map_surface(paint, surface_position, fabric);
	if (use_vertex_color) paint *= COLOR.rgb;
	ALBEDO = paint;
	ROUGHNESS = clamp(base_roughness - map_wet * 0.12, 0.65, 1.0);
}
