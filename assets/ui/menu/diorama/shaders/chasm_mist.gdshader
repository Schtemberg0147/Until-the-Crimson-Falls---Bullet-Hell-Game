shader_type canvas_item;

uniform float scroll_speed : hint_range(-0.08, 0.08) = 0.012;
uniform float endless_blend : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float tex_w = 1.0 / max(TEXTURE_PIXEL_SIZE.x, 0.0001);
	float px_shift = floor(TIME * scroll_speed * tex_w) / tex_w;
	vec2 uv = vec2(fract(UV.x - px_shift), UV.y);
	vec4 base = texture(TEXTURE, uv) * COLOR;

	// Shift warm rose-mauve chasm mist into ominous deep crimson vapor in Endless Mode
	vec3 crimson_mist = vec3(0.76, 0.14, 0.18) * (0.55 + 0.45 * base.r);
	vec3 col = mix(base.rgb, crimson_mist, endless_blend);
	col += vec3(0.32, 0.24, 0.28) * lightning_flash;

	COLOR = vec4(col, base.a);
}
