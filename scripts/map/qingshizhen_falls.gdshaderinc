// Local coordinates of each cascade. The lower lips in the painting dissolve into the valley mist.
float cliff_x(int id, float y) {
	if (id == 0) return 74.5 - .085*(y-52.) + 10.5*exp(-max(y-40.,0.)*.121);
	if (id == 1) return 88.8 - .083*(y-47.) + 5.3*exp(-max(y-35.,0.)*.15);
	if (id == 2) return 75.5 - .136*(y-111.) + 5.*exp(-max(y-109.,0.)*.21);
	return 76.8 - .031*(y-55.) + 9.1*exp(-max(y-43.,0.)*.16);
}

vec3 cliff_water(vec2 p, vec3 ink, int id, float t) {
	float start = id == 0 ? 39. : (id == 1 ? 34. : (id == 2 ? 108. : 43.));
	float end = id == 0 ? 135. : (id == 1 ? 114. : (id == 2 ? 147. : 131.));
	float h = (p.y-start)/(end-start);
	float hw = 10.;
	if (id==0) hw = mix(6.3,10.9,smoothstep(0.,.78,h));
	if (id==1) hw = mix(12.7,17.1,smoothstep(0.,.68,h));
	if (id==2) hw = mix(14.7,21.7,smoothstep(0.,.47,h));
	if (id==3) hw = mix(8.7,12.4,smoothstep(0.,.66,h))*(1.-.8*smoothstep(.65,1.03,h));
	float x = p.x-cliff_x(id,p.y);
	float zone = (1.-smoothstep(hw-2.,hw+1.6,abs(x))) * smoothstep(-.01,.067,h)
		* (1. - smoothstep(id==1?.88:.73,1.,h));
	// Keep trees, the rock sill, and the two foreground ridges dry.
	float wet = smoothstep(.05,.28,ink.b-ink.r+.20*ink.g)*smoothstep(.49,.84,ink.b);
	zone *= wet;
	if (zone<.001) return ink;
	float seed=31.*float(id);
	float speed = id==0 ? 856. : (id==1 ? 1040. : (id==2 ? 884. : 810.));
	// Shorter spacing at the top lets each strand accelerate as it descends.
	float travel = -(p.y-start)*(1.37-.34*h);
	vec2 q=vec2(travel, x*11./hw + seed);
	float swell=current(q,speed*.91,5.2,39.,35.,t)-.5;
	q.y+=.61*swell;
	float jet=current(q,speed,2.09,78.,11.,t)-.5;
	float line=current(q,speed*1.2,.93,127.,148.,t)-.5;
	float tail=current(q,speed*1.13,1.28,84.,202.,t);
	float rush=.38*swell+.43*jet+.27*line;
	float beads=smoothstep(.65,.91,tail+.25*jet+.20*swell);
	float rim=smoothstep(.42,.92,abs(x)/hw);
	vec3 body=ink*(.95+.54*rush+.13*line);
	body+=vec3(-.05,.012,.055)*(.5-rush);
	float bright=.66*smoothstep(-.06,.33,rush)+beads*(.53+.26*rim);
	body=mix(body,vec3(.98,1.,1.),clamp(bright,0.,1.));
	// A short fan of whitewater spreads across the center ledge.
	float lip=(id==1 ? smoothstep(.73,.96,h) : (id==2 ? 1.-smoothstep(.01,.38,h) : 0.));
	float fizz=current(vec2(travel+abs(x)*.57,q.y),490.,2.45,98.,40.,t);
	body=mix(body,vec3(.97,.99,1.),lip*smoothstep(.28,.85,fizz)*.8);
	return mix(ink,body,zone*(id==3?.83:.94));
}

vec3 cliff_waterfalls(vec3 ink, vec2 source, float cycle) {
	// Each fall has its own lip and width in the new painting.
	if (source.x>460. && source.x<505. && source.y>311. && source.y<403.) {
		return cliff_water((source-vec2(416.8,281.))/.88,ink,0,cycle);
	}
	if (source.x>890. && source.x<967. && source.y>24. && source.y<134.) {
		vec2 p=(source-vec2(842.,0.))/vec2(1.02,.88);
		return cliff_water(p,cliff_water(p,ink,1,cycle),2,cycle);
	}
	if (source.x>1276. && source.x<1324. && source.y>33. && source.y<122.) {
		return cliff_water((source-vec2(1232.,0.))/.88,ink,3,cycle);
	}
	return ink;
}
