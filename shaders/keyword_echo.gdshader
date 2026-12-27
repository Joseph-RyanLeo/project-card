shader_type canvas_item;
render_mode unshaded;
uniform sampler2D icon : filter_linear, repeat_disable;
uniform vec2 icon_size = vec2(25.0);
uniform float phase = 0.0;
float mask_at(vec2 p) {
	vec2 uv = p/icon_size+0.5;
	if (min(uv.x,uv.y)<0.0 || max(uv.x,uv.y)>1.0) { return 0.0; }
	return texture(icon,uv).a;
}
float spread(vec2 p,float r) {
	float m=mask_at(p);
	for(int i=0;i<12;i++) {
		float a=float(i)*0.5235988;
		m=max(m,mask_at(p+vec2(cos(a),sin(a))*r));
	}
	return m;
}
void fragment() {
	float u=phase;
	float open=1.0-pow(1.0-u,4.0);
	vec2 q=(UV-0.5)*92.0;
	// 上缘先离壳，下缘稍后松开；连续变形而非刚性放大。
	q.y+=10.0*open+7.0*u;
	q.x-=2.5*sin(q.y*0.12+u*4.0)*open;
	q/=vec2(1.0+0.69*open,1.0+0.48*open);
	float a=mask_at(q);
	float rim=1.0-smoothstep(0.12,0.8,a);
	float strength=smoothstep(0.0,0.09,u)*(1.0-smoothstep(0.55,0.98,u));
	float peel=smoothstep(0.35,0.91,u);
	// 两条不平行的裂缝错拍打开，旧灵体从薄颈断开。
	float cut1=1.0-smoothstep(0.4,1.0,abs(q.y+q.x*0.42-2.5)/(0.08+4.2*peel));
	float cut2=1.0-smoothstep(0.4,1.0,abs(q.y-q.x*0.7+6.0)/(0.08+3.5*smoothstep(0.52,0.97,u)));
	float keep=(1.0-cut1*smoothstep(0.34,0.52,u))*(1.0-cut2*smoothstep(0.52,0.69,u));
	float outer=spread(q,2.5)*rim;
	float body=spread(q,1.65)*rim;
	float edge=spread(q,0.85)*rim;
	float core=spread(q,0.35)*rim*(1.0-smoothstep(0.24,0.54,u));
	vec3 col=vec3(0.16,0.16,0.36);
	col=mix(col,vec3(0.24,0.48,0.68),body);
	col=mix(col,vec3(0.51,0.92,0.88),edge);
	col=mix(col,vec3(0.96,1.0,0.86),core);
	float glow=spread(q,4.2)*rim*0.09;
	COLOR=vec4(col,(outer+glow)*strength*keep);
}
