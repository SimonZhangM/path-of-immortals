shader_type canvas_item;
render_mode unshaded;

// The top seam is fixed to the beam. The two loose corners respond at
// different times as the breeze reaches them. All distances are in art pixels.
uniform float phase;
uniform bool foliage_motion = true;
instance uniform bool near_pass = false;
uniform sampler2D hems : filter_linear, repeat_disable;
varying vec2 at_rest;
varying vec2 displaced;
varying vec2 panel;
varying float light;

void vertex() {
	// Coordinates include a narrow stationary border outside each panel.
	vec2 q = vec2(COLOR.r * 2.0 - .5, COLOR.g * 1.2);
	float length_px = COLOR.b * 255.0;
	float width_px = COLOR.a * 255.0;
	vec2 pin = VERTEX - q * vec2(width_px, length_px);
	float a = TAU * phase;
	float h = min(q.y, 1.0);
	float x = q.x - .5;
	float seed = dot(floor(pin + .5), vec2(.031, .013));
	float gust = .66 + .34 * sin(3.0*a - .0048*(pin.x + .26*pin.y) + .6*sin(a));
	float lag = .84*h + .36*x;
	float swing = sin(6.0*a - .0046*pin.x + .48*sin(seed) - lag);
	float twist = sin(7.0*a + seed - 1.3*lag);
	float ripple = sin(11.0*a + seed*.82 - 5.8*h + 1.8*x);
	float force = (.32+.68*gust) * (.78*swing + .25*twist + .13*ripple);
	float curl = .84 * force + .34*x*twist + .06*sin(9.0*a + seed + 4.0*x - 3.2*h);
	float flex = h*h*(1.44-.44*h);
	// Depth of a bowed strip, shortening along its length and isometric projection.
	float depth = .081*length_px*flex*curl;
	float shortening = .0046*length_px*h*h*h*curl*curl;
	float fan = .18*depth + .56*flex*twist + x*width_px*depth*.00145;
	float fray = smoothstep(.65,1.0,h);
	fan += fray*.52*sin(10.0*a + seed - h*3.3 + 7.0*x);
	float edge = (1.0-smoothstep(.5,.97,abs(x))) * (1.0-smoothstep(1.,1.19,q.y));
	vec2 shift = edge * vec2(fan, depth*.44 - shortening + .35*fray*ripple);
	at_rest = VERTEX;
	if (foliage_motion) VERTEX += shift;
	displaced = VERTEX;
	panel = q;
	// Shallow folds change the warm diffuse reflection as they turn away from the viewer.
	light = h * (.046*force + .022*twist*x + .024*ripple + .023*sin(14.*x + 2.4*h + 1.1*twist)*force);
	if (!foliage_motion) light = 0.;
	COLOR = vec4(1.);
}

float dye(vec3 c) {
	return smoothstep(.025,.103,c.r-c.g-.52*(c.g-c.b)) * smoothstep(.05,.16,c.r-c.b);
}

void fragment() {
	vec3 original = texture(TEXTURE, displaced*TEXTURE_PIXEL_SIZE).rgb;
	vec3 fabric = texture(TEXTURE, at_rest*TEXTURE_PIXEL_SIZE).rgb;
	float width = abs(panel.x-.5);
	float inside = (1.-smoothstep(.47,.54,width)) * (1.-smoothstep(.62,.81,panel.y));
	float pigment = max(inside, max(dye(fabric),dye(original)));
	float rim = (1.-smoothstep(.53,.9,width)) * (1.-smoothstep(1.,1.13,panel.y));
	// Keep the wood, foreground ivy and objects seen through the torn hem in place.
	float cover = smoothstep(.01,.19,panel.y)*rim*pigment;
	// The two incense bowls and bronze spike stand in front of the silk.
	if (displaced.x>1610. && displaced.x<1750. && displaced.y>1374.) {
		float flare = 1386. + .002 * (displaced.x-1686.)*(displaced.x-1686.);
		cover *= 1.-smoothstep(flare-4.,flare,displaced.y);
	}
	if (displaced.x>2341. && displaced.x<2387. && displaced.y>754.) {
		float bowl = 777.-15.*(1.-smoothstep(3.,6.,abs(displaced.x-2377.)));
		cover *= 1.-smoothstep(bowl-3.,bowl,displaced.y);
	}
	vec3 shaded = fabric*(1.+vec3(1.,.91,.76)*light);
	if (near_pass) {
		// This pass uses the same displaced threads. Exclude empty air,
		// including the little triangular tears in the southern streamers.
		if (at_rest.y > 1100.) {
			vec2 st = (at_rest-vec2(1190.,1150.))/vec2(350.,170.);
			cover = texture(hems,st).r;
		} else if (at_rest.x < 1124. || at_rest.x > 1571. || at_rest.y < 690.) {
			cover = 0.;
		}
	}
	COLOR = vec4(shaded, cover);
}
