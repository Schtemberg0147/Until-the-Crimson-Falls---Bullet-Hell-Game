shader_type canvas_item;

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float spread = max(pixel.r, max(pixel.g, pixel.b)) - min(pixel.r, min(pixel.g, pixel.b));
	float gray_background = 1.0 - smoothstep(0.012, 0.04, spread);
	float near_background = 1.0 - smoothstep(0.06, 0.12, distance(pixel.rgb, vec3(0.55)));
	pixel.a *= 1.0 - gray_background * near_background;
	COLOR = pixel;
}
