shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://scripts/ui/dialogue_ruyi_corner.gdshaderinc"

uniform sampler2D ruyi_frame : source_color, filter_linear_mipmap, repeat_disable;
uniform float nameplate_offset_y;
varying vec4 tint;

// Coordinates in the chat atlas. Center the rails on the authored text window.
const vec2 TEXT_CENTER = vec2(1244.0, 373.5);
const vec2 HALF_SIZE = vec2(870.0, 153.5);
const float TRIM_SCALE = 0.80;

void vertex() {
	tint = COLOR;
}

// Keep both right corners at the same scale. Stretch only the straight rails.
vec2 frame_uv(vec2 p) {
	float inset = (HALF_SIZE.x - p.x) / TRIM_SCALE;
	float x = 1631.5 - min(inset, 120.0) - 0.61 * max(inset - 120.0, 0.0);
	float y = 43.5 + (p.y + HALF_SIZE.y) / TRIM_SCALE;
	y += (855.5 - 2.0 * HALF_SIZE.y / TRIM_SCALE) * smoothstep(-105.0, 105.0, p.y);
	return vec2(x, y) / vec2(1672.0, 941.0);
}

void fragment() {
	vec2 atlas = UV / TEXTURE_PIXEL_SIZE;
	vec2 p = atlas - TEXT_CENTER;
	vec2 edge = vec2(HALF_SIZE.x - p.x, HALF_SIZE.y - abs(p.y)) / TRIM_SCALE;

	// Keep the left side quiet. Fit the original mountains and cloud into the
	// new lower right corner, stopping inside the old double rails and scroll.
	// Mirror the ink across the top rail so the raised plate never samples
	// its own painted lower edge.
	vec2 ink_pos = vec2(p.x, abs(p.y + HALF_SIZE.y) - HALF_SIZE.y);
	vec2 ink_uv = (vec2(1290.0, 345.0) + ink_pos * vec2(0.79, 0.46)) * TEXTURE_PIXEL_SIZE;
	vec3 ink = texture(TEXTURE, ink_uv).rgb;
	vec2 landscape = vec2(2067.0, 525.0) + (p - HALF_SIZE) / 0.93;
	float reveal = smoothstep(1490.0, 1540.0, landscape.x) * smoothstep(396.0, 427.0, landscape.y);
	ink = mix(ink, texture(TEXTURE, landscape * TEXTURE_PIXEL_SIZE).rgb, reveal);
	vec4 rim = texture(ruyi_frame, frame_uv(p));
	vec2 plate_pos = atlas - vec2(0.0, nameplate_offset_y);
	vec4 plate = texture(TEXTURE, plate_pos * TEXTURE_PIXEL_SIZE);

	// End both rails underneath the speaker's round gold ring.
	if (atlas.x < 282.0 || distance(atlas, vec2(282.0, 344.5)) < 213.0) {
		discard;
	}
	float fill = min(edge.x, edge.y) >= 0.0 && inside_ruyi_corner(edge) ? 0.96 : 0.0;
	vec4 panel = vec4(ink, 1.0) * fill * (1.0 - rim.a) + vec4(rim.rgb, 1.0) * rim.a;

	// Move the bevel and its cutout together, independently of the panel rails.
	vec2 d = abs(plate_pos - vec2(664.0, 220.0));
	float shoulder = 7.0 * (1.0 - smoothstep(0.0, 10.0, abs(d.y - 26.0)));
	float cut = max(d.y - 42.5, d.x + 0.90 * d.y - 175.0 - shoulder);
	float weight = (1.0 - smoothstep(-1.0, 1.0, cut)) * plate.a;
	// Cover the irregular inner pinstripe and corner flourishes with plain ink.
	// The mask ends in the dark recess just inside the outer gold bevel.
	float flare = 3.8 * (1.0 - smoothstep(1.0, 9.0, abs(d.y - 17.0)));
	float inset = max(d.y - 35.6, d.x + 0.90 * d.y - 165.7 - flare);
	plate.rgb = mix(ink, plate.rgb, smoothstep(-0.8, 0.8, inset));
	panel = mix(panel, vec4(plate.rgb, 1.0), weight);
	COLOR = panel * vec4(tint.rgb, 1.0) * tint.a;
}
