shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

uniform float elapsed = 0.;

// The double strands share one set of rings wherever their ends meet.
// xy = painted contact, z = reach, w = emission phase.
const vec4 SOURCES[9] = {
	vec4(854.,529.,58.,.2), vec4(903.,535.,82.,2.8),
	vec4(1063.,561.,150.,.9), vec4(1139.,614.,166.,3.1),
	vec4(1278.,629.,116.,1.2), vec4(1360.,615.,115.,4.4),
	vec4(1425.,627.,125.,.3), vec4(1582.,575.,130.,2.4),
	vec4(1665.,594.,171.,5.1)
};

float span(float x, float a, float b, float soft) {
	return smoothstep(a-soft,a,x)*(1.-smoothstep(b,b+soft,x));
}

float pool_mask(vec3 c) {
	// Keep ochre stones, warm wood and grass out of the refraction pass.
	return smoothstep(.035,.145,min(c.g-c.r,c.b-c.r+.018));
}

// March across the plane in projected coordinates. A narrow interrupted
// catchlight sits just behind the broader, darker slope of each wave.
vec4 rings(vec2 d, float reach, float seed, float noise, float t) {
	float radius = length(d);
	float life = smoothstep(1.5,10.,radius)*(1.-smoothstep(reach*.21,reach,radius));
	float width = 26. + 2.7*cos(seed);
	float theta = TAU*(radius/width - t*(.51+.038*sin(seed)))+seed;
	theta += .38*sin(theta*.33+seed)+noise*.46;
	float curl = cos(theta);
	float crest = smoothstep(.81,.995,curl);
	float glint = (.79+.22*sin(theta*.5+seed)+.14*noise);
	return vec4(d/max(radius,1.)*sin(theta), crest*glint, curl) * life;
}

// Each part of the stair has its own lip and plunge. Curved streamlines
// follow the turn at the lip. Increasing time draws water down the face.
vec3 chute(vec2 p, vec4 run, float slope, float seed) {
	float u = clamp((p.y-run.y)/run.w,0.,1.);
	float axis = p.x-run.x-slope*(1.-pow(1.-u,3.));
	float core = span(axis,-run.z,run.z,2.2)*span(p.y,run.y,run.y+run.w,3.);
	float end = length(vec2(axis*.66,(p.y-run.y-run.w)*1.92));
	float spray = 1.-smoothstep(3.,run.z*.97,end);
	return vec3(core,spray,(core+spray)*(axis+seed));
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	vec3 src = COLOR.rgb;
	float t = elapsed;
	bool spring = p.x>302. && p.x<629. && p.y>274. && p.y<542.;
	bool pool = p.x>580. && p.x<2210. && p.y>420. && p.y<1050.;
	if (spring) {
		vec3 jet = chute(p,vec4(395.,284.,18.,19.),0.,21.)
			+chute(p,vec4(473.,369.,14.,45.),6.,54.)
			+chute(p,vec4(496.,417.,13.,38.),10.,92.)
			+chute(p,vec4(536.,468.,15.,41.),13.,124.);
		float basin = 1.-smoothstep(.91,1.09,length((p-vec2(396.,328.))/vec2(101.,28.)));
		float wet = max(pool_mask(src),smoothstep(.54,.86,min(src.b,src.g)));
		float cycle = fract(t/24.);
		float f = current(vec2(-p.y,p.x),370.,15.,24.,7.,cycle)-.5;
		vec4 ripple = rings((p-vec2(397.,321.))*vec2(1.,3.85),102.,1.7,2.*f,t*1.21);
		vec2 shift = vec2(1.23,.8)*ripple.xy + vec2(f,.24*sin(p.x*.17+t*1.9));
		vec2 q = UV+shift*TEXTURE_PIXEL_SIZE*basin*wet;
		vec3 water = textureLod(TEXTURE,q,0.).rgb;
		vec2 well = (p-vec2(404.,326.))/vec2(66.,18.);
		if (length(well)<1.2) {
			// The illustration already has two small chalk rings. Soften only
			// those ripples, preserving the rim, the runnel and the reflected drop.
			vec2 off = normalize(well+vec2(.001))*vec2(7.,2.9)*TEXTURE_PIXEL_SIZE;
			vec3 a = textureLod(TEXTURE,q+off,0.).rgb;
			vec3 b = textureLod(TEXTURE,q-off,0.).rgb;
			vec3 c = textureLod(TEXTURE,q+off*1.7,0.).rgb;
			vec3 d = textureLod(TEXTURE,q-off*1.7,0.).rgb;
			vec3 quiet = .25*(a+b+c+d);
			water=mix(water,quiet,.88*(1.-smoothstep(.77,1.2,length(well))));
		}
		water *= 1. + .055*ripple.w + .026*f;
		water = mix(water,vec3(.76,1.,.95),.28*ripple.z);
		vec3 painted = mix(src,water,basin*wet);
		float mouth = span(p.x,471.,606.,14.)*span(p.y,405.,529.,10.);
		float opacity = clamp(jet.x+jet.y,0.,1.);
		if (opacity+mouth>.001) {
			float axis = jet.z/max(.0001,jet.x+jet.y);
			vec2 stria = vec2(-p.y,axis);
			float streak = current(stria,1176.,3.35,73.,13.,cycle);
			float strand = current(stria,1430.,1.65,155.,107.,cycle);
			float foam = current(vec2(-.55*p.y-.82*p.x,.82*p.y-.55*p.x+f),678.,4.,96.,32.,cycle);
			float flow = mix(.63*streak+.37*strand,foam,jet.y)-.5;
			vec2 uv = UV+vec2(.88*f+strand*.26-.13,4.1*flow)*wet*opacity*TEXTURE_PIXEL_SIZE;
			vec3 spray = textureLod(TEXTURE,uv,0.).rgb*(.955+.68*flow);
			spray=mix(spray,vec3(.87,.98,1.),.57*smoothstep(.01,.41,flow)+.21*jet.y);
			painted = mix(painted,painted*(1.+.33*(foam-.5)),mouth*wet*pool_mask(src));
			painted = mix(painted,spray,wet*opacity);
		}
		COLOR.rgb=painted;
	} else if (pool) {
		float basin = span(p.x,633.,2144.,49.)*span(p.y,484.,940.,62.);
		float depth = smoothstep(418.,590.,p.y)*(1.-.74*smoothstep(733.,985.,p.y));
		float trunk = 1.-smoothstep(11.,28.,abs(p.x-1360.)-max(0.,614.-p.y)*.78);
		float reflection = span(p.x,1160.,1554.,137.)*smoothstep(621.,640.,p.y)
			*(1.-smoothstep(830.,910.,p.y));
		float m = basin*mix(pool_mask(src),1.,reflection);
		// Final spill over the gap between the stepping stones.
		float brook = span(p.x+.62*(p.y-567.),672.,694.,6.)*span(p.y,561.,577.,4.);
		m=max(m,brook*smoothstep(.51,.87,min(src.b,src.g)));
		m *= 1.-trunk*(1.-smoothstep(614.,619.,p.y));
		if (m>.001) {
			// Phase travels along the surface away from the luminous centre.
			// No continuous UV drift. The submerged stones only catch a little light.
			vec2 v = (p-vec2(1360.,616.))*vec2(1.,3.75);
			float r = length(v);
			float bend = textureLod(randoms,p/vec2(5300.,1880.),0.).r-.5;
			float small = textureLod(randoms,p/vec2(3160.,866.),0.).r-.5;
			float slow = .113*r - 2.12*t + 2.3*bend;
			float fine = .247*r - 3.09*t + 1.78*bend+1.8*small;
			float heave = sin(slow)+.37*sin(fine);
			vec4 impact = vec4(0.);
			float ink = 0.;
			vec2 radial = vec2(0.);
			if (p.y<688. && p.y>493. && p.x<1850. && p.x>790.) {
				float best = 1.;
				for(int i=0;i<9;i++) {
					vec4 emitter = SOURCES[i];
					vec2 d = (p-emitter.xy)*vec2(1.,3.91);
					float u = length(d)/emitter.z;
					if (u<1.) {
						impact += rings(d,emitter.z,emitter.w,bend,t);
						if (u<best) {
							best = u;
							radial = normalize(d+vec2(.0001))*vec2(4.2,1.55);
							ink = 1.-smoothstep(.41,.75,u);
						}
					}
				}
			}
			vec2 shift = impact.xy*vec2(.79,.48);
			shift += depth*vec2((.42+1.16*reflection)*heave+.43*small,
				.29*sin(fine)+.29*cos(slow));
			float spill = 0.;
			if (brook>.001) {
				spill = current(vec2(-p.y,p.x+.62*p.y),884.,2.6,107.,87.,fract(t/24.))-.5;
				shift += vec2(-1.3,2.15)*spill*brook;
			}
			vec2 q = UV+shift*m*TEXTURE_PIXEL_SIZE;
			vec3 water = textureLod(TEXTURE,q,0.).rgb;
			// Reduce the baked white arcs with the quieter colour on either side.
			// Preserve the luminous trunk and golden reflections at the contacts.
			if (ink>.01) {
				vec3 a = textureLod(TEXTURE,q+radial*TEXTURE_PIXEL_SIZE,0.).rgb;
				vec3 b = textureLod(TEXTURE,q-radial*TEXTURE_PIXEL_SIZE,0.).rgb;
				vec3 under = mix((a+b)*.5,min(a,b),.6);
				float line = smoothstep(.02,.129,water.b-under.b)*smoothstep(.05,.19,water.b-water.r);
				water = mix(water,under,.94*line*ink);
			}
			float broad = .032*heave*depth+.032*impact.w+.46*spill*brook;
			float light = .27*max(impact.z,0.)*(.87+.55*small);
			light += depth*(.013+.055*reflection)*smoothstep(.76,1.,cos(fine))*(.66+bend);
			water = mix(water*(1.+broad),vec3(.76,.982,1.),light);
			COLOR.rgb=mix(src,water,m);
		}
	}
}
