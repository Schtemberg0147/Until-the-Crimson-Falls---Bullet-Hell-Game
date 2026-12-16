shader_type canvas_item;

uniform float wind_speed : hint_range(0.5, 18.0) = 7.2;
uniform float wind_strength_px : hint_range(0.0, 8.0) = 3.2;
uniform float pin_x : hint_range(0.0, 1.0) = 0.48;
uniform float swap_flash : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_rim : hint_range(0.0, 1.0) = 0.0;
uniform float endless_blend : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);

void fragment() {
	float pin_mask = smoothstep(pin_x, 0.92, UV.x);
	float phase = UV.x * 13.0 - TIME * wind_speed + UV.y * 4.5;
	float gust = 0.72 + 0.28 * sin(TIME * 2.3 + UV.y * 2.0);
	float wave_y = (sin(phase) * 0.7 + sin(phase * 1.9 + 1.1) * 0.3) * wind_strength_px * pin_mask * gust;
	float wave_x = (cos(phase * 0.85) * 0.5) * (wind_strength_px * 0.35) * pin_mask;

	// Quantize cloth displacement to exact whole texel increments
	vec2 px_offset = vec2(round(wave_x), round(wave_y)) * TEXTURE_PIXEL_SIZE;
	vec2 uv = UV - px_offset;

	vec4 sample_col = vec4(0.0);
	if (uv.x >= 0.0 && uv.x <= 1.0 && uv.y >= 0.0 && uv.y <= 1.0) {
		sample_col = texture(TEXTURE, uv) * COLOR;
	}

	float left_a = 0.0;
	if (uv.x - TEXTURE_PIXEL_SIZE.x >= 0.0) {
		left_a = texture(TEXTURE, uv - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
	}
	float top_a = 0.0;
	if (uv.y - TEXTURE_PIXEL_SIZE.y >= 0.0) {
		top_a = texture(TEXTURE, uv - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
	}
	float rim = step(0.1, sample_col.a) * (1.0 - min(left_a, top_a));

	vec3 col = mix(sample_col.rgb, sample_col.rgb * vec3(1.05, 0.78, 0.80), endless_blend * 0.45);
	col = mix(col, flash_color.rgb, clamp(swap_flash * (0.45 + 0.55 * rim), 0.0, 1.0));
	col += vec3(0.45, 0.38, 0.42) * lightning_rim * (0.2 + 0.8 * rim);

	COLOR = vec4(col, sample_col.a);
}
