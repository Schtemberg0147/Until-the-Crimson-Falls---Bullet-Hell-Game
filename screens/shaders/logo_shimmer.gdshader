shader_type canvas_item;

uniform vec4 shimmer_color : source_color = vec4(0.718, 0.478, 1.0, 1.0);
uniform float shimmer_intensity : hint_range(0.0, 0.5, 0.01) = 0.2;
uniform float sweep_speed : hint_range(0.1, 2.0, 0.05) = 0.75;
uniform float sweep_width : hint_range(0.01, 0.2, 0.005) = 0.055;
uniform float repeat_interval : hint_range(4.0, 20.0, 0.5) = 11.0;
uniform float initial_delay : hint_range(0.0, 8.0, 0.1) = 2.0;

void fragment() {
	vec4 logo = texture(TEXTURE, UV) * COLOR;
	float cycle_time = mod(TIME, max(repeat_interval, 0.1));
	float elapsed = cycle_time - initial_delay;
	float sweep_distance = 1.5;
	float sweep_duration = sweep_distance / max(sweep_speed, 0.01);
	float in_window = step(0.0, elapsed) * step(elapsed, sweep_duration);
	float fade_in = smoothstep(0.0, 0.18, elapsed);
	float fade_out = 1.0 - smoothstep(sweep_duration - 0.24, sweep_duration, elapsed);
	float envelope = in_window * fade_in * fade_out;

	// Project UV diagonally so a narrow soft band sweeps from the logo's upper left to lower right.
	float diagonal_uv = UV.x + UV.y * 0.5;
	float sweep_center = -0.2 + elapsed * sweep_speed;
	float distance_from_sweep = abs(diagonal_uv - sweep_center);
	float core = exp(-pow(distance_from_sweep / max(sweep_width, 0.001), 2.0));
	float soft_halo = exp(-pow(distance_from_sweep / max(sweep_width * 2.8, 0.002), 2.0));
	float shimmer = clamp(core + soft_halo * 0.16, 0.0, 1.0) * envelope * logo.a;
	vec3 light_color = mix(shimmer_color.rgb, vec3(1.0), core * 0.45);
	COLOR = vec4(min(logo.rgb + light_color * shimmer_intensity * shimmer, vec3(1.0)), logo.a);
}
