shader_type canvas_item;

// Ambient life for the flat lobby painting: swaying banners, sparkling crystals, drifting castle fog.
// Regions are in texture UV of main_menu_normal.png / main_menu_endless.png (same layout, 1672x941).

uniform vec4 flag_a = vec4(0.512, 0.125, 0.578, 0.345); // u0, v0, u1, v1: left banner
uniform vec4 flag_b = vec4(0.818, 0.072, 0.892, 0.318); // right banner
uniform vec4 crystal_a = vec4(0.728, 0.648, 0.782, 0.762); // small cluster by the pillar
uniform vec4 crystal_b = vec4(0.838, 0.660, 0.935, 0.862); // big cluster, right
uniform vec4 fog_color : source_color = vec4(0.62, 0.68, 0.80, 1.0);
uniform float fog_alpha = 0.24;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR; // node modulate, so the Endless cross-fade still works
}

float rect_mask(vec2 uv, vec4 r, float soft) {
	vec2 a = smoothstep(r.xy, r.xy + soft, uv);
	vec2 b = vec2(1.0) - smoothstep(r.zw - soft, r.zw, uv);
	return a.x * a.y * b.x * b.y;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

vec2 flag_offset(vec2 uv, vec4 r, float phase) {
	float m = rect_mask(uv, r, 0.012);
	vec2 local = (uv - r.xy) / (r.zw - r.xy);
	// Hangs from the pole along the top: the free bottom end swings most
	float sway = sin(local.y * 9.0 - TIME * 2.4 + phase) + 0.45 * sin(local.y * 17.0 + local.x * 6.0 - TIME * 3.9 + phase * 1.7);
	float free_end = local.y * local.y;
	return vec2(0.0024, 0.0006) * sway * free_end * m;
}

float crystal_mask(vec4 c, vec2 uv) {
	float area = max(rect_mask(uv, crystal_a, 0.008), rect_mask(uv, crystal_b, 0.008));
	float hi = max(c.r, max(c.g, c.b));
	float sat = hi - min(c.r, min(c.g, c.b));
	return area * smoothstep(0.22, 0.45, sat) * smoothstep(0.35, 0.75, hi);
}

void fragment() {
	vec2 uv = UV + flag_offset(UV, flag_a, 0.0) + flag_offset(UV, flag_b, 2.1);
	vec4 col = texture(TEXTURE, uv);

	// Crystals: a slow breathing glow, light shimmering up through the facets, and rare star glints
	float cm = crystal_mask(col, UV);
	float shimmer = smoothstep(0.62, 0.95, vnoise(UV * vec2(150.0, 84.0) + vec2(0.0, TIME * 1.3)));
	float breathe = 0.5 + 0.5 * sin(TIME * 1.6);
	col.rgb += col.rgb * cm * (0.16 * breathe + 0.45 * shimmer);

	vec2 grid = vec2(70.0, 39.0); // ~24 px cells, one candidate glint each
	vec2 cell = floor(UV * grid);
	float h = hash(cell);
	vec2 pt = (cell + 0.3 + 0.4 * vec2(h, hash(cell + 7.3))) / grid;
	vec4 pt_col = texture(TEXTURE, pt);
	float twinkle = pow(max(0.0, sin(TIME * (1.3 + h) + h * 40.0)), 14.0);
	vec2 d = abs(UV - pt) * vec2(1672.0, 941.0);
	float star = exp(-d.x * 0.9) * exp(-d.y * 0.18) + exp(-d.y * 0.9) * exp(-d.x * 0.18);
	col.rgb += mix(pt_col.rgb, vec3(1.0), 0.65) * star * twinkle * crystal_mask(pt_col, pt) * 0.9;

	// Fog: two noise layers drifting opposite ways along the castle's base, thinner over the left floor
	float band = smoothstep(0.50, 0.58, UV.y) * (1.0 - smoothstep(0.66, 0.82, UV.y));
	float side = mix(0.4, 1.0, smoothstep(0.38, 0.55, UV.x));
	float f1 = fbm(vec2(UV.x * 6.0 - TIME * 0.035, UV.y * 15.0));
	float f2 = fbm(vec2(UV.x * 11.0 + TIME * 0.055, UV.y * 24.0 + 3.0));
	float fog = band * side * smoothstep(0.38, 0.82, f1 * 0.6 + f2 * 0.5);
	col.rgb = mix(col.rgb, fog_color.rgb, fog * fog_alpha);

	COLOR = col * v_modulate;
}
