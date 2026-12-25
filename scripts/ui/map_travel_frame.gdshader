shader_type canvas_item;
render_mode blend_premul_alpha;
#include "res://scripts/ui/small_key_frame.gdshaderinc"

uniform sampler2D chat : source_color, filter_linear_mipmap, repeat_disable;

void fragment() {
	// Preserve the original 544 x 326 gold centerlines and background.
	vec2 p = (UV - 0.5) * vec2(560.0, 342.0);
	vec2 half_size = vec2(272.0, 163.0);
	vec2 inset = half_size - abs(p);

	vec2 chat_pixel = 1.0 / vec2(textureSize(chat, 0));
	vec3 ink = texture(chat, (vec2(1290.0, 345.0) + p * vec2(1.54, 0.46)) * chat_pixel).rgb;
	// Keep the original upper clouds, clear of the old border and divider.
	vec2 cloud = vec2(42.0, 31.0) + vec2(inset.x, p.y + 163.0) / 0.52;
	if (p.x > 0.0) { cloud.x = 1014.0 - cloud.x; }
	float mist = smoothstep(12.0, 33.0, p.y + 163.0) * (1.0 - smoothstep(66.0, 76.0, p.y + 163.0));
	mist *= 1.0 - smoothstep(84.0, 142.0, inset.x);
	ink = mix(ink, texture(TEXTURE, cloud * TEXTURE_PIXEL_SIZE).rgb, mist * 0.70);

	// Keep the medium panel's lower ridge and water, excluding the upper
	// range and the old stepped corner ornament.
	vec2 hills = vec2(975.0, 588.0) + (p - vec2(272.0, 163.0)) / 0.555;
	vec3 ridge = texture(TEXTURE, hills * TEXTURE_PIXEL_SIZE).rgb;
	// The peak is at (935, 425) and the water starts near y=559. Keep
	// painted highlights along the silhouette, fading in dark rock only inside it.
	float skyline = min(559.0, 425.0 + max((935.0 - hills.x) * 0.5, (hills.x - 935.0) * 0.85));
	float depth = hills.y - skyline;
	float detail = smoothstep(0.04, 0.09, ridge.r);
	float rock = smoothstep(0.0, 30.0, depth) * smoothstep(615.0, 690.0, hills.x);
	float peaks = smoothstep(-18.0, -7.0, depth) * smoothstep(530.0, 555.0, hills.x) * max(detail, rock);
	float cutoff = min(966.0, 1500.0 - hills.y);
	peaks *= 1.0 - smoothstep(cutoff - 25.0, cutoff, hills.x) * smoothstep(504.0, 532.0, hills.y);
	ink = mix(ink, ridge, peaks);

	// Sample the small diamond and taper both ends of the original rule.
	vec2 rule = vec2(507.5, 185.5) + vec2(p.x, p.y + 80.0) / 0.50;
	vec3 gold = texture(TEXTURE, rule * TEXTURE_PIXEL_SIZE).rgb;
	float width = mix(12.0, 2.0, smoothstep(10.0, 22.0, abs(p.x)));
	float line = (1.0 - smoothstep(width - 1.0, width, abs(p.y + 80.0)))
		* (1.0 - smoothstep(103.0, 216.0, abs(p.x)));
	ink = mix(ink, max(ink, gold), line);

	COLOR = small_key_panel(p, half_size, ink, 0.96);
}
