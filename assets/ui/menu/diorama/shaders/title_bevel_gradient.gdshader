shader_type canvas_item;

uniform float label_height_px : hint_range(8.0, 128.0) = 38.0;
uniform float endless_blend : hint_range(0.0, 1.0) = 0.0;
uniform vec4 top_gold : source_color = vec4(0.98, 0.90, 0.62, 1.0);
uniform vec4 mid_bronze : source_color = vec4(0.84, 0.65, 0.36, 1.0);
uniform vec4 bot_crimson : source_color = vec4(0.68, 0.16, 0.21, 1.0);

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 col = tex * COLOR;

	// Only shade the bright glyph fill; keep dark outline & shadow passes intact
	float is_glyph_fill = step(0.55, COLOR.r) * step(0.45, COLOR.g);
	float t = clamp(v_local_y / max(label_height_px, 1.0), 0.0, 1.0);

	// Antique gold top bevel -> warm bronze mid -> deep crimson chiseled base
	vec3 grad = mix(top_gold.rgb, mid_bronze.rgb, smoothstep(0.08, 0.48, t));
	grad = mix(grad, bot_crimson.rgb, smoothstep(0.48, 0.92, t));
	// Sharp top metallic ridge highlight
	grad += vec3(0.14, 0.12, 0.06) * (1.0 - smoothstep(0.0, 0.22, t));
	// Endless mode shifts deeper crimson-gold
	grad = mix(grad, grad * vec3(1.06, 0.74, 0.72), endless_blend * 0.65);

	col.rgb = mix(col.rgb, grad * tex.rgb, is_glyph_fill);
	COLOR = col;
}
