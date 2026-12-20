shader_type spatial;
uniform vec4 dye : source_color;
varying vec3 hide;

void vertex() {
	hide = VERTEX * 1000.0; // 皮纹固定在模型上，每格约两像素
}

void fragment() {
	vec3 cell = fract(floor(hide) * vec3(0.1031, 0.1030, 0.0973));
	cell += dot(cell, cell.yzx + 33.33);
	float grain = fract((cell.x + cell.y) * cell.z);
	ALBEDO = dye.rgb * (0.91 + 0.14 * grain);
	ROUGHNESS = 0.48 + grain * 0.26;
	SPECULAR = 0.24;
}
