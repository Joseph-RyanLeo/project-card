shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 daylight = vec3(.31);
uniform vec3 ambient = vec3(.28);
uniform vec3 direction = vec3(0.0, 1.0, 0.0);
uniform bool lantern = false;
uniform bool frame = false;
uniform bool tomb = false;
uniform float light_power = 1.0;
varying vec3 local;
varying vec3 world_normal;

void vertex(){
	// 预留上栏和两侧按钮。只收进新做的岩壁，卡牌和原始陈设坐标保持不变。
	if (!frame) {
		VERTEX.x *= .95;
		VERTEX.z += (1.-smoothstep(-1.42,-.70,VERTEX.z))*.28;
	}
	local = VERTEX;
	world_normal = (MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment(){
	vec3 n = normalize(world_normal);
	float sun = max(0.,dot(n,normalize(direction)));
	float bevel = max(0.,dot(n,normalize(vec3(-.6,.62,-.51))));
	float height = smoothstep(.0,frame ? .22 : .5,local.y);
	float rim = pow(1.0-clamp(NORMAL.z,0.,1.),3.);
	vec3 bounce = vec3(.074,.107,.169)*bevel;
	vec3 shade = ambient*(.52+.45*bevel+.25*height)+daylight*(.24+.92*sun);
	vec3 paint = COLOR.rgb*(shade*1.45+bounce);
	paint += vec3(.10,.15,.25) * (rim*.32+bevel*.16)*height;
	if (lantern){
		vec3 core = (COLOR.g > COLOR.r) ? vec3(.14,1.,.66) : vec3(1.,.51,.105);
		paint = mix(paint,core*(.43+.67*bevel+.25*height),light_power*.83);
	}
	if (!frame) {
		float pools = length(vec2(abs(local.x),local.z)-vec2(2.04,1.14));
		paint += vec3(.62,.185,.024)*exp(-6.*pools)*light_power;
	}
	if (tomb && !frame) {
		vec2 p = vec2(abs(local.x),local.z);
		float cave = min(distance(p,vec2(2.15,-.68)),distance(p,vec2(2.94,-.68)));
		paint += vec3(.027,.49,.25)*exp(-cave*3.3)*(.35+.8*height);
	}
	ALBEDO = OUTPUT_IS_SRGB ? max(vec3(0.),1.055*pow(max(paint,vec3(0.)),vec3(1./2.4))-.055) : paint;
}
