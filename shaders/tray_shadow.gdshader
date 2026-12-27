shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/tray_shadow.gdshaderinc"
#include "res://shaders/table_map_surface.gdshaderinc"

uniform vec4 wood : source_color;
varying vec2 surface_position;

void vertex() {
	tray_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	surface_position = VERTEX.xz;
}

// 石台中间只保留大块色差。曲线复用两侧码头、石门与火盆的桌面落点。
vec3 valley(vec2 p){
	float shelves = sin(p.x*3.8 + .42*sin(p.y*6.5))*.055+sin(p.y*2.8+p.x*1.9)*.055;
	float edge = smoothstep(.72,1.29,abs(p.y+shelves*.75))*smoothstep(.35,1.7,abs(p.x));
	float shore = smoothstep(3.20,4.25,abs(p.x)+shelves);
	float bank = max(shore,edge);
	float key = .78+.19*sin(p.x*.9+1.4)+.075*cos(p.y*4.+p.x*1.6);
	float dust = table_grain(floor(p*68.0))*.025;
	vec3 bed;
	if (map_kind==1) {
		// 薄薄的岩层平面，以矿棚和提灯为受光中心，夜间保留低照度靛蓝。
		float bedrock = sin(p.y*9.0+p.x*3.0+sin(p.x*2.1)*1.6);
		vec3 slate = mix(vec3(.20,.26,.44),vec3(.35,.39,.58),smoothstep(-.8,.7,bedrock)*.36);
		bed = slate*(key+.12+floor(shelves*15.)*.025);
		float glow = exp(-1.4*length((abs(p)-vec2(2.39,.74))*vec2(1.,1.32)));
		bed = mix(bed,vec3(.87,.56,.44),glow*.82);
	} else if (map_kind==2) {
		// 冥水自两侧石门流向墓前，靠岸有暗色石阶和反射的青光。
		float d = abs(p.y-.23-.45*sin(p.x*1.18)-shelves);
		float trim = smoothstep(.26,.32,d);
		vec2 tile = p*vec2(1.65,2.4);
		tile.x += .5*mod(floor(tile.y),2.);
		vec2 joint = abs(fract(tile)-.5);
		float grout = smoothstep(.474,.5,max(joint.x,joint.y));
		vec3 stone = vec3(.21,.34,.37)*(1.-.24*grout+.15*table_grain(floor(tile)));
		vec3 tide = mix(vec3(.035,.19,.22),vec3(.08,.57,.51),smoothstep(.11,.27,d));
		float ripple = smoothstep(.87,.97,sin(82.*d+sin(p.x*11.)))*(1.-smoothstep(.0,.24,abs(d-.15)));
		tide += vec3(.08,.16,.12)*ripple;
		bed = mix(tide,stone,trim)*(1.-.22*exp(-25.*abs(d-.35)));
		float halo=exp(-1.7*distance(p,vec2(-2.26,-.64)))+exp(-1.9*distance(p,vec2(3.08,-.64)));
		bed += vec3(.12,.65,.40)*halo;
	} else {
		float path = 1.-smoothstep(.15,.89,abs(p.y+.39*sin(1.6*p.x)+shelves));
		bed = mix(vec3(.54,.27,.16),vec3(.84,.52,.28),path*.68)*(key+.06);
		bed += vec3(.11,.03,.01)*smoothstep(.56,.69,cos((p.x+p.y+shelves)*6.3))*.31;
	}
	return bed * (.99+dust-.66*bank);
}

void fragment() {
	ALBEDO = map_kind == 0 ? map_surface(wood.rgb, surface_position, false) : valley(surface_position);
}
