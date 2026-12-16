shader_type canvas_item;
render_mode unshaded;

uniform float crimson_blend : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;

	// Detect emerald-cyan crystal pixels vs dark obsidian thorny roots (roots stay dark stone!)
	float cyan_strength = clamp((max(base.g, base.b) - base.r) * 2.4 + smoothstep(0.68, 0.95, base.g), 0.0, 1.0);
	float crystal_mask = step(0.15, cyan_strength) * step(0.15, base.a);

	// Faceted lum-preserving remap: emerald-cyan -> blazing blood-crimson crystal facets
	float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	vec3 red_deep = vec3(0.36, 0.04, 0.08);
	vec3 red_mid = vec3(0.78, 0.10, 0.17);
	vec3 red_bright = vec3(1.00, 0.24, 0.30);
	vec3 red_spec = vec3(1.00, 0.82, 0.78);

	vec3 red_col = mix(red_deep, red_mid, smoothstep(0.14, 0.44, lum));
	red_col = mix(red_col, red_bright, smoothstep(0.44, 0.74, lum));
	red_col = mix(red_col, red_spec, smoothstep(0.76, 0.96, lum));

	// Subtle living inner pulse along bright facets
	float pulse = 0.06 * sin(TIME * 2.8 + UV.x * 14.0) * smoothstep(0.35, 0.88, lum);
	vec3 col = mix(base.rgb, red_col, crimson_blend * crystal_mask);
	col += col * pulse * crystal_mask;
	col += vec3(0.20, 0.18, 0.22) * lightning_flash * step(0.1, base.a);

	COLOR = vec4(col, base.a);
}
