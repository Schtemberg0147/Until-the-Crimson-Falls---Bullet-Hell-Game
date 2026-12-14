shader_type canvas_item;

uniform vec4 violet_color : source_color = vec4(0.545, 0.02, 0.949, 1.0);
uniform vec4 crimson_color : source_color = vec4(0.76, 0.12, 0.32, 1.0);
uniform float effect_strength : hint_range(0.0, 2.0, 0.05) = 1.65;
uniform float phase_offset = 0.0;

void fragment() {
	// DistantEnergy is a textureless ColorRect, so its local UVs are not a reliable viewport map.
	// SCREEN_UV keeps the glow anchors aligned with the 1152x648 background composition.
	float slow_pulse = 0.80 + 0.20 * (0.5 + 0.5 * sin(TIME * 0.58 + phase_offset));
	float faint_flicker = 0.88 + 0.12 * (0.5 + 0.5 * sin(TIME * 1.7 + phase_offset * 1.9));
	float drift = sin(TIME * 0.14 + phase_offset) * 0.014;

	// Low, broad pools of light cling to the distant skyline and ruined ridge.
	vec2 violet_center = vec2(0.505 + drift, 0.405);
	vec2 violet_delta = (SCREEN_UV - violet_center) / vec2(0.17, 0.20);
	float violet_core = 1.0 - smoothstep(0.0, 1.0, dot(violet_delta, violet_delta));
	vec2 violet_halo_delta = (SCREEN_UV - violet_center) / vec2(0.31, 0.30);
	float violet_halo = 1.0 - smoothstep(0.0, 1.0, dot(violet_halo_delta, violet_halo_delta));
	vec2 ridge_delta = (SCREEN_UV - vec2(0.43 - drift * 0.5, 0.53)) / vec2(0.25, 0.10);
	float ridge_glow = 1.0 - smoothstep(0.0, 1.0, dot(ridge_delta, ridge_delta));
	float violet_mask = clamp(violet_core * 0.72 + violet_halo * 0.26 + ridge_glow * 0.18, 0.0, 1.0);
	float violet_amount = violet_mask * (0.055 + slow_pulse * 0.075);

	// A soft, tapered red-violet seam follows the existing distant veil light.
	float seam_x = 0.493 + (SCREEN_UV.y - 0.36) * 0.045 + drift * 0.35;
	float seam_distance = abs(SCREEN_UV.x - seam_x);
	float seam_core = 1.0 - smoothstep(0.0025, 0.012, seam_distance);
	float seam_halo = 1.0 - smoothstep(0.012, 0.052, seam_distance);
	float seam_height = 1.0 - smoothstep(0.12, 0.36, abs(SCREEN_UV.y - 0.36));
	float crimson_mask = (seam_core * 0.28 + seam_halo * 0.72) * seam_height;
	float crimson_amount = crimson_mask * (0.035 + faint_flicker * 0.055);

	float total_amount = clamp((violet_amount + crimson_amount) * effect_strength, 0.0, 0.38);
	vec3 energy_color = (violet_color.rgb * violet_amount + crimson_color.rgb * crimson_amount)
		/ max(violet_amount + crimson_amount, 0.0001);
	COLOR = vec4(energy_color, total_amount);
}
