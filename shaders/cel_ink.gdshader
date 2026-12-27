shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/cel_marks.gdshaderinc"

uniform float density = 2.0; // 每个游戏像素对应的视口像素数，事件板取 2
uniform bool sparks = false; // 仅 Fxx_Pixels 层打开
uniform bool action_palette = false; // 基础行动逐发染色，默认保留原画
uniform vec4 body_color : source_color = vec4(1.0);
uniform vec4 side_color : source_color = vec4(1.0);
uniform bool paint = true; // 关闭后看同一帧的原色

void vertex() {
	vec3 p = VERTEX;
	if (sparks) {
		p -= (vec3(UV, UV2.x) - 0.5) * UV2.y;
	}
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(p, 1.0));
	if (sparks) {
		// GLB 以缩小网格切换姿势。非活动帧不能重新扩成方点。
		clip = length(MODEL_MATRIX[0].xyz) < 0.0001 ? vec4(2.0, 2.0, 2.0, 1.0)
			: spark_clip(clip, UV, VIEWPORT_SIZE, density);
	}
	POSITION = clip;
}

vec3 recolor(vec3 source) {
	float value = max(source.r, max(source.g, source.b));
	bool edge = min(source.r, min(source.g, source.b)) > 0.65;
	bool back = source.b > source.g * 2.0;
	vec3 base = (sparks || edge || back) ? side_color.rgb : body_color.rgb;
	float tier = value < 0.18 ? 0.30 : (value < 0.46 ? 0.56 : (value < 0.82 ? 0.84 : 1.0));
	return edge ? mix(base * tier, vec3(1.0), 0.28) : base * tier;
}

void fragment() {
	vec3 rgb = action_palette ? recolor(COLOR.rgb) : COLOR.rgb;
	if (paint && !sparks) {
		vec3 shade = action_palette ? recolor(vec3(UV.y, UV2)) : vec3(UV.y, UV2);
		rgb = event_ink(rgb, vec4(UV.x, shade), FRAGCOORD.xy / density);
	}
	ALBEDO = OUTPUT_IS_SRGB ? mix(12.92 * rgb, 1.055 * pow(rgb, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), rgb)) : rgb;
}
