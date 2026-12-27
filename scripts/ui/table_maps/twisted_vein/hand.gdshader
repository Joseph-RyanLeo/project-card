shader_type spatial;
render_mode cull_disabled;

// 共用桌面时钟。每只手的实例数据依次记录抽屉编号、起舞相位、左右手和摆幅。
uniform vec4 drawers = vec4(0.0);
uniform float seconds = 0.0;
uniform float glow = 0.0;
varying float vein;
varying float height;

mat2 turn(float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

void vertex() {
	int slot = int(INSTANCE_CUSTOM.x + 0.5);
	float loose = 1.0 - smoothstep(0.0, 0.62, drawers[slot]);
	float phase = INSTANCE_CUSTOM.y;
	float t = seconds * (1.43 + 0.12 * sin(phase)) + phase;
	float wave = sin(t) + 0.32 * sin(2.17 * t + 1.8);
	float amplitude = loose * INSTANCE_CUSTOM.w;
	// 模型的局部 -Z 指向指尖。按指节、掌根、前臂顺序绕各自关节旋转。
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float reach = -p.z;
	float finger = UV.x;
	if (finger > 0.0) {
		float grip = sin(t * 1.79 - finger * 0.81);
		float curl = (0.28 + 0.79 * grip) * amplitude;
		float hinge = UV.y;
		if (reach > hinge) {
			p.z += hinge;
			p.yz = turn(-curl) * p.yz;
			n.yz = turn(-curl) * n.yz;
			p.z -= hinge;
		}
		float spread = (finger - 2.5) * (0.065 * sin(t * 1.7) + 0.038) * amplitude;
		p.z += 0.64;
		p.xz = turn(spread) * p.xz;
		n.xz = turn(spread) * n.xz;
		p.z -= 0.64;
	}
	float lift = (0.88 + 0.18 * sin(t * 1.31)) * amplitude;
	if (reach > 0.415) {
		p.z += 0.415;
		float wrist = -lift * 0.63 + 0.28 * sin(t + 1.4) * amplitude;
		p.yz = turn(wrist) * p.yz;
		n.yz = turn(wrist) * n.yz;
		p.xz = turn(0.19 * wave * amplitude + 0.18 * (1.0 - loose)) * p.xz;
		n.xz = turn(0.19 * wave * amplitude + 0.18 * (1.0 - loose)) * n.xz;
		p.z -= 0.415;
	}
	// 抽屉推到手背前腕部先卸力，最后一段手指停在岩面上。手和投影共用此姿态。
	p.x *= INSTANCE_CUSTOM.z;
	n.yz *= INSTANCE_CUSTOM.z; // 双面材质会翻转背面法线，镜像手在这里一并补偿
	float roll = (0.18 + 0.38 * sin(t * 0.94)) * amplitude;
	p.xy = turn(roll) * p.xy;
	n.xy = turn(roll) * n.xy;
	p.yz = turn(lift) * p.yz;
	n.yz = turn(lift) * n.yz;
	float sweep = 0.20 * wave * amplitude;
	// 朝各自槽底旋落，避免压倒时指尖仍然直指上方，根部始终留在裂缝里。
	float fall = slot < 2 ? 0.55 : -0.54;
	sweep += fall * (1.0 - loose);
	p.xz = turn(sweep) * p.xz;
	n.xz = turn(sweep) * n.xz;
	p.y += 0.067 - 0.04 * loose;
	p.y = max(0.009, p.y);
	VERTEX = p;
	NORMAL = n;
	height = p.y;
	vein = 1.0 - COLOR.a;
}

void fragment() {
	vec3 bone = COLOR.rgb;
	float bounce = 1.0 - smoothstep(0.0, 0.51, height);
	ALBEDO = bone * (1.0 - 0.34 * bounce);
	ROUGHNESS = mix(0.83, 0.33, vein);
	SPECULAR = 0.28;
	EMISSION = glow * (vein * vec3(0.06, 0.81, 1.0)
		+ bone * (vec3(0.24, 0.40, 0.53) + bounce * vec3(0.0, 0.22, 0.34)));
}
