shader_type canvas_item;
render_mode unshaded;
uniform float progress;
uniform float seconds;
uniform bool animated = true;
uniform vec2 endpoints;
uniform float axis;

float glow(float distance, float radius) {
	float d = distance/radius;
	return 1.0/(1.0+d*d);
}

void fragment(){
	vec4 original = texture(TEXTURE,UV);
	vec2 p = UV/TEXTURE_PIXEL_SIZE;
	float x = p.x;
	float y = p.y-axis;
	float edge = mix(endpoints.x,endpoints.y,progress);
	float d = min(x-endpoints.x,endpoints.y-x);
	// Leave the original gold rim, including the two tapered ends, uncovered.
	float h = min(37.,min(1.38*d, 28.+.39*(d-22.)));
	float front = edge-x-.008*y*y+(progress>=.99999?12.:0.);
	float mask = smoothstep(-.7,1.1,min(h-abs(y),front))*step(.00001,progress);
	vec3 ink = mix(vec3(.46,.19,.022),vec3(.98,.53,.09),pow(abs(y)/40.,1.4));
	ink += vec3(.47,.43,.26)*glow(abs(y)-31.,2.6);
	ink += vec3(.44,.19,.03)*glow(d,61.);
	ink += vec3(.85,.67,.31)*(glow(front,4.)+.47*glow(front,42.));
	if(animated && mask>0.0){
		float t = seconds;
		float a = x*.54;
		for(int i=0; i<5;i++){
			float k = float(i)*.867;
			float pos = (i%2==0?1.:-1.)*(5.35*sin(a*.026-1.09*t+k)+3.9*sin(a*.041-.88*t+2.7*k)+2.77*cos(.024*a+.39*t+k*4.2));
			float power = .5+.5*cos(.03*a+4.2*k-t*1.5);
			ink += vec3(1.,.73,.29)*power*power*(.36*glow(y-pos*1.85,1.18)+.09*glow(y-pos*1.85,7.));
		}
		float dust = sin(.77*x-56.*t+.2*y)*sin(.39*y+.7*cos(.15*x-8.*t));
		ink += vec3(.93,.72,.32)*(smoothstep(.95,1.,dust)+.24*pow(.5+.5*cos(.049*x-4.1*t+sin(.13*y)),3.));
	}
	COLOR = mix(original,vec4(ink,1.),mask);
}
