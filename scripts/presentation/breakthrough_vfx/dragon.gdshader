shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// 72 key poses + a low-resolution motion field measured on the spine.
// Interpolate in the moving frame so eyes and scale edges stay single.
uniform sampler2D velocity : filter_linear, repeat_disable;
uniform float seconds;
uniform bool mirrored;
uniform int pair_index;

vec2 cell(float f) {
	return vec2(mod(f,12.0), floor(f/12.0));
}

vec2 atlas_uv(vec2 tile, vec2 p) {
	return (tile + clamp(p, vec2(.002), vec2(.998))) / vec2(12.,6.);
}

void fragment() {
	float f = mod(seconds, 9.6) * 7.5;
	float u = fract(f);
	vec2 p = vec2(mirrored ? 1.0-UV.x : UV.x, UV.y);
	vec2 a = cell(floor(f));
	vec2 b = cell(mod(floor(f)+1.,72.));
	// Each pair has six rows of motion samples, including one texel of padding per side.
	vec2 field_cell = a + vec2(0.,6.*float(pair_index));
	vec2 sample_uv = (field_cell*vec2(34.,58.)+vec2(1.)+p*vec2(32.,56.))/vec2(textureSize(velocity,0));
	vec2 v = (texture(velocity,sample_uv).rg*255.0-128.0)/(16.0*vec2(256.,448.));
	vec4 first = texture(TEXTURE,atlas_uv(a,p-v*u));
	vec4 second = texture(TEXTURE,atlas_uv(b,p+v*(1.-u)));
	COLOR = mix(vec4(first.rgb*first.a,first.a),vec4(second.rgb*second.a,second.a),u);
}
