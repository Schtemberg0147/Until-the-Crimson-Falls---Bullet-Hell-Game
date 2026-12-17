shader_type canvas_item;
// Paints key pixels (shade, 0, 255) along the active element's ramp: deep -> mid -> pale by shade.
// Frey's weapon glow and attack FX are baked as key pixels by adult_mc/source/weapon_sprites.py.

uniform vec4 deep : source_color = vec4(0.59, 0.13, 0.05, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.42, 0.17, 1.0);
uniform vec4 pale : source_color = vec4(1.0, 0.89, 0.59, 1.0);

varying vec4 tint;

void vertex() {
	tint = COLOR; // modulate: hit flashes and fades still apply
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.g < 0.002 && c.b > 0.998) {
		c.rgb = c.r < 0.5 ? mix(deep.rgb, mid.rgb, c.r * 2.0) : mix(mid.rgb, pale.rgb, c.r * 2.0 - 1.0);
	}
	COLOR = c * tint;
}
