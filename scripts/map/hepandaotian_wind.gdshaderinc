// The same wind is evaluated on the painted ears and on each rooted stalk.
uniform sampler2D gusts : filter_linear, repeat_enable;
const float WIND_PERIOD = 24.0;

float noise_at(vec2 p) {
	return textureLod(gusts, p / 256.0, 0.0).r - 0.5;
}

float pulse(float x, float width) {
	float u = (fract(x + 0.5) - 0.5) / width;
	return exp(-u*u);
}

// Lean, leading light and the darker underside exposed just behind each crest.
vec3 breeze(vec2 p, float time) {
	float phase = time * TAU;
	float row = p.y + 0.209*p.x;
	float arc = 51.0*sin(row*0.022 + 0.0025*p.x + phase)
			+ 22.0*cos(row*0.046 - phase) + 32.0*noise_at(vec2(p.x/95.,row/33.));
	float reach = p.x + 0.51*row + arc;
	float cycle = (reach - 1990.) / 2520.0 - time;
	float u = cycle + 0.42;
	float v = cycle - 0.128 + 0.015*sin(0.037*row + 0.005*p.x - 2.0*phase);
	float calm = 0.77 + 0.21*cos(phase-0.009*row) + 0.23*noise_at(vec2(p.x/141.,row/57.));
	float bow = pulse(u,0.061) + calm*pulse(v,0.080);
	float rebound = pulse(u+0.083,0.038) + calm*pulse(v+0.103,0.046);
	float riffle = sin(0.025*reach - 12.*phase + 0.91*sin(row*0.064+phase));
	float ripple = sin(0.043*p.x + 0.061*row - 17.*phase + 3.1*noise_at(p/vec2(54.,29.)));
	float lean = 0.91*bow - 0.34*rebound + (0.106+0.085*bow)*riffle + 0.065*ripple;
	float lip = pulse(u-0.028,0.042) + calm*pulse(v-0.031,0.049);
	float trough = pulse(u+0.035,0.044) + calm*pulse(v+0.042,0.055);
	return vec3(lean, lip + 0.19*riffle + 0.09*ripple, trough);
}
