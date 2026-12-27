shader_type spatial;
render_mode unshaded, cull_disabled;

// 地面近似一块刻了星盘的板岩。所有刻线在世界坐标，转动机位时仍留在地上。
uniform vec4 wave; // 刃半径、刃亮度、水面半径、水面亮度
uniform vec3 moment; // 秒数、冲击、蓄力
uniform vec3 stones[10]; // 靶石脚下的接触暗部和反光
uniform vec3 embers[3]; // 火种轨迹投影
uniform vec3 strikes[2]; // xz 为落点，y 为地面余温
varying vec2 ground;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 a = floor(p);
	vec2 b = fract(p);
	b = b * b * (3.0 - 2.0 * b);
	return mix(mix(hash(a), hash(a+vec2(1.,0.)), b.x),
		mix(hash(a+vec2(0.,1.)),hash(a+1.),b.x),b.y);
}

float line(float d, float w) {
	return 1.0 - smoothstep(w, w + .012, abs(d));
}

void vertex() {
	ground = VERTEX.xz;
}

void fragment() {
	vec2 p = ground;
	float r = length(p);
	float a = atan(p.y, p.x);
	float time = moment.x;
	float rock = .53 * noise(p * 2.3) + .27 * noise(p * 7.) + .20 * noise(p * 24.);
	float grain = hash(floor(p * 93.0));
	float sector = (a / TAU + .5) * 24.0;
	float tile = (r - .91 + .048 * (rock - .5)) / .99;
	float slice = sector + floor(tile) * .5 + .009 * (grain - .5);
	float seam = min(abs(fract(tile+.5) - .5), abs(fract(slice+.5) - .5) * r * .26);
	float shade = hash(vec2(floor(tile),floor(slice)));
	vec3 stone = mix(vec3(.038,.058,.108),vec3(.116,.174,.241), rock + shade * .28);
	stone *= .74 + grain * .18 + rock * .34;
	stone *= .42 + .58 * smoothstep(.005,.027,seam);
	stone += vec3(.038,.050,.062) * line(seam - .032,.002) * smoothstep(.42,.63,rock);
	float border = min(abs(r-.87), min(abs(r-3.86), abs(r-4.93)));
	float tick = abs(fract(sector*4.0+.5)-.5);
	float etch = line(border,.008) + line(border-.064,.002) * .57;
	etch += line(tick,.022) * line(r - 4.5, .055 + .096 * step(.8,cos(a*24.)));
	// 在两道铜圈之间交错镶嵌菱形与列星。
	vec2 q = vec2((fract(sector*.5+.5)-.5) * 2.25, r - 4.49);
	float diamond = abs(q.x) * 1.52 + abs(q.y);
	etch += line(diamond-.28,.006) + line(diamond,.11) + line(r-4.49,.005)*smoothstep(.28,.33,diamond);
	etch += line(abs(fract(sector*.5+.5)-.5) * r, .001) * line(r-2.01,.92) * .48;
	float brass = clamp(etch * smoothstep(.19,.74,rock + .18*grain),0.,1.);
	stone = mix(stone, vec3(.50,.35,.18), brass * .70);
	stone *= .43 + .57 * smoothstep(.40,.94,r);
	stone *= 1.0 - smoothstep(4.97,6.17,r);
	vec3 abyss = mix(vec3(.018,.020,.056),vec3(.073,.076,.171),smoothstep(.26,.88,rock));
	stone += abyss * smoothstep(4.87,6.13,r);
	// 断续的外环和星屑退在场外，刻线最亮处留在靶石以内。
	float arc = line(r-5.72,.002) + line(r-6.24,.0015) + line(r-7.6,.005);
	float halo = smoothstep(.33,.75,rock)*smoothstep(.04,.38,abs(fract(sector*.188)-.5));
	stone += vec3(.20,.30,.49) * arc * halo;
	stone += vec3(.85,.75,.53) * step(.9992,grain) * smoothstep(5.1,6.,r);
	stone += vec3(.085,.15,.22) * line(r-5.05,.018) * smoothstep(.38,.57,rock);
	for (int i=0; i<10; i++){
		vec2 delta = p - stones[i].xz;
		stone *= .38 + .62*smoothstep(.24,.60,length(delta-vec2(.055,-.085)));
		stone += vec3(.100,.015,.045)*exp(-3.*dot(delta,delta));
		stone += vec3(.39,.12,.07)*line(length(delta)-.425,.006);
	}
	float crest = r - wave.x + .063 * (rock - .5);
	stone += wave.y * vec3(.06,.52,.40) * (exp(-abs(crest)*3.1) + .17*line(r-1.36, .44));
	float tide = r - wave.z;
	float swirl = noise(vec2(2.6*r + .5*rock, 1.55*sin(a*3. + r * 1.27 + time*5.)));
	float foam = tide + .26 * (swirl - .5);
	float pool = (1.0 - smoothstep(-.15,.32,foam)) * smoothstep(.28,.96,r);
	stone += vec3(.010,.19,.46) * wave.w * (pool * (.34 + .64*swirl) + .85*exp(-abs(foam)*3.1));
	stone += vec3(.14,.54,.80) * wave.w * pool * smoothstep(.62,.83,swirl) * smoothstep(.39,.55,rock);
	stone += vec3(.05,.15,.25) * moment.z * line(r-3.88, .025);
	stone += vec3(.23,.41,.58) * moment.y * exp(-.12*r*r);
	for (int i=0; i<3; i++) {
		vec2 offset = p - embers[i].xz;
		stone += vec3(.59,.14,.022) * exp(-3.4 * dot(offset,offset)) * (1.0 - .65*wave.w);
	}
	for (int i=0; i<2; i++) {
		float d = distance(p,strikes[i].xz);
		stone += vec3(.96,.46,.09) * strikes[i].y * exp(-.84 * d*d) * (.80 + rock);
	}
	ALBEDO = stone;
}
