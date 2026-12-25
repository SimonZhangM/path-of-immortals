shader_type canvas_item;
render_mode unshaded, blend_add;

// The first two rows of paths are closed. Rows 4–6 follow the gold strokes.
uniform sampler2D paths : filter_linear, repeat_disable;
uniform sampler2D params : filter_nearest, repeat_disable;
uniform sampler2D art : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform vec4 reference_rect;
uniform float phase = 0.0;
uniform float accent_phase = 0.0;

varying flat int kind;
varying flat int track_id;
varying flat float power;
varying flat float radius;
varying flat float tail;
varying vec2 local;
varying vec2 point;

vec4 paint(vec2 p) {
	vec2 uv = (p - reference_rect.xy) / reference_rect.zw;
	return textureLod(art, region.xy + uv * region.zw, 1.0);
}

float foil(vec4 tex) {
	return clamp((tex.r - tex.b + 0.008) * 5.67, 0.0, 1.0) * tex.a;
}

void vertex() {
	kind = int(INSTANCE_CUSTOM.x);
	float track = INSTANCE_CUSTOM.y;
	track_id = int(track);
	radius = 1.0;
	tail = 0.0;
	power = 1.0;
	vec2 corner = UV * 2.0 - 1.0;
	if (kind == 0) {
		// Inner wave and metallic reflection, masked by the original PNG.
		point = reference_rect.xy + UV * reference_rect.zw;
		local = vec2(0.0);
	} else if (kind == 1) {
		float d = abs(fract(accent_phase - INSTANCE_CUSTOM.w + 0.5) - 0.5);
		float pulse = 0.5 + 0.5 * cos(PI * min(d / 0.04, 1.0));
		power = pulse * pulse;
		radius = 1.19 + 0.24 * sin(INSTANCE_CUSTOM.y);
		local = corner * 27.0 * radius * step(0.001, power);
		point = INSTANCE_CUSTOM.yz + local;
	} else {
		int index = int(INSTANCE_CUSTOM.z);
		vec4 motion = texelFetch(params, ivec2(index, 0), 0);
		vec4 shape = texelFetch(params, ivec2(index, 1), 0);
		float start = fract(motion.x + phase * motion.y);
		float u = start;
		float offset = motion.z;
		float depth = 1.0;
		radius = motion.w;
		if (kind == 2) {
			vec2 light = texelFetch(params, ivec2(index, 2), 0).xy;
			float z = shape.x + TAU * (shape.y * phase + u * 2.0);
			offset += shape.z * (sin(z) + 0.33 * cos(z + 3.0 * TAU * phase));
			power = light.x * (0.62 + 0.38 * sin(z + 2.0 * TAU * phase));
			depth = light.y;
			tail = shape.w;
			local = corner * radius * 3.9;
			local.x += min(0.0, corner.x) * tail;
		} else {
			float f = INSTANCE_CUSTOM.w;
			u = fract(start - f * shape.x);
			offset += shape.y * (sin(TAU * (3.0 * u + motion.x - 3.0 * phase))
				+ 0.4 * cos(TAU * (6.0 * u + 2.0 * phase + motion.x)));
			power = shape.z * pow(max(sin(PI * f), 0.0), 1.35)
				* (0.66 + 0.34 * cos(TAU * (3.0 * phase + motion.x + f * 0.76)));
			if (track >= 2.0 && u > start) { power = 0.0; }
			local = corner * radius * 6.0;
		}
		if (track >= 2.0) { power *= min(1.0, min(u, 1.0 - u) * (kind == 2 ? 7.0 : 6.0)); }
		vec2 size = vec2(textureSize(paths, 0));
		vec4 path = textureLod(paths, (vec2(u * (size.x - 1.0), track) + 0.5) / size, 0.0);
		vec2 center = path.xy + path.zw * offset;
		vec4 mask = paint(center);
		power *= depth > 1.0 ? 1.0 - 0.94 * mask.a : 1.0 - depth * foil(mask);
		point = center + (path.wz * vec2(1.0, -1.0) * local.x + path.zw * local.y) * step(0.004, power);
	}
	VERTEX = point;
}

float spot(vec2 q) {
	float f = max(0.0, 1.0 - dot(q, q));
	return f * f;
}

vec3 reflection(vec4 tex) {
	vec2 delta = point - vec2(393.0, 214.0);
	float d = length(delta);
	float u = atan(delta.y, delta.x);
	float a = TAU * phase;
	float wave = 0.5 + 0.5 * sin(3.0*u - 8.0*a + d*0.061 + 0.45*sin(5.0*u - 4.0*a) + 0.36*cos(d*0.25 - 2.0*a));
	float foam = 0.5 + 0.5 * cos(7.0*u - 15.0*a - d*0.18);
	float water = clamp((tex.b - tex.r) * 6.07, 0.0, 1.0) * tex.a * (0.15 + min(1.0, tex.g * 1.85));
	water *= 0.04 + 0.92 * wave * wave * wave + 0.25 * pow(foam, 4.0);
	float f = fract((point.x + 0.36 * point.y) / 885.0 - 2.0 * accent_phase + 0.24) - 0.5;
	float shine = foil(tex) * (0.2 + clamp((tex.g * 255.0 - 100.0) / 120.0, 0.0, 1.0));
	shine *= pow(max(0.0, 1.0 - abs(f) / 0.082), 3.0);
	return vec3(water, shine * 0.65, shine * 0.49);
}

void fragment() {
	vec4 tex = paint(point);
	vec3 light;
	if (kind == 0) {
		light = reflection(tex);
	} else if (kind == 1) {
		float amber = 0.58 * spot(local / (27.0 * radius)) + spot(local / (11.0 * radius));
		float core = 1.8 * spot(local / (3.4 * radius))
			+ 1.2 * spot(local / vec2(17.25 * radius, 1.15)) + spot(local / vec2(1.045, 11.0 * radius));
		light = vec3(0.0, amber, core);
	} else {
		vec2 q = local / radius;
		float intensity;
		float core = 0.0;
		if (kind == 2) {
			intensity = 0.25 * spot(q / 3.9) + 1.6 * spot(q);
			float trail = clamp(-local.x / max(tail, 0.001), 0.0, 1.0);
			intensity += 0.56 * spot(vec2(0.0, q.y / 0.71)) * (1.0 - trail) * smoothstep(0.0, 1.0, -local.x);
			if (tail >= 4.0) { core = 0.86 * spot(q / 0.68); }
		} else {
			intensity = (0.74 * spot(q) + 0.0375 * spot(q / 6.0)) / radius;
		}
		light = track_id >= 4 ? vec3(0.0, intensity, core) : vec3(intensity, 0.0, core);
	}
	light.x *= 1.0 - 0.96 * foil(tex);
	vec3 energy = vec3(0.071, 0.58, 1.46) * light.x + vec3(0.98, 0.49, 0.092) * light.y + 1.4 * light.z;
	// Compensate for overlapping additive streaks and the menu shade fading to the right.
	float gain = kind == 3 ? 0.63 : 1.0;
	float mist = mix(0.88, 0.60, smoothstep(260.0, 680.0, point.x));
	COLOR.rgb = (1.0 - exp(-energy * power)) * gain * mix(vec3(mist), 1.0 - tex.rgb, tex.a);
}
