shader_type canvas_item;

// The five buttons share one original illustration. The gaps separate its three rows.
uniform vec2 art_size = vec2(196.0, 115.87);
uniform bool has_loadout = true;
uniform bool has_selection = false;
uniform bool can_restore = false;
varying vec2 art_position;

void vertex() {
	art_position = VERTEX / art_size;
}

void fragment() {
	bool enabled = has_loadout;
	if (art_position.y > 0.36) {
		bool restore = art_position.x > 0.5 && art_position.y < 0.69;
		enabled = restore ? can_restore : has_selection;
	}
	if (!enabled) {
		float gray = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
		COLOR.rgb = vec3(gray * 0.68);
	}
}
