shader_type canvas_item;

uniform sampler2D frost_sheet : source_color, filter_linear, repeat_disable;
uniform vec4 visible_uv;
uniform vec2 rim_width_uv;
uniform int frost_frame;

void fragment() {
	float board_alpha = texture(TEXTURE, UV).a;
	vec2 tile_uv = clamp((UV - visible_uv.xy) / visible_uv.zw, vec2(0.001), vec2(0.999));
	vec2 tile = vec2(float(frost_frame % 2), float(frost_frame / 2));
	vec4 ice = texture(frost_sheet, (tile + tile_uv) * 0.5);
	float inner = 1.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.78539816;
		vec2 p = UV + vec2(cos(angle), sin(angle)) * rim_width_uv;
		float inside = step(0.,p.x) * step(0.,p.y) * step(p.x,1.) * step(p.y,1.);
		inner = min(inner, inside * texture(TEXTURE, clamp(p, vec2(0.), vec2(1.))).a);
	}
	float rim = (1.0 - smoothstep(0.14, 0.7, inner)) * smoothstep(0.12, 0.8, board_alpha);
	float strength = mix(ice.a, min(0.88, 0.28 + 1.55 * ice.a), rim);
	COLOR = vec4(mix(ice.rgb, vec3(0.84,0.95,1.0), rim * 0.52), strength * board_alpha);
}
