shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/battle_sample_dither.gdshaderinc"

uniform float pixel_size = 2.0; // 旋转后的屏幕像素块边长
uniform float dissolve_phase : hint_range(0.0, 1.0) = 0.0; // 命中后由飞行时钟推动的点阵消散量
const vec2 FRAME_GRID = vec2(4.0, 3.0); // 每击四帧，图集三种斩击
const vec2 CELL_SIZE = vec2(224.0, 200.0); // 每格原生大小，用于限制跨帧采样

varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 pixel = floor(world_position / pixel_size);
	vec2 offset = (pixel + vec2(0.5)) * pixel_size - world_position;
	mat2 world_derivatives = mat2(dFdx(world_position), dFdy(world_position));
	mat2 uv_derivatives = mat2(dFdx(UV), dFdy(UV));
	vec2 snapped_uv = UV + uv_derivatives * inverse(world_derivatives) * offset;
	vec2 cell = floor(UV * FRAME_GRID);
	vec2 edge = vec2(0.5) / CELL_SIZE;
	vec2 local = clamp(snapped_uv * FRAME_GRID - cell, edge, vec2(1.0) - edge);
	vec4 source = texture(TEXTURE, (cell + local) / FRAME_GRID);
	// 以重绘色板区分黑芯与紫边，让黑芯比紫色轮廓晚一点断开。
	bool core = source.r < 0.12 && source.b < 0.25;
	float remaining = 1.0 - smoothstep(core ? 0.38 : 0.0, 1.0, dissolve_phase);
	source.a *= step(battle_sample_threshold(ivec2(pixel)), remaining);
	COLOR = source;
}
