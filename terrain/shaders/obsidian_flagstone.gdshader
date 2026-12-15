shader_type canvas_item;

uniform float arena_size = 2400.0;
uniform vec2 tile_size = vec2(96.0, 64.0);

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

void fragment() {
	vec2 world_pos = (UV - 0.5) * arena_size;

	// Staggered obsidian ashlar flagstone grid
	float row = floor(world_pos.y / tile_size.y);
	float row_shift = mod(row, 2.0) * (tile_size.x * 0.5);
	vec2 grid_pos = vec2(world_pos.x + row_shift, world_pos.y);
	vec2 cell_id = floor(grid_pos / tile_size);
	vec2 cell_uv = fract(grid_pos / tile_size);

	float tile_rand = hash21(cell_id);
	float tile_rand_b = hash21(cell_id + vec2(17.0, 31.0));

	// Subtle per-tile tonal variation within #16171d .. #232630
	vec3 dark_obsidian = vec3(0.086, 0.090, 0.114);   // ~#16171d
	vec3 mid_obsidian = vec3(0.114, 0.122, 0.153);    // ~#1d1f27
	vec3 light_obsidian = vec3(0.137, 0.149, 0.188);  // ~#232630
	vec3 base_col = mix(dark_obsidian, light_obsidian, tile_rand * 0.85);

	// Low-noise micro stone texture
	float micro = value_noise(world_pos * 0.045) * 0.65 + value_noise(world_pos * 0.14) * 0.35;
	base_col += (micro - 0.5) * 0.018;

	// Crisp subtle bevel on upper-left of each stone + mortar groove
	float edge_x = min(cell_uv.x, 1.0 - cell_uv.x) * tile_size.x;
	float edge_y = min(cell_uv.y, 1.0 - cell_uv.y) * tile_size.y;
	float edge_dist = min(edge_x, edge_y);

	float mortar = 1.0 - smoothstep(1.2, 3.0, edge_dist);
	float top_bevel = (1.0 - smoothstep(2.0, 5.5, cell_uv.y * tile_size.y)) * (1.0 - mortar);
	base_col += vec3(0.014, 0.016, 0.024) * top_bevel;
	base_col = mix(base_col, vec3(0.055, 0.058, 0.078), mortar * 0.72);

	// Sparse hairline cracks across ~24% of tiles
	if (tile_rand_b > 0.76) {
		float slope = (tile_rand - 0.5) * 1.4;
		float offset = (tile_rand_b - 0.88) * 3.0;
		float crack_warp = (value_noise(world_pos * 0.09) - 0.5) * 0.08;
		float crack_dist = abs((cell_uv.y - 0.5) - (cell_uv.x - 0.5) * slope + offset + crack_warp);
		float crack_mask = (1.0 - smoothstep(0.008, 0.024, crack_dist)) * smoothstep(0.08, 0.25, edge_dist / 16.0);
		base_col = mix(base_col, vec3(0.045, 0.048, 0.068), crack_mask * 0.65);
	}

	// Worn cardinal pathways leading from all 4 directions to central ritual plaza
	float path_noise = (value_noise(world_pos * 0.012) - 0.5) * 24.0;
	float horiz_path = 1.0 - smoothstep(68.0, 128.0, abs(world_pos.y) + path_noise);
	float vert_path = 1.0 - smoothstep(72.0, 134.0, abs(world_pos.x) + path_noise);
	float center_plaza = 1.0 - smoothstep(190.0, 290.0, length(world_pos) + path_noise * 0.7);
	float worn_mask = clamp(max(max(horiz_path, vert_path), center_plaza), 0.0, 1.0);
	vec3 worn_col = mix(mid_obsidian, light_obsidian, 0.55) + (micro - 0.5) * 0.010;
	base_col = mix(base_col, worn_col, worn_mask * 0.42);

	// Subtle cool jade-gold ambient tint inside central plaza
	float ritual_tint = 1.0 - smoothstep(150.0, 280.0, length(world_pos));
	base_col = mix(base_col, vec3(0.118, 0.135, 0.155), ritual_tint * 0.25);

	// Darker perimeter vignette near walls
	float edge_box = max(abs(world_pos.x), abs(world_pos.y));
	float vig = smoothstep(820.0, 1200.0, edge_box);
	float corner_vig = smoothstep(1050.0, 1550.0, length(world_pos));
	float total_vig = clamp(vig * 0.75 + corner_vig * 0.35, 0.0, 1.0);
	base_col = mix(base_col, vec3(0.047, 0.051, 0.078), total_vig * 0.78);

	COLOR = vec4(base_col, 1.0);
}
