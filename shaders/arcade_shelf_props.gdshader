shader_type canvas_item;
render_mode unshaded;
varying vec4 tint;

void vertex() { tint = COLOR; }

// 书脊从原货架图集中原尺寸拆出，露出位置取同一块原稿木板。
void fragment() {
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
	vec2 source = p;
	if (p.x >= 594.0 && p.x < 1149.0 && p.y >= 66.0 && p.y < 109.0) source.y = 51.0;
	if (p.x >= 1140.0 && p.x < 1239.0 && p.y >= 66.0 && p.y < 701.0) source.x = 1135.0;
	COLOR = tint * texture(TEXTURE, (source + vec2(0.5)) * TEXTURE_PIXEL_SIZE);
}
