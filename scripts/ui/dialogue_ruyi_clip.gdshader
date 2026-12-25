shader_type canvas_item;
#include "res://scripts/ui/dialogue_ruyi_corner.gdshaderinc"

// Share this material between the two illustration layers, never the gold frame.
uniform vec2 window_size;
uniform vec2 slot_size;
varying vec2 slot_uv;

void vertex() {
	// Local positions stay aligned even when STRETCH_KEEP_ASPECT_COVERED crops UVs.
	slot_uv = VERTEX / window_size;
}

void fragment() {
	// Fold all corners into the top-left quadrant of the frame's centerline rect.
	vec2 p = min(slot_uv, 1.0 - slot_uv) * slot_size;
	if (!inside_ruyi_corner(p)) {
		discard;
	}
}
