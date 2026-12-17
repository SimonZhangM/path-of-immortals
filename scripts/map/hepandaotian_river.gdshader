shader_type canvas_item;
render_mode unshaded;

// Linear data, not colour. The upper half contains the 16-bit stream function
// (RG, 1/512 units) and wake (B). Below it are coverage (R) and shore fade (G).
uniform sampler2D field : filter_linear, repeat_disable;
#include "res://scripts/map/river_surface.gdshaderinc"

float streamline(vec2 uv) {
	return dot(textureLod(field, uv, 0.0).rg, vec2(256.0, 1.0) * (255.0 / 512.0));
}

void fragment() {
	vec2 field_size = vec2(textureSize(field, 0));
	vec2 unit = 1.0 / field_size;
	// Source-space coordinates keep the current attached to the rocks at any zoom.
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	vec2 fp = pixel - vec2(0.0, 1.0 / TEXTURE_PIXEL_SIZE.y - field_size.y * 0.5);
	if (fp.y >= 0.0) {
		vec2 uv = fp * unit;
		vec2 mask = textureLod(field, uv + vec2(0.0, 0.5), 0.0).rg;
		if (mask.r > 0.0) {
			float cycle = fract(TIME / PERIOD);
			float wake = textureLod(field, uv, 0.0).b;
			float open_water = mask.g;
			float stream = streamline(uv);
			float dy = streamline(uv + vec2(0.0, unit.y)) - streamline(uv - vec2(0.0, unit.y));
			float dx = streamline(uv + vec2(unit.x, 0.0)) - streamline(uv - vec2(unit.x, 0.0));
			vec2 tangent = normalize(vec2(max(0.25, dy), -dx));
			RiverSurface water = river_surface(tangent, fp.x,
				stream, open_water, wake, cycle);
			vec3 body = light_river(textureLod(TEXTURE, UV + water.offset * TEXTURE_PIXEL_SIZE, 0.0).rgb, water);
			COLOR.rgb = mix(COLOR.rgb, body, mask.r * (0.46 + 0.54 * open_water));
		}
	}
}
