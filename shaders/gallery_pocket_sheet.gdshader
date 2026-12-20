shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/pixel_shadow.gdshaderinc"

#include "res://shaders/card_projection.gdshaderinc"

uniform vec2 sheet_size;
uniform vec2 grid_step;
uniform float first_column_extra; // 卡牌图鉴首列与收藏实例之间额外留出的横向像素
uniform vec2 grid_count;
uniform vec2 pocket_center; // 从塑料页左上角到首格中心的像素坐标
uniform vec2 pocket_half_size;
uniform vec2 book_origin; // 两张塑料页在同一双页坐标中计算环境反光
uniform vec2 light_position;
uniform float light_weight = 0.0;
uniform float sweep_visibility = 1.0; // 平铺扫光在翻页前后淡出、淡入的比例
uniform bool reflection_mask_only = false; // 单独输出塑料反光范围和褶皱，供卷页光照使用
uniform vec4 exposed_card; // 正在抽插的卡面在合成画布中的原点和大小，零尺寸表示没有抽插
uniform mat3 exposed_to_card; // 从双页像素坐标逆变换到倾斜后的整卡画布
uniform vec3 exposed_pose; // 袋口高度、整卡画布高度、卡面弯曲像素

const vec3 SEAL_COLOR = vec3(0.23, 0.17, 0.15); // 热压封线的暗边颜色
const vec3 FILM_COLOR = vec3(0.90, 0.93, 0.94); // 透明塑料在散射光下的浅色
const vec3 REFLECTION_COLOR = vec3(1.0, 0.98, 0.92); // 模拟环境长灯的暖白色
const float SHEET_RADIUS = 6.0; // 塑料整页的圆角像素半径
const float POCKET_RADIUS = 4.0; // 单格封边的圆角像素半径

float rounded_rect_distance(vec2 point, vec2 half_size, float radius) {
	vec2 delta = abs(point) - half_size + vec2(radius);
	return length(max(delta, vec2(0.0))) + min(max(delta.x, delta.y), 0.0) - radius;
}

float soft_line(float distance, float width) {
	float normalized = distance / width;
	return exp(-normalized * normalized);
}

void fragment() {
	vec2 point = UV * sheet_size;
	vec2 pixel = floor(point) + vec2(0.5);
	vec2 book_point = book_origin + point;
	if (exposed_card.z > 0.0 && book_point.y < exposed_pose.x) {
		vec2 card_point = (exposed_to_card * vec3(book_point, 1.0)).xy;
		card_point = card_pocket_sample(card_point, exposed_pose.y, exposed_pose.z) - exposed_card.xy;
		if (all(greaterThanEqual(card_point, vec2(0.0))) && all(lessThan(card_point, exposed_card.zw))) {
			discard;
		}
	}
	float sheet_edge = rounded_rect_distance(pixel - sheet_size * 0.5, sheet_size * 0.5, SHEET_RADIUS);
	if (sheet_edge > 0.0) {
		discard;
	}

	vec2 offset = pixel - pocket_center;
	float first_split = (grid_step.x + first_column_extra) * 0.5;
	offset.x = offset.x < first_split ? 0.0 : offset.x - first_column_extra;
	vec2 cell = clamp(floor(offset / grid_step + vec2(0.5)), vec2(0.0), grid_count - vec2(1.0));
	vec2 center = pocket_center + cell * grid_step;
	center.x += step(1.0, cell.x) * first_column_extra;
	vec2 local = pixel - center;
	float pocket_edge = rounded_rect_distance(local, pocket_half_size, POCKET_RADIUS);
	float pocket = step(pocket_edge, 0.0);
	float outer_weld = 1.0 - smoothstep(0.5, 2.7, abs(pocket_edge - 0.8));
	float inner_rim = 1.0 - smoothstep(0.45, 1.4, abs(pocket_edge + 1.8));

	// 各格上口有一条略弯的双边薄唇，侧边和底边留热压点。
	float opening_y = local.y + pocket_half_size.y - 2.0 - 1.7 * (1.0 - pow(clamp(abs(local.x) / pocket_half_size.x, 0.0, 1.0), 2.0));
	float opening_span = 1.0 - smoothstep(pocket_half_size.x - 7.0, pocket_half_size.x - 2.0, abs(local.x));
	float opening_glint = opening_span * soft_line(opening_y, 0.75);
	float along_weld = abs(local.x) / pocket_half_size.x > abs(local.y) / pocket_half_size.y ? pixel.y : pixel.x;
	float weld_dot = step(1.8, mod(along_weld, 3.5)) * step(0.2, pocket_edge) * (1.0 - step(1.8, pocket_edge));
	weld_dot *= step(0.0, local.y + pocket_half_size.y - 7.0);

	// 褶皱固定在袋子坐标里。同一道环境光经过褶皱时，反射位置会局部向两边偏折。
	vec2 pocket_uv = (point - center) / (pocket_half_size * 2.0) + vec2(0.5);
	float variation = fract((cell.x + book_origin.x * 0.016) * 0.37 + cell.y * 0.61);
	float fold_side = variation < 0.5 ? 1.0 : -1.0;
	float fold_y = pocket_uv.y;
	float fold_path = 0.15 + 0.055 * sin(fold_y * 5.0 + variation * 4.0) + fold_y * fold_y * 0.08;
	float fold_distance = ((pocket_uv.x - 0.5) * fold_side + 0.5 - fold_path) * pocket_half_size.x * 2.0;
	float fold_length = smoothstep(0.11, 0.43, fold_y) * (1.0 - smoothstep(0.87, 0.99, fold_y)) * pocket;
	float fold_ridge = soft_line(fold_distance, 3.9) * fold_length;
	float fold_lip = soft_line(fold_distance + 3.2, 1.65) * fold_length;
	float slope = (fold_ridge - fold_lip) * fold_side;

	vec2 lamp_normal = normalize(vec2(1.0, 0.49));
	float reflected_at = dot(book_point - light_position, lamp_normal) + slope * 32.0;
	float halo = soft_line(reflected_at, 83.0) * 0.11;
	float lamp = soft_line(reflected_at, 27.0) * 0.26;
	float bright_edge = soft_line(reflected_at + 17.0, 7.5) * 0.115;
	float secondary = soft_line(reflected_at - 86.0, 13.0) * 0.042;
	float glare = (halo + lamp + bright_edge + secondary) * mix(0.22, 1.0, light_weight);
	glare *= mix(0.52, 1.0, pocket);
	float crease_glint = fold_lip * (0.02 + 0.16 * soft_line(reflected_at + 13.0, 37.0) * light_weight);

	float sheet_rim = smoothstep(-1.7, -0.4, sheet_edge);
	float sheet_inner_glint = soft_line(sheet_edge + 2.4, 0.85);
	float shadow = 0.025 * (1.0 - pocket) + sheet_rim * 0.26 + outer_weld * 0.28 + weld_dot * 0.12;
	shadow = mix(shadow, pixel_shadow(shadow, pixel), smoothstep(0.03, 0.24, shadow));
	float sheen = 0.012 + sheet_inner_glint * 0.12 + inner_rim * 0.19 + opening_glint * 0.21;
	float sweep = (glare + crease_glint) * sweep_visibility;
	sheen += sweep;
	vec3 reflected = mix(FILM_COLOR, REFLECTION_COLOR, clamp(glare * sweep_visibility * 3.0, 0.0, 1.0));
	float opacity = min(shadow + sheen, 0.67);
	vec3 tint = (SEAL_COLOR * shadow + reflected * sheen) / max(shadow + sheen, 0.001);
	if (reflection_mask_only) {
		float coverage = mix(0.12, 0.82, pocket) + opening_glint * 0.10 + sheet_inner_glint * 0.22;
		COLOR = vec4(min(coverage, 1.0), 0.5 + slope * 0.40, sweep, 1.0);
	} else {
		COLOR = vec4(tint, opacity);
	}
}
