shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/table_map_surface.gdshaderinc"

uniform vec4 cornflower : source_color;
uniform vec4 twilight : source_color;
uniform vec4 saffron : source_color;
uniform vec4 velvet : source_color;
uniform float roughness;
uniform bool map_has_ground = false; // 整桌地图已挂入时让出棋盘两侧的连续地貌
varying float across;
varying float top;
varying vec2 surface_position;

void vertex() {
	// runner.glb 的斜纹每向右一米，沿 -Z 偏移 0.124679 米。
	across = VERTEX.z + VERTEX.x * 0.124679;
	top = NORMAL.y;
	surface_position = VERTEX.xz;
}

void fragment() {
	// 整桌地貌在棋盘两侧连续露出，河流不再被横穿的桌旗斜纹截断。
	if (map_has_ground && abs(surface_position.x) > 4.51) discard;
	// 两侧对称，尺寸取自模型材质交界（米）。相邻色带共用同一条覆盖率曲线。
	float d = abs(across);
	float pixel = max(fwidth(across), 0.00001);
	vec3 paint = velvet.rgb;
	if (top > 0.5) {
		float trim = clamp((d - 2.015413) / pixel + 0.5, 0.0, 1.0);
		vec4 edges = clamp((d - vec4(2.148410, 2.209793, 2.332559, 2.393942)) / pixel + 0.5, 0.0, 1.0);
		float inset = clamp((d - 2.281407) / pixel + 0.5, 0.0, 1.0);
		paint = mix(cornflower.rgb, twilight.rgb, trim);
		paint += (saffron.rgb - twilight.rgb) * ((edges.x - edges.y) + (edges.z - edges.w));
		paint += (velvet.rgb - twilight.rgb) * (inset - edges.z);
	}
	ALBEDO = map_surface(paint, surface_position, true) * COLOR.rgb;
	ROUGHNESS = roughness;
}
