shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/pixel_gold_foil.gdshaderinc"
#include "res://shaders/card_projection.gdshaderinc"
#include "res://shaders/card_finish.gdshaderinc"

// 把合成后的整张卡当成一个平面做透视和扫光，避免多层节点各自变形。
uniform bool use_3d = false;
uniform float fov : hint_range(20.0, 120.0, 1.0) = 72.0;
uniform float max_tilt_degrees : hint_range(0.0, 24.0, 0.5);
uniform float inset : hint_range(0.0, 1.0, 0.01);
uniform vec2 pointer_force = vec2(0.0);
uniform vec2 flash_direction_force = vec2(0.0); // 最近一次有效鼠标方向，中心附近保持上次光带角度
uniform vec2 visual_offset = vec2(0.0); // 合成后平面的局部视觉位移，默认不偏移；不改变节点命中区域
uniform float pocket_bend_px = 0.0; // 抽插卡袋时卡面上端的弯曲量，单位为逻辑像素

uniform bool use_flash = false;
uniform bool flash_in_layers = false; // 正式闪卡由背景和卡框分别反光，外层只做整体透视
uniform bool use_fractured = false;
uniform float finish_strength = 0.75; // 整卡碎闪的反光强度
uniform float finish_density = 32.0; // 整卡晶片的密度，所有图层共用同一图案
uniform float fractured_brightness = 1.0; // 碎闪晶片高光的明度倍率
uniform float fractured_saturation = 0.55; // 碎闪晶片彩色反光相对白光的比例
uniform float fractured_hue_degrees = 0.0; // 碎闪晶片整体色相旋转角度
uniform bool use_pack_foil = false; // 包装仅对中央图案三档金色做统一烫金反光
uniform float pack_foil_strength = 0.85; // 包装烫金光带亮度，与贴纸封皮一致
uniform int flash_type : hint_range(0, 2) = 0;
uniform float stripe_spacing : hint_range(1.0, 50.0, 0.5);
uniform float stripe_width : hint_range(1.0, 20.0, 0.5);
uniform float flash_intensity : hint_range(0.0, 2.0, 0.05);
uniform float flash_offset = 0.0; // 闪纹平移相位，1为一个重复周期
uniform float flash_angle_degrees : hint_range(0.0, 360.0, 1.0) = 50.0; // 尚无有效鼠标方向时的默认光带角度

uniform vec2 card_texture_size_px = vec2(1.0);
uniform bool gamepad_light_on = false;
uniform vec2 gamepad_light_center = vec2(0.0);
uniform float gamepad_light_radius = 19.0; // 手柄检视柔光的卡面像素半径
uniform float gamepad_light_strength = 0.22; // 手柄检视柔光的最高亮度
uniform float texture_render_scale = 1.0; // 合成纹理的采样倍率，用于还原透视四边形的原生尺寸
uniform vec2 mask_origin_px = vec2(0.0);
uniform vec2 mask_size_px = vec2(1.0);

uniform bool use_normal_texture = false;
uniform sampler2D normal_texture : hint_normal, filter_linear;
uniform float normal_light_strength : hint_range(0.0, 1.0, 0.05) = 0.32;
varying vec4 item_modulate;


void vertex() {
	item_modulate = COLOR;
	if (use_3d) {
		float perspective_scale = tan(radians(fov) * 0.5);
		vec2 texture_size = 1.0 / (TEXTURE_PIXEL_SIZE * texture_render_scale);
		VERTEX += (UV - vec2(0.5)) * texture_size * perspective_scale * (1.0 - inset);
	}
	VERTEX += visual_offset;
}


void fragment() {
	vec2 sample_uv = UV;
	if (use_3d) {
		float perspective_scale = tan(radians(fov) * 0.5);
		mat3 inverse_rotation = card_inverse_rotation(pointer_force, max_tilt_degrees);
		vec3 projected = inverse_rotation * vec3(
			UV - vec2(0.5),
			0.5 / perspective_scale
		);
		float camera_distance = (0.5 / perspective_scale) + 0.5;
		projected.xy *= camera_distance * inverse_rotation[2].z;
		vec2 camera_offset = camera_distance * inverse_rotation[2].xy;
		if (projected.z <= 0.0) {
			discard;
		}
		sample_uv = projected.xy / projected.z - camera_offset + vec2(0.5);
		if (any(lessThan(sample_uv, vec2(0.0))) || any(greaterThan(sample_uv, vec2(1.0)))) {
			discard;
		}
	}

	vec2 card_pixel = sample_uv * card_texture_size_px;
	if (pocket_bend_px != 0.0) {
		card_pixel = card_pocket_sample(card_pixel, card_texture_size_px.y, pocket_bend_px);
		sample_uv = card_pixel / card_texture_size_px;
	}
	vec4 source = texture(TEXTURE, sample_uv);
	vec2 mask_uv = (card_pixel - mask_origin_px) / max(mask_size_px, vec2(1.0));
	float inside_mask = (
		step(0.0, mask_uv.x)
		* step(mask_uv.x, 1.0)
		* step(0.0, mask_uv.y)
		* step(mask_uv.y, 1.0)
	);
	vec3 output_color = source.rgb;
	if (use_pack_foil) {
		output_color = pack_gold_foil(source.rgb, sample_uv, pointer_force, pack_foil_strength);
	}
	if (use_normal_texture && inside_mask > 0.0) {
		vec4 packed_normal = texture(normal_texture, clamp(mask_uv, vec2(0.0), vec2(1.0)));
		vec3 normal_value = normalize(packed_normal.rgb * 2.0 - 1.0);
		vec3 light_direction = normalize(vec3(pointer_force.x, -pointer_force.y, 1.2));
		float normal_light = max(dot(normal_value, light_direction), 0.0);
		float light_multiplier = mix(0.82, 1.18, normal_light);
		output_color *= mix(1.0, light_multiplier, normal_light_strength * packed_normal.a);
	}

	if (use_flash && !flash_in_layers) {
		// 扫光作用于 SubViewport 已经合成并裁切好的整张卡；透明留白仍由 source.a 控制。
		output_color += card_flash_light(sample_uv, pointer_force, flash_direction_force, card_texture_size_px, flash_type, stripe_spacing, stripe_width, flash_intensity, flash_angle_degrees, flash_offset);
	}

	if (use_fractured) {
		output_color = fractured_finish(output_color, mask_uv, pointer_force, finish_strength, finish_density, fractured_brightness, fractured_saturation, fractured_hue_degrees);
	}
	if (gamepad_light_on) {
		float light = 1.0 - smoothstep(1.0, gamepad_light_radius, distance(card_pixel, gamepad_light_center));
		output_color = mix(output_color, vec3(1.0, 0.94, 0.79), light * gamepad_light_strength);
	}
	COLOR = vec4(output_color, source.a) * item_modulate;
}
