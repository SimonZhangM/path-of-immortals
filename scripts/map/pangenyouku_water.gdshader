shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"
// Packed source-pixel regions: NW spring, entrance curtain and SE pool.
// R = pool, G = falling sheet, B = foam. Read as linear data.
uniform sampler2D field : filter_linear, repeat_disable;
uniform float elapsed = 0.0;

vec2 crest(vec2 delta, float reach, float beat, float bend) {
	float r = length(delta * vec2(1.0, 2.35));
	float envelope = smoothstep(2.0, 13.0, r) * (1.0 - smoothstep(reach * 0.32, reach, r));
	float y = cos(TAU * (r / 21.0 - beat) + bend);
	return vec2(y, smoothstep(.68, 1., y)) * envelope;
}

// Project each impact onto the horizontal water plane. x/y are the
// refraction vector, z is the lit crest and w is the slope facing the cave.
vec4 impact(vec2 delta, float reach, float beats, float spacing, float seed, float uneven, float cycle) {
	vec2 radial = delta * vec2(1.,2.20);
	float radius = length(radial);
	vec2 axis = radial / max(radius,1.);
	float fade = smoothstep(1.,9.,radius) * (1. - smoothstep(reach*.21,reach,radius));
	fade *= inversesqrt(1. + radius*.012);
	// The wavelets fan out from the lip, then spread a little farther apart.
	float travel = radius / spacing * (1. - .105*min(1.,radius/reach));
	float wave_phase = TAU*(cycle - travel/beats);
	float pulse = beats*wave_phase + seed + .47*sin(3.*wave_phase+seed) + .39*uneven;
	float group = .76 + .20*cos(wave_phase*4.+seed) + .12*cos(wave_phase*7.);
	float slope = sin(pulse) + .24*sin(2.*pulse+.43);
	float lit = smoothstep(.57,1.,cos(pulse-.45)) * (.75+.22*uneven);
	return vec4(axis*vec2(.72,1.)*slope,lit,cos(pulse)) * group * fade;
}

void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	bool entry = pixel.x < 260.0 && pixel.y > 1290.0;
	bool east = pixel.x > 1800.0;
	vec2 p = pixel - (entry ? vec2(0.,1250.) : (east ? vec2(1800.,1000.) : vec2(240.,0.)));
	vec2 packed_uv = p + (entry ? vec2(440.,-40.) : (east ? vec2(0.,500.) : vec2(0.)));
	bool region = entry ? (p.y<290.) : (east ? (p.y>165. && p.y<510. && p.x<590.) :
	    (p.x>85. && p.x<635. && p.y<490. && (p.x<449. || p.y>255.)));
	if (region) {
		vec2 texel = 1. / vec2(textureSize(field,0));
		vec2 st = packed_uv * texel;
		vec3 mask = textureLod(field,st,0.).rgb;
		if (mask.r + mask.g + mask.b > .005) {
			vec3 aa = vec3(0.);
			for (int i = 0; i < 4; i++) {
				vec2 off = vec2((i%2)==0 ? -1. : 1., i<2 ? -1. : 1.);
				aa += textureLod(field, st + off * texel * 1.55, 0.).rgb;
			}
			mask = .49 * mask + .1275 * aa;
			float cycle = fract(elapsed / (entry ? PERIOD : 2.0 * PERIOD));
			vec3 ink = COLOR.rgb;
			float opacity = min(1.,mask.r + mask.g + mask.b);
			float foam = mask.b;
			float fall = mask.g;
			float cool = smoothstep(-.043,.068,ink.b-ink.r);
			float wet = max(smoothstep(.54,.91,min(ink.g,ink.b)),cool);
			if (!east && !entry && p.y<240.) {wet=max(wet,mask.r);}
			opacity *= wet;
			// Only the entrance carries a current across the surface.
			// In the two pools these samples perturb jets and impact rings only.
			vec2 dir = entry ? vec2(.52,.85) : (east ? vec2(-.64,.77) : vec2(.32,.947));
			vec2 origin = east ? vec2(334.,299.) : vec2(380.,292.);
			vec2 pool = p - origin;
			vec2 u = vec2(-dot(dir,pool),dot(vec2(-dir.y,dir.x),pool));
			float swell = current(u,276.,13.,11.,4.,cycle)-.5;
			vec2 r = vec2(-p.y,p.x+4.*swell);
			float ripple = current(r,252.,18.,36.,67.,cycle)-.5;

			vec2 offset;
			float gain;
			float shine;
			if (entry) {
				vec2 ring = crest(p-vec2(134.,227.),74.,14.*cycle,ripple*2.);
				float light = current(r+vec2(1.8*swell,1.),312.,9.,65.,151.,cycle);
				offset = vec2(2.17*swell + .70*ripple, 1.32*ripple + .96*ring.x + 1.5*(light-.5));
				shine = .16*ring.y + .22*smoothstep(.70,.97,light+.41*ripple+.26*swell);
				gain = 1. + .18*ripple + .12*swell + .075*ring.x;
			} else {
				vec2 uv = p / vec2(24.,10.);
				float uneven = 2.*textureLod(randoms, uv/256., 0.).r-1.;
				vec4 waves;
				if (east && p.y<263.) {
					waves = impact(p-vec2(381.,232.),154.,11.,28.,.4,uneven,cycle);
				} else if (east) {
					waves = impact(pool,362.,10.,34.,1.2,uneven,cycle)
					      + .47*impact(p-vec2(371.,311.),230.,9.,32.,3.7,uneven,cycle);
				} else if (p.y<207.) {
					waves = impact(p-vec2(266.,162.),89.,13.,20.,1.6,uneven,cycle);
				} else if (p.y<249.) {
					waves = impact(p-vec2(307.,223.),160.,11.,26.,.8,uneven,cycle);
				} else {
					waves = impact(pool,335.,10.,34.,.6,uneven,cycle)
					      + .66*impact(p-vec2(287.,283.),258.,9.,30.,4.,uneven,cycle);
				}
				// A weak residual tremor between crests, with no lateral drift.
				float slow = sin(TAU*cycle*4. + 3.14*uneven + p.y*.16);
				float breath = cos(TAU*cycle*5. - 2.4*uneven + p.x*.065);
				float calm = smoothstep(.08,.40,ink.g);
				offset = 1.05*waves.xy + vec2(.13*breath,.16*slow)*calm;
				gain = 1. + .055*waves.w + .009*slow*calm;
				float glimmer = textureLod(randoms, (p/vec2(12.,4.5)+.4*waves.xy)/256., 0.).r;
				shine = waves.z*(.080+.12*glimmer) + .025*max(0.,slow)*smoothstep(.44,.74,ink.g);
			}
			if (fall+foam>.001) {
				float axis = p.x;
				if (east) {axis += p.y*(p.y<245. ? .51 : .43);}
				else if (!entry && p.y<164.) {axis-=.00144*(p.y-108.)*(p.y-108.);}
				else if (!entry && p.y<232.) {axis -= (p.y-196.)*.27;}
				float speed = entry ? 1872. : (east ? 936. : 1212.);
				vec2 stream=vec2(-p.y,axis);
				float jet = current(stream,speed,3.1,58.,44.,cycle);
				float filament = current(stream,speed*1.12,1.45,114.,121.,cycle);
				float surge = .61*jet+.39*filament-.5;
				float froth = current(vec2(-p.y,p.x+2.*swell),546.,4.2,85.,51.,cycle)-.5;
				float flow = mix(surge,froth,foam);
				float m = clamp(fall+foam,0.,1.);
				offset = mix(offset,vec2(.93*ripple,5.6*flow),m);
				gain = mix(gain, .96+.62*flow, m);
				shine = mix(shine,.76*smoothstep(.025,.38,flow)+.19*foam,m);
			}
			vec3 paint = textureLod(TEXTURE, UV+offset*opacity*TEXTURE_PIXEL_SIZE,0.).rgb;
			vec3 water = mix(paint*gain,vec3(.88,.985,1.),shine);
			COLOR.rgb = mix(ink,water,opacity);
		}
	}
}
