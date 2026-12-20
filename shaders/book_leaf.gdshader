shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://shaders/book_curve.gdshaderinc"
#include "res://shaders/book_film.gdshaderinc"
#include "res://shaders/book_shadow.gdshaderinc"

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform sampler2D film_mask : filter_nearest, repeat_disable;
uniform bool reflective;
uniform vec3 faces; // 正面编号、背面编号、图集总列数
uniform bool bookmark;
uniform vec2 tab_tangent;
uniform vec2 tab_extent; // 签面外伸长度和压入纸页的宽度
uniform sampler2D ribbon : source_color, filter_nearest, repeat_disable;
uniform vec4 ribbon_rect; // 局内右页的固定书签，以书脊中点为原点
varying vec2 slope;

void vertex() {
	if (bookmark) {
		slope = tab_tangent;
		float span = mix(-tab_extent.y, tab_extent.x, UV.x);
		vec2 edge = columns[columns.length()-1] + slope * span;
		// 同一枚签朝右时露在纸上，翻到左边时压到纸后。
		edge += direction * vec2(-slope.y, slope.x) * 0.16;
		VERTEX = vec3(edge.x * direction, edge.y, UV.y * page_size.y);
	} else {
		vec2 tangent;
		VERTEX = surface_point(UV * page_size, 0.0, tangent);
		slope = tangent;
	}
}

void fragment() {
	bool front = FRONT_FACING == (direction > 0.0);
	float u = FRONT_FACING ? UV.x : 1.0 - UV.x;
	float x = bookmark ? (FRONT_FACING ? 1.0 : 0.0) : (front ? faces.x : faces.y);
	vec2 uv = vec2((x + u) / faces.z, UV.y);
	vec4 pixel = texture(atlas, uv);
	if (pixel.a < 0.4) discard;
	vec2 tangent = normalize(slope);
	float light = paper_light(tangent, front, bookmark ? 1.0 : UV.x);
	if (bookmark && !FRONT_FACING) {
		float span = mix(-tab_extent.y, tab_extent.x, UV.x);
		light *= 1.0 - tab_shadow(span, FRAGCOORD.xy);
	}
	float shine = 0.0;
	if (reflective && x < 2.0) {
		// 只有首张正面与末张背面有卡袋，反光图始终只有这两列。
		vec3 film = texture(film_mask, vec2((x + u) * 0.5, UV.y)).rgb;
		vec2 normal = vec2(-tangent.y * direction, tangent.x) * (front ? 1.0 : -1.0);
		shine = pocket_glint(film, normal, turn);
	}
	ALBEDO = mix(pixel.rgb * light, vec3(1.0, 0.98, 0.92), shine);
	// 只在右面仍覆盖签带的像素上显示它。签尖由静止书页绘制，卷过书脊时不随纸移到左侧。
	if (FRONT_FACING && ribbon_rect.z > 0.0) {
		vec2 local = ((SCREEN_UV - 0.5) * VIEWPORT_SIZE - ribbon_rect.xy) / ribbon_rect.zw;
		if (all(greaterThanEqual(local, vec2(0.0))) && all(lessThan(local, vec2(1.0)))) {
			vec4 strip = texture(ribbon, local);
			ALBEDO = mix(ALBEDO, strip.rgb, strip.a);
		}
	}
}
