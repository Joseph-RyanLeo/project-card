shader_type spatial;

#include "res://shaders/book_shadow.gdshaderinc"

uniform vec4 dye : source_color;
uniform vec2 depth_range; // 顶页到封板的局部 Y 坐标，前后两叠方向相反
uniform vec2 edge_scale; // 两端宽度相对闭合书口的比例
uniform float foot_scale = 0.0; // 最底层下书口相对半页高度的延伸比例
uniform float opening;
uniform vec3 paper_edge_light = vec3(1.0); // 仅局内书注入桌面漫反射，局外沿用原纸叠
varying float depth;

void vertex() {
	depth = clamp((VERTEX.y - depth_range.x) / (depth_range.y - depth_range.x), 0.0, 1.0);
	// 铰链不动，只让离封板较近的纸层伸得更远。合上后恢复原来的齐口。
	VERTEX.x *= mix(1.0, mix(edge_scale.x, edge_scale.y, depth), opening);
	VERTEX.z += max(VERTEX.z, 0.0) * foot_scale * depth * opening;
}

void fragment() {
	// 打开时六层纸分成两叠，折边处留一条较深的压痕。
	float layer = depth * 6.0;
	float line = smoothstep(0.59, 0.77, fract(layer));
	float seam = smoothstep(2.6, 2.8, layer) * (1.0 - step(3.0, layer));
	vec3 ivory = vec3(0.88, 0.71, 0.51);
	vec3 edge = ivory * (1.0 - 0.10 * step(3.0, layer) - 0.17 * line - 0.09 * seam);
	ALBEDO = dye.rgb * (1.0 - opening);
	ROUGHNESS = 0.68;
	EMISSION = edge * opening * paper_edge_light * (1.0 - page_shadow(FRAGCOORD.xy, VIEWPORT_SIZE));
}
