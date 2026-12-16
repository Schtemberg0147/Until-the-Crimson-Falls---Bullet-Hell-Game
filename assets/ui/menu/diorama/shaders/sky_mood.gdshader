shader_type canvas_item;

uniform float endless_blend : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));

	// Shift dusk rose-plum into deep blood-crimson abyss while keeping moon/halo crisp
	vec3 blood_shadow = vec3(0.075, 0.018, 0.028);
	vec3 blood_mid = vec3(0.46, 0.045, 0.075);
	vec3 blood_bright = vec3(0.86, 0.22, 0.19);
	vec3 blood_mapped = mix(blood_shadow, blood_mid, smoothstep(0.06, 0.45, lum));
	blood_mapped = mix(blood_mapped, blood_bright, smoothstep(0.45, 0.88, lum));
	// Keep pale eclipse ring warm ivory-crimson instead of dulling it
	blood_mapped = mix(blood_mapped, vec3(0.98, 0.84, 0.72), smoothstep(0.86, 0.98, lum));

	vec3 col = mix(base.rgb, blood_mapped, endless_blend);
	float sky_mask = 1.0 - smoothstep(0.05, 0.78, UV.y);
	col += vec3(0.28, 0.22, 0.26) * lightning_flash * sky_mask;

	COLOR = vec4(col, base.a);
}
