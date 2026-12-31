shader_type canvas_item;

// The portrait control, its children, and its original silhouette never move.
uniform vec2 portrait_size = vec2(1.0);
uniform float radius = 0.0; // Positive for pre-cut enemy portraits.
uniform vec2 offset_uv;
uniform float roll;
uniform float zoom = 1.0;
uniform float light;
varying vec4 tint;
varying vec2 mask_uv;

void vertex() {
	tint = COLOR;
	mask_uv = VERTEX / portrait_size;
}

void fragment() {
	vec2 p = UV - vec2(0.5) - offset_uv;
	float c = cos(roll), s = sin(roll);
	vec2 q = mat2(vec2(c,s),vec2(-s,c)) * p / zoom;
	vec3 rgb = texture(TEXTURE, clamp(q + 0.5, vec2(0.0), vec2(1.0))).rgb;
	float alpha = COLOR.a;
	if (radius > 0.0) {
		// Extend the background only across the uncovered rim. Keep ears and horns rigid.
		float r = length(q);
		if (r > radius - 0.004) {
			vec2 n = q / r;
			vec2 edge = vec2(0.5) + n * (radius - 0.005);
			vec2 along = vec2(-n.y,n.x) * min(0.018, (r - radius + 0.004) * 0.60);
			vec3 back = textureLod(TEXTURE,edge,0.0).rgb * 0.5;
			back += 0.25 * (textureLod(TEXTURE,edge+along,0.0).rgb + textureLod(TEXTURE,edge-along,0.0).rgb);
			rgb = mix(rgb, back, smoothstep(radius-0.004,radius-0.001,r));
		}
	} else {
		// Same circle and feather as portrait_mask for the player's square art.
		float d = length((mask_uv - vec2(0.5)) * 2.0);
		alpha *= 1.0 - smoothstep(1.0 - max(fwidth(d), 0.001), 1.0, d);
	}
	COLOR = vec4((rgb + light * rgb * (1.0 - rgb)) * tint.rgb, alpha);
}
