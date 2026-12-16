shader_type canvas_item;

uniform float scroll_speed : hint_range(-0.15, 0.15) = 0.008;
uniform float endless_blend : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float tex_w = 1.0 / max(TEXTURE_PIXEL_SIZE.x, 0.0001);
	float px_shift = floor(TIME * scroll_speed * tex_w) / tex_w;
	vec2 uv = vec2(fract(UV.x - px_shift), UV.y);
	vec4 base = texture(TEXTURE, uv) * COLOR;

	float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	vec3 blood_dark = vec3(0.14, 0.025, 0.04);
	vec3 blood_lit = vec3(0.66, 0.11, 0.13);
	vec3 blood_rim = vec3(0.95, 0.54, 0.46);
	vec3 blood_col = mix(blood_dark, blood_lit, smoothstep(0.14, 0.55, lum));
	blood_col = mix(blood_col, blood_rim, smoothstep(0.58, 0.90, lum));

	vec3 col = mix(base.rgb, blood_col, endless_blend);
	float rim_factor = smoothstep(0.45, 0.88, lum);
	col += vec3(0.34, 0.26, 0.28) * lightning_flash * (0.35 + 0.65 * rim_factor);

	COLOR = vec4(col, base.a);
}
