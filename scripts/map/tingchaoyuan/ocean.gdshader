shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

// Atlas R is water mobility, G signed beach distance, B solid clearance.
// The two coves occupy only the corner and the bottom strip of the layout.
uniform sampler2D coast : filter_linear_mipmap, repeat_disable;
uniform float phase = 0.0;
const vec2 ATLAS = vec2(2412.0,930.0);
const vec2 SQUASH = vec2(1.0, 1.0/1.80);

vec3 shore_data(vec2 p, bool north) {
	vec2 edge = north ? vec2(872.,492.) : vec2(2412.,438.);
	vec2 pos = clamp(p, vec2(.5), edge - .5);
	if (!north) pos.y += 492.;
	return textureLod(coast, pos/ATLAS, 0.0).rgb;
}

// Derive smooth directions from a coarser level, retaining full resolution
// in the contact mask. Never interpolate between the two atlas regions.
vec2 contour(vec2 p, bool north) {
	vec2 edge = north ? vec2(872.,492.) : vec2(2412.,438.);
	vec2 pos = clamp(p, vec2(4.), edge - 4.);
	if (!north) pos.y += 492.;
	return textureLod(coast, pos/ATLAS, 2.).gb;
}

void fragment(){
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	bool north = px.y < 492. && px.x >= 2040.;
	if (north || (px.y >= 1200. && px.x >= 500.)) {
		vec2 q = px - (north ? vec2(2040.,0.) : vec2(500.,1200.));
		vec3 data = shore_data(q,north);
		if (data.r > 0.) {
			vec2 surface = px/SQUASH;
			vec2 sea = north ? vec2(.32,-.94742) : vec2(.41,.91208);
			vec2 across = vec2(sea.y,-sea.x);
			vec2 p = vec2(dot(surface,sea),dot(surface,across));
			float t = TAU * phase;
			float shore = data.g * 192. - 48.;
			float solid = data.b * 110.;
			float water = smoothstep(-13.,9.,shore);
			float beach = 1. - smoothstep(26.,107.,shore);
			float reef = (1. - smoothstep(13.,82.,solid)) * smoothstep(4.,42.,shore);
			float open = smoothstep(24.,129.,shore)*smoothstep(13.,106.,solid);
			// Two chains of green rocks are just under the surface. Refract
			// the water over them lightly without moving their silhouettes.
			float pool = 0.;
			if (!north && q.x < 700.) {
				pool = 1. - smoothstep(.66,1.42,min(length((q-vec2(270.,398.))/vec2(77.,35.)),
						length((q-vec2(545.,304.))/vec2(80.,28.))));
				open *= 1.-pool;
			}

			// Broad wind bands followed by two finer trains of travelling ripples.
			float wind = current(p,635.,173.,5.,12.,phase)-.5;
			float swell = TAU * (p.x/150. + 4.*phase) + 1.5*wind + .47*sin(.017*p.y+t);
			float slant = TAU * ((p.x*.68-p.y*.57)/109. + 3.*phase) + wind;
			p.x += wind*13. + 3.2*sin(slant) + 1.9*sin(.077*p.y + 2.*t);
			float roll = current(p,536.,63.,13.,62.,phase)-.5;
			float chop = current(p,418.,21.,28.,141.,phase)-.5;
			float fine = current(p,351.,8.4,61.,173.,phase)-.5;
			float height = sin(swell) + .4*sin(slant) + .87*roll;
			float ripple = .44*roll + .35*chop + .21*fine;
			vec2 offset = SQUASH*(sea*(3.3*cos(swell) + 1.7*cos(slant) + 5.*roll + 2.*fine)
				+ across*(1.7*cos(slant)+3.4*chop)) * water * smoothstep(0.,24.,solid);

			float foam = 0.;
			float front = shore;
			float wet = 0.;
			if (beach>0. || reef>0.) {
				// Sample equal lengths in world space on both axes. At a point
				// between two stacks the normals cancel, leaving a quiet eddy.
				vec2 dx = vec2(21.,0.);
				vec2 dy = vec2(0.,21./1.8);
				vec2 gx = contour(q+dx,north) - contour(q-dx,north);
				vec2 gy = contour(q+dy,north) - contour(q-dy,north);
				vec2 normal = vec2(gx.x,gy.x)*192.;
				vec2 radial = vec2(gx.y,gy.y)*110.;
				normal /= max(41.,length(normal));
				radial /= max(40.,length(radial));

				// On sand the leading edge runs up faster than the water recedes.
				// As it draws back it leaves a wet crescent, then fading foam.
				float lane = dot(surface,across);
				float delay = lane*.0084 + .47*sin(.017*lane+t) + .51*wind;
				float tide = t * 3. + delay;
				float push = 12.6*sin(tide) + 2.1*sin(2.*tide) + 1.9*sin(2.*t+.03*lane);
				float wash = smoothstep(-38.,-7.,shore)*beach*smoothstep(.5,44.,solid);
				push *= wash * (1.-.30*abs(normal.x));
				offset += SQUASH * normal * push;
				front += push + 5.*chop + 2.1*fine;
				wet = wash*(1.-smoothstep(-5.,1.,front)) * smoothstep(-22.,-6.,shore);
				float lace = (1.-smoothstep(.55,3.4,abs(front-2.))) * (.39+.48*chop);
				float fold = abs(fract((shore + 13.*wind + 7.*chop)/78. + 3.*phase + delay/TAU)-.5);
				float broken = (1.-smoothstep(.009,.061,fold))*smoothstep(-.08,.31,ripple);
				foam = wash*(lace + .52*broken*smoothstep(9.,31.,shore));

				// Reflected short waves expand around each rock. Preserve the
				// base painting at the exact contact edge, including the rim light.
				float pulse = 4.*t - .137*solid + px.x*.012 + 1.4*wind + .46*sin(.06*px.x-2.*t);
				offset += SQUASH * radial * reef * (3.6*sin(pulse) + 1.5*roll);
				foam += reef * smoothstep(.52,1.08,cos(pulse)+.39*chop) *
					smoothstep(-.03,.30,ripple) * .37 * smoothstep(.26,.75,COLOR.g);
			}

			// Carry the painted open-water streaks toward the local shore.
			// Alternate two samples at zero weight; a crest never snaps backwards.
			float a = fract(5.*phase+.11*wind+.045*sin(.013*p.y+t));
			float b = fract(a+.5);
			float border = min(2912.-px.x,north ? px.y : 1638.-px.y);
			vec2 run = SQUASH * sea * (65.*open*smoothstep(0.,46.,border));
			float weight = smoothstep(.0,1.,1.-abs(2.*a-1.));
			offset *= data.r * (1.-.86*pool) * smoothstep(0.,8.,border);
			vec2 uv = UV + offset*TEXTURE_PIXEL_SIZE;
			float safe = shore_data(q+offset,north).r * shore_data(q+offset*.5,north).r;
			vec3 paint = textureLod(TEXTURE,uv + (a-.5)*run*TEXTURE_PIXEL_SIZE,0.).rgb;
			if (open > .0) {
				vec3 second = textureLod(TEXTURE,uv + (b-.5)*run*TEXTURE_PIXEL_SIZE,0.).rgb;
				paint = mix(second,paint,weight);
			}
			paint = mix(COLOR.rgb,paint,safe);
			float gloss = smoothstep(.26,.44,ripple+.073*height);
			float glitter = smoothstep(.33,.46,.49*fine+.31*chop+.20*roll);
			float fold = abs(fract(p.x/150.+4.*phase+.017*chop)-.5);
			float whitecap = open*(1.-smoothstep(.004,.041,fold))*smoothstep(.01,.34,ripple);
			paint *= 1.+(.056*height+.137*ripple)*water-.089*wet;
			paint += vec3(.06,.136,.14)*gloss*water;
			float silver = (.21*gloss+.41*glitter)*water + foam+.36*whitecap;
			paint = mix(paint,vec3(.94,1.,1.),clamp(silver,0.,.91));
			COLOR.rgb = mix(COLOR.rgb,paint,data.r);
		}
	}
}
