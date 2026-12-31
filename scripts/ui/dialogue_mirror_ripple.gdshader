shader_type canvas_item;
#include "res://scripts/ui/dialogue_ruyi_corner.gdshaderinc"

uniform sampler2D previous_image : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 window_size;
uniform vec2 slot_size;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
varying vec2 slot_uv;
varying vec4 tint;

void vertex() {
	slot_uv = VERTEX / window_size;
	tint = COLOR;
}

void fragment() {
	if (!inside_ruyi_corner(min(slot_uv, 1.0 - slot_uv) * slot_size)) {
		discard;
	}

	// Begin at the raised sleeve, outside the picture, so the wave never circles a face.
	vec2 center = vec2(-0.16, 0.19);
	vec2 aspect = vec2(window_size.x / window_size.y, 1.0);
	vec2 delta = (slot_uv - center) * aspect;
	float radius = length(delta);
	float start = -center.x * aspect.x;
	float limit = length((1.0 - center) * aspect);
	float t = 1.0 - pow(1.0 - progress, 1.30);
	float front = mix(start - 0.15, limit + 0.15, t) - radius;
	float reveal = smoothstep(-0.110, 0.110, front);

	// A single refracting crest, fading to undisturbed artwork on both sides.
	float crest = 1.0 - smoothstep(0.0, 0.145, abs(front));
	vec2 offset = delta / radius / aspect * (0.016 * crest * sin(front * 49.0));
	vec4 memory = texture(previous_image, UV + offset);
	vec4 present = texture(TEXTURE, UV);
	vec4 scene = mix(memory, present, reveal);
	float rim = 1.0 - smoothstep(0.0, 0.018, abs(front));
	scene.rgb = mix(scene.rgb, vec3(0.90, 0.97, 1.0), 0.24 * crest + 0.18 * rim);
	COLOR = scene * tint;
}
