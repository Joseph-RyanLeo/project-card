shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/cel_marks.gdshaderinc"

uniform float density = 1.0; // 每个游戏像素对应的视口像素边长
uniform float flow; // 与演示时间轴同向的泡沫位移

// 直接读 Basic.Brush 的截面和弧长。浪肩宽、背面暗，泡沫从内凹处先撕开。
void fragment() {
	float side = UV.x;
	float u = UV2.x;
	float role = UV.y;
	float x = u * 14. + 3.*role - flow;
	float bend = sin(x * 1.76 + sin(x*.94)*1.8);
	float run = side + .18 * bend + .12 * sin(3.8*x + side * 2.5);
	float dry = sin(23.*run + x * 2.1) * sin(11.*side - 1.7*x);
	float comb = run + .076*dry - .14*cos(1.1*x - side);
	if (comb < -.88 || (dry > .67 && run < .25 && role > .5)) discard;
	vec3 dark = vec3(.040,.128,.341);
	vec3 mid = vec3(.038,.367,.758);
	vec3 light = vec3(.063,.73,.981);
	vec3 edge = vec3(.59,.984,1.);
	vec3 c = mix(mid,light,smoothstep(-.40,.41,comb));
	c = event_ink(c,vec4(.72*(1.-smoothstep(-.60,-.31,comb)),dark),FRAGCOORD.xy/density);
	if (comb > .51 || (comb > -.07 && dry > .63)) c = edge;
	if (role > 1.5) c = mix(light, edge, .48 + .45*bend);
	if (comb > .89 && bend > -.67) c = vec3(.962,1.,1.);
	if (role < .5) c *= vec3(.60,.76,.94);
	ALBEDO = c;
}
