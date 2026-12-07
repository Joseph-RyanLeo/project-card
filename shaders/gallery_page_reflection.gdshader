shader_type canvas_item;
render_mode unshaded;

uniform sampler2D pocket_reflection : filter_nearest, repeat_disable;
uniform ivec2 page_atlas_size;
uniform vec3 lamp_direction = vec3(-0.76, -0.26, 0.88); // 灯固定在书本左上方
varying vec4 page_light;

void vertex() {
	page_light = COLOR;
}

void fragment() {
	// 同一个 CanvasItem 也画投影和书签。只有取样纸面图集时读取网格的光照数据。
	if (textureSize(TEXTURE, 0) == page_atlas_size) {
		vec4 page = texture(TEXTURE, UV);
		vec3 film = texture(pocket_reflection, UV).rgb;
		// 从卷页网格取得朝向。口袋的褶皱只在自己的位置轻微偏转反光。
		vec2 normal_xz = page_light.gb * 2.0 - vec2(1.0);
		vec3 normal = normalize(vec3(normal_xz.x + (film.g * 2.0 - 1.0) * 0.20, 0.0, normal_xz.y));
		vec3 light = normalize(lamp_direction);
		vec3 halfway = normalize(light + vec3(0.0, 0.0, 1.0));
		float alignment = max(dot(normal, halfway), 0.0);
		float specular = 0.69 * pow(alignment, 105.0) + 0.20 * pow(alignment, 26.0);
		float front_light = smoothstep(0.0, 0.18, dot(normal, light));
		float turn_weight = smoothstep(0.02, 0.13, page_light.a) * (1.0 - smoothstep(0.82, 1.0, page_light.a));
		float flat_light = film.b * (1.0 - smoothstep(0.0, 0.13, page_light.a));
		float reflection = min(0.73, flat_light + film.r * specular * front_light * turn_weight);
		COLOR = vec4(mix(page.rgb * page_light.r, vec3(1.0, 0.98, 0.92), reflection), page.a);
	}
}
