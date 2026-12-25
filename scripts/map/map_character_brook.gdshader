shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/river_surface.gdshaderinc"

// Source-art coordinates, before the portrait page's crop and the two UI masks.
uniform float seconds = 0.0;
uniform bool effects_enabled = true;
uniform bool female = false;

float reach(float a, float b, float x) {
	return clamp((x-a)/(b-a), 0.0, 1.0);
}

float river_mask(vec2 p) {
	float x = p.x;
	// The far bank runs below the flower pots, steps and two piers.
	float far = 753.0 - 28.0*reach(1090.,1150.,x) - 17.0*reach(1150.,1290.,x)
		- 15.0*reach(1290.,1440.,x) - 9.0*reach(1440.,1470.,x)
		- 53.0*reach(1470.,1497.,x) - 10.0*reach(1497.,1572.,x)
		+ 17.0*reach(1572.,1658.,x) + 91.0*reach(1658.,1684.,x)
		+ 49.0*reach(1684.,1920.,x);
	// The near bank includes the grasses and the large rock in front of the bridge.
	float near = 743.0 + 10.0*reach(1103.,1178.,x) + 9.0*reach(1190.,1215.,x)
		+ 63.0*reach(1215.,1275.,x) - 24.0*reach(1275.,1340.,x)
		+ 9.0*reach(1340.,1425.,x) + 45.0*reach(1425.,1489.,x)
		+ 23.0*reach(1489.,1560.,x) + 16.0*reach(1560.,1663.,x)
		+ 53.0*reach(1663.,1748.,x) + 46.0*reach(1748.,1870.,x);
	return smoothstep(0., 9., p.y-far) * smoothstep(1., 13., near-p.y);
}

vec3 cascade(vec3 ink, vec2 p, float cycle) {
	float h = (p.y-306.)/94.;
	float x = p.x - (1505. - 17.*sqrt(max(0., h)));
	float m = smoothstep(0.,.09,h)*(1.-smoothstep(.69,1.,h))
		* (1.-smoothstep(12.,23.,abs(x))) * smoothstep(.58,.89,ink.b);
	vec2 flow = vec2(-95.*h*(1.39-.39*h),x);
	float t = current(flow,672.,2.7,41.,33.,cycle)*.58
		+ current(flow,755.,1.4,89.,150.,cycle)*.42;
	return mix(ink, mix(ink*.88, vec3(.94,.99,1.),smoothstep(.25,.86,t)), .41*m);
}

void fragment() {
	vec2 p = UV * vec2(1920.,1080.);
	vec3 ink = COLOR.rgb;
	float cycle = seconds / 14.0;
	float phase = cycle*TAU;
	if (effects_enabled && p.x>1090. && p.y>608. && p.y<1000.) {
		float wet = river_mask(p);
		if (female) {
			wet *= smoothstep(1135.,1164.,p.x);
		}
		if (wet>0.001) {
			float depth = smoothstep(620.,872.,p.y);
			float speed = mix(.48,.93,depth);
			vec2 uv = vec2((p.x - .16*p.y)/speed, p.y + .038*(p.x-1320.));
			RiverSurface w = river_surface(normalize(vec2(.99,-.16)),uv.x,uv.y,.74,.02,cycle);
			vec2 drift = w.offset * vec2(.76,1.04) * wet * speed;
			vec3 reflection = textureLod(TEXTURE, UV + drift/vec2(1920.,1080.), 0.).rgb;
			vec3 shimmer = light_river(reflection,w);
			ink = mix(ink, mix(reflection,shimmer,.68), wet*.92);
		}
	} else if (p.x>1456. && p.x<1538. && p.y>305. && p.y<402.) {
		ink = cascade(ink,p,cycle);
	}
	// Let the light move on the paving while keeping the boots, steps and grout fixed.
	if (effects_enabled && p.y>895. && p.x>515. && p.x<1760.) {
		float edge = 980. - 87.*smoothstep(1054.,1100.,p.x)
			+ 84.*smoothstep(1320.,1690.,p.x) + 30.*smoothstep(861.,937.,p.x)*(1.-smoothstep(1050.,1092.,p.x));
		if (female) {
			edge = 1016. + 28.*smoothstep(927.,995.,p.x) - 146.*smoothstep(1150.,1190.,p.x)
				+ 91.*smoothstep(1330.,1690.,p.x);
		}
		float exposed = smoothstep(edge,edge+17.,p.y) * smoothstep(515.,640.,p.x)
			* (1.-smoothstep(1580.,1760.,p.x)) * smoothstep(.32,.78,ink.r);
		vec2 q = vec2(p.x+.77*p.y,p.y*2.5);
		q += vec2(12.*sin(phase+q.y*.017)+6.*cos(2.*phase), 9.*cos(phase+q.x*.019));
		float shade = textureLod(randoms,q/(256.*27.),0.).r*.67 + textureLod(randoms,q/(256.*12.),0.).r*.33;
		ink *= 1. + (.052-.19*smoothstep(.40,.76,shade))*exposed;
	}
	COLOR.rgb = ink;
}
