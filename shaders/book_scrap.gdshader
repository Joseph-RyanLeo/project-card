shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/book_curve.gdshaderinc"
#include "res://shaders/book_shadow.gdshaderinc"

uniform sampler2D text_layer : source_color, filter_nearest, repeat_disable;
uniform sampler2D outline : filter_nearest, repeat_disable;
uniform sampler2D paper : source_color, filter_nearest, repeat_disable;
uniform vec4 source; // 原稿中的控件矩形，单位为像素
uniform vec2 on_page;
uniform bool left;
uniform float half_width;
uniform bool moving;
uniform bool backing;
uniform float cover_angle = 3.14159265;
varying vec2 local;
varying vec2 slope;
varying float rise;

// 与设置的九宫格相同，中间平直区只用一行一列。
float silhouette(vec2 p) {
	if (any(lessThan(p, vec2(0.0))) || any(greaterThanEqual(p, source.zw))) return 0.0;
	vec2 last = vec2(textureSize(outline, 0)) - vec2(1.0);
	vec2 border = last - vec2(5.0, 4.0);
	vec2 texel = min(p, border) + max(vec2(0.0), p - source.zw + last - border + vec2(1.0));
	return texture(outline, (floor(texel) + 0.5) / (last + 1.0)).a;
}

void vertex() {
	float margin = backing ? 5.0 : 0.0;
	local = UV * (source.zw + 2.0 * margin) - margin;
	vec2 p = on_page + local;
	// 纸心贴紧，右下撕边有轻微翘起。转过书脊时惯性带起自由角。
	float tip = smoothstep(0.83, 1.0, UV.x) * smoothstep(0.33, 1.0, UV.y);
	float curl = pow(tip, 2.0) + 0.32 * pow((1.0 - UV.x) * (1.0 - UV.y), 9.0);
	rise = curl * (3.6 + 2.4 * sin(turn * PI));
	float lift = backing ? 0.12 : 1.25 + rise;
	if (moving) {
		if (left) p.x = page_size.x - p.x;
		vec2 tangent;
		VERTEX = surface_point(p, lift * direction * (left ? -1.0 : 1.0), tangent);
		slope = tangent;
	} else {
		VERTEX = vec3(local.x - source.z * 0.5, source.w * 0.5 - local.y, lift);
		slope = vec2(1.0, 0.0);
	}
}

void fragment() {
	vec2 p = on_page + local;
	float distance_to_fold = left ? 1.0 - p.x / page_size.x : p.x / page_size.x;
	float edge = distance_to_fold * page_size.x / half_width;
	float crease = (0.13 + 0.13 * sin(cover_angle)) * exp(-edge * 17.0);
	float shade = moving ? paper_light(normalize(slope), (direction < 0.0) == left, distance_to_fold) :
		1.0 - crease - (left ? 0.24 * sin(cover_angle) : 0.32 * (1.0 - smoothstep(cos(cover_angle) - 0.04, cos(cover_angle) + 0.38, edge)));
	if (!moving) shade *= 1.0 - page_shadow(FRAGCOORD.xy, VIEWPORT_SIZE);
	if (backing) {
		// 用干净的原稿纸面盖住贴纸原位，抬角时底下不会出现第二份文字。
		vec2 uv = p / page_size;
		uv.x = (uv.x + (left ? 0.0 : 1.0)) * 0.5;
		vec2 offset = vec2(1.0, 2.0) + rise * vec2(0.36, 0.63);
		float contact = silhouette(local - offset);
		float penumbra = silhouette(local - offset * 1.55);
		if (contact + penumbra + silhouette(local) < 0.5) discard;
		ALBEDO = texture(paper, uv).rgb * shade * (1.0 - contact * 0.22 - penumbra * 0.12);
	} else {
		if (silhouette(local) < 0.5) discard;
		vec2 uv = (source.xy + local) / vec2(textureSize(text_layer, 0));
		vec3 ink = texture(text_layer, uv).rgb;
		float bevel = 0.105 * (silhouette(local + vec2(1.0)) - silhouette(local - vec2(1.0)));
		ALBEDO = ink * shade * (1.0 + bevel + rise * 0.036);
	}
}
