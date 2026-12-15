shader_type canvas_item;

varying vec4 vertex_color;

void vertex() {
	vertex_color = COLOR;
}

// Fit the full sky and extend its outer pixels into the extra viewport space.
void fragment() {
	vec2 source_size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 viewport_size = 1.0 / SCREEN_PIXEL_SIZE;
	float fit = min(viewport_size.x / source_size.x, viewport_size.y / source_size.y);
	vec2 uv = (UV - 0.5) * viewport_size / (source_size * fit) + 0.5;
	COLOR = vertex_color * texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
}
