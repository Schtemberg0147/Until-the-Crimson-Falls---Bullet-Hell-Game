shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform vec2 u_rect_origin = vec2(0.0, 0.0);
uniform vec2 u_rect_size = vec2(1600.0, 1000.0);
uniform vec2 u_player_pos = vec2(0.0, 0.0);
uniform float u_vision_radius = 394.0;
uniform vec4 u_fog_color : source_color = vec4(0.015, 0.018, 0.028, 0.90);
uniform float u_fog_opacity = 1.0;
uniform float u_time = 0.0;
uniform int u_pocket_count = 0;
uniform vec4 u_pockets[16];
uniform bool u_fast_mode = false;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
	float n = 0.0;
	n += 0.65 * value_noise(p);
	n += 0.35 * value_noise(p * 2.11 + vec2(17.1, 31.7));
	return n;
}

void fragment() {
	vec2 world_pos = u_rect_origin + UV * u_rect_size;

	// Swirling obsidian mist (single-octave fast path on Web/mobile to cut fillrate ~4x)
	float smoke = 0.5;
	if (u_fast_mode) {
		smoke = value_noise(world_pos * 0.0062 + vec2(u_time * 0.14, -u_time * 0.09));
	} else {
		float n1 = fbm2(world_pos * 0.0052 + vec2(u_time * 0.16, -u_time * 0.10));
		float n2 = fbm2(world_pos * 0.0092 + vec2(-u_time * 0.12, u_time * 0.08) + vec2(6.4, 12.1));
		smoke = n1 * 0.60 + n2 * 0.40;
	}

	// Two-stage player spotlight cutout: lower-opacity near-player mist -> deep outer shroud
	float dist_player = distance(world_pos, u_player_pos);
	float warp = (smoke - 0.5) * (u_vision_radius * 0.36);
	float d_warped = dist_player + warp;
	float near_mist = smoothstep(u_vision_radius * 0.78, u_vision_radius * 1.32, d_warped) * 0.42;
	float far_shroud = smoothstep(u_vision_radius * 1.25, u_vision_radius * 1.92, d_warped) * 0.58;
	float fog_factor = clamp(near_mist + far_shroud, 0.0, 1.0);

	// Secondary dynamic light pockets (Sanctum Crystals, Seraphim Pods, Healing Crystals, Wisps)
	int max_pockets = u_fast_mode ? min(u_pocket_count, 4) : u_pocket_count;
	for (int i = 0; i < 16; i++) {
		if (i >= max_pockets) {
			break;
		}
		vec4 pkt = u_pockets[i];
		float r = max(pkt.z, 1.0);
		vec2 diff = world_pos - pkt.xy;
		float max_r = r * 1.45;
		float d_sq = dot(diff, diff);
		if (d_sq >= max_r * max_r) {
			continue;
		}
		float d = sqrt(d_sq);
		float p_warp = (smoke - 0.5) * (r * 0.34);
		float clear_amt = 1.0 - smoothstep(r * 0.42, r * 1.12, d + p_warp);
		fog_factor *= (1.0 - clear_amt * clamp(pkt.w, 0.0, 1.0));
	}

	// Rich smoky cloud billowing inside the outer fog shroud
	float wisp_shade = mix(0.86, 1.08, smoke);
	vec3 mist_tint = mix(u_fog_color.rgb, u_fog_color.rgb + vec3(0.035, 0.042, 0.058), smoothstep(0.45, 0.85, smoke));
	float alpha = clamp(fog_factor * wisp_shade, 0.0, 1.0) * u_fog_color.a * clamp(u_fog_opacity, 0.0, 1.0);
	COLOR = vec4(mist_tint, alpha);
}
