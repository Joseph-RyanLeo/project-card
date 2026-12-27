shader_type canvas_item;
render_mode unshaded;

uniform float hover_amount = 0.0;
uniform bool power_button = false;
varying vec2 local_point;

void vertex() { local_point = VERTEX; }

void fragment() {
	vec3 warm = vec3(1.0, 0.81, 0.48);
	float stripe = pow(max(0.0, 1.0 - abs(local_point.x * 0.005 + local_point.y * 0.001 - 0.35 - hover_amount * 0.8)), 8.0);
	float mask = power_button ? step(length(local_point - vec2(23.0)), 22.0) : 1.0;
	COLOR.rgb += warm * hover_amount * (power_button ? 0.24 : 0.08 + stripe * 0.18) * mask;
	// 只叠原稿圆形键帽，四角透出机身既有光影，避免矩形裁片露底。
	if (power_button) COLOR.a *= step(length(floor(local_point) + vec2(0.5) - vec2(23.0)), 23.0);
}
