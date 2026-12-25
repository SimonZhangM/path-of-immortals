shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/map/hepandaotian_wind.gdshaderinc"
uniform sampler2D ground : source_color, filter_linear_mipmap;

varying vec4 tint;
void vertex() {
	// Each ribbon starts at its own fixed root. UV holds distance along the
	// stem and the signed width, COLOR stores its height, lean, part and depth.
	vec2 base = VERTEX;
	float depth = COLOR.a;
	float s = UV.x;
	float section = COLOR.b;
	float k = (.67 + .53*COLOR.r)*depth;
	float time = fract(TIME / WIND_PERIOD);
	vec3 wind = breeze(base, time);
	float flex = wind.x + .079*sin(0.21*base.x + 0.37*base.y + time*TAU*18.);
	float sweep = (7.5 + COLOR.g*10.)*k + 7.5*flex*depth;
	float drop = (8.4 + 3.1*flex)*k;
	float height = 31.0*k;
	vec2 head = vec2((2.8*k+sweep*s)*s,(-height+drop*s*s*s)*s);
	vec2 tangent = normalize(vec2(2.8*k+2.*sweep*s,-height+4.*drop*s*s*s));
	VERTEX += head + vec2(-tangent.y,tangent.x)*UV.y*k;
	vec3 light = textureLod(ground,(base+vec2(0.,-13.*k))/vec2(textureSize(ground,0)),2.).rgb;
	float sun = smoothstep(.27,.88,light.r);
	vec3 ochre = mix(vec3(.51,.33,.066),vec3(.99,.773,.272),sun);
	vec3 gold = mix(ochre,vec3(1.,.889,.417),sun*(.18+.41*section));
	float shimmer = 1.0 + .16*wind.y - .14*wind.z;
	float lit_side = UV.y < 0.0 ? 1.0 : .76;
	float alpha = (.26+.30*section)*smoothstep(0.02,.48,s)*(.61+.38*sun)*(.86+.14*wind.y);
	tint = vec4(gold*shimmer*lit_side, alpha);
}
void fragment() {
	COLOR = tint;
}
