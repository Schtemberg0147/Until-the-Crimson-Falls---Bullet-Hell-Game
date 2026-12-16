shader_type canvas_item;

uniform float swap_flash : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_rim : hint_range(0.0, 1.0) = 0.0;
uniform float endless_blend : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.94, 0.80, 1.0);

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	float left_a = texture(TEXTURE, clamp(UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0), vec2(0.0), vec2(1.0))).a;
	float top_a = texture(TEXTURE, clamp(UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y), vec2(0.0), vec2(1.0))).a;
	float edge_mask = step(0.1, base.a) * (1.0 - min(left_a, top_a));

	vec3 col = mix(base.rgb, base.rgb * vec3(1.06, 0.78, 0.80), endless_blend * 0.42);
	// Subtle permanent eclipse backlight rim along the left/top silhouette facing the citadel sky
	vec3 ambient_rim_col = mix(vec3(0.96, 0.76, 0.68), vec3(1.0, 0.46, 0.48), endless_blend);
	col = mix(col, max(col, ambient_rim_col), edge_mask * 0.26);
	col = mix(col, rim_color.rgb, clamp(swap_flash * (0.45 + 0.55 * edge_mask), 0.0, 1.0));
	col += vec3(0.55, 0.44, 0.46) * lightning_rim * edge_mask;
	col += vec3(0.10, 0.07, 0.08) * lightning_rim * step(0.1, base.a);

	COLOR = vec4(col, base.a);
}
