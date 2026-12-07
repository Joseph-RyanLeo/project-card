shader_type canvas_item;
render_mode unshaded;

void fragment() {
	float gray = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR.rgb = vec3(gray * 0.73);
}
