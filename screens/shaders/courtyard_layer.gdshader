shader_type canvas_item;

// Blend the fitted layers into the extended sky on displays wider than the art.
void fragment() {
	float viewport_aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float artwork_aspect = TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x;
	float blend = smoothstep(artwork_aspect, artwork_aspect + 0.25, viewport_aspect);
	float edge = smoothstep(0.0, 0.12, min(UV.x, 1.0 - UV.x));
	COLOR.a *= mix(1.0, edge, blend);
}
