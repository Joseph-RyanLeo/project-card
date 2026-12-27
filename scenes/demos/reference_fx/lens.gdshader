shader_type canvas_item;
render_mode unshaded;

uniform sampler2D scene : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 center;
uniform float pulse; // 仅在撞击短拍推动镜头边缘
uniform float shock; // 从白浪命中起算的秒数

vec3 halo(vec2 uv, float lod) {
	vec3 c = textureLod(scene, uv, lod).rgb;
	return c * smoothstep(.33, .80, max(c.r,max(c.g,c.b)));
}

void fragment() {
	vec2 d = SCREEN_UV - center;
	vec2 p = d * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float r = length(p);
	float rim = exp(-32.0*abs(r - (.08 + 2.6*shock))) * step(0., shock) * (1.0-smoothstep(.06,.31,shock));
	vec2 uv = SCREEN_UV - d * (.057*rim + .009*pulse*sin(52.*r));
	vec2 split = d * (.009 * pulse * smoothstep(.17,.69,r) + .007 * rim);
	vec3 col = vec3(textureLod(scene,uv+split,0.).r, textureLod(scene,uv,0.).g, textureLod(scene,uv-split,0.).b);
	float density = log2(1.0 / (720.0 * SCREEN_PIXEL_SIZE.y));
	vec3 glow = .13*halo(uv,2.0+density) + .23*halo(uv,3.7+density) + .31*halo(uv,5.4+density);
	col += glow * (1.0 - col * .87);
	col *= 1.0 - .58*smoothstep(.49,1.05,r);
	COLOR = vec4(col,1.0);
}
