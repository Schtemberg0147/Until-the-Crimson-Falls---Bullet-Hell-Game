shader_type canvas_item;

uniform float endless_blend : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 px_size = TEXTURE_PIXEL_SIZE;
	float row_idx = floor(UV.y / max(px_size.y, 0.0001));
	float col_idx = floor(UV.x / max(px_size.x, 0.0001));

	// Pixel-quantized horizontal ripple shimmer on lower lake & subtle downward flow on waterfall
	bool is_waterfall = (col_idx >= 247.0 && col_idx <= 259.0 && row_idx >= 211.0 && row_idx <= 246.0);
	vec2 sample_uv = UV;
	if (!is_waterfall && row_idx >= 242.0) {
		float wave = floor(sin(TIME * 2.2 + row_idx * 0.45) * 1.45);
		sample_uv.x = clamp(UV.x + wave * px_size.x, 0.0, 1.0);
	}
	vec4 base = texture(TEXTURE, sample_uv) * COLOR;

	// Animated bright trickle glints cascading down the waterfall
	float trickle = 0.0;
	if (is_waterfall && base.a > 0.5) {
		float fall_phase = fract((row_idx * 0.11) - TIME * 1.9 + col_idx * 0.37);
		trickle = step(0.84, fall_phase) * 0.22;
	}

	// Shift twilight indigo water & peach sky reflections into dark blood-red river in Endless Mode
	float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	vec3 blood_deep = vec3(0.14, 0.025, 0.045);
	vec3 blood_mid = vec3(0.42, 0.065, 0.095);
	vec3 blood_refl = vec3(0.95, 0.34, 0.28);
	vec3 blood_foam = vec3(1.0, 0.72, 0.66);
	vec3 blood_col = mix(blood_deep, blood_mid, smoothstep(0.10, 0.42, lum));
	blood_col = mix(blood_col, blood_refl, smoothstep(0.45, 0.78, lum));
	blood_col = mix(blood_col, blood_foam, smoothstep(0.80, 0.96, lum));

	vec3 col = mix(base.rgb, blood_col, endless_blend);
	col += vec3(trickle);
	col += vec3(0.24, 0.22, 0.28) * lightning_flash * smoothstep(0.18, 0.85, lum);

	COLOR = vec4(col, base.a);
}
