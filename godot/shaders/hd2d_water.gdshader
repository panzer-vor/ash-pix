shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

// HD-2D 森林溪潭水体着色器 v2（清澈翡翠水体 + 精致纤细岸边水纹 + 细腻阳光金鳞，彻底去除过白边缘）
uniform vec3 shallow_color : source_color = vec3(0.14, 0.42, 0.38);
uniform vec3 deep_color : source_color = vec3(0.05, 0.16, 0.22);
uniform vec3 foam_color : source_color = vec3(0.76, 0.90, 0.86);
uniform vec3 sparkle_color : source_color = vec3(1.0, 0.92, 0.68);
uniform float water_alpha : hint_range(0.4, 0.96) = 0.84;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec2 pond_center = vec2(-1.6, 5.4);
uniform vec2 pond_radii = vec2(4.6, 2.65);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wp.x * 2.2 + TIME * 1.7) * 0.010 + cos(wp.z * 2.6 - TIME * 1.4) * 0.008;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// 像素化采样坐标，保持清脆 HD-2D 像素波纹
	vec2 p = floor(v_world_pos.xz * 26.0) / 26.0;

	vec2 rel = (v_world_pos.xz - pond_center) / pond_radii;
	float ang = atan(rel.y, rel.x);
	float edge_noise = sin(ang * 5.0 + 0.6) * 0.065 + cos(ang * 3.0) * 0.045;
	float dist = length(rel) + edge_noise;

	// 柔和流动水波纹
	float w1 = sin(p.x * 4.8 + p.y * 2.2 + TIME * 1.6);
	float w2 = cos(p.x * 2.9 - p.y * 5.8 - TIME * 1.3);
	float ripple = (w1 + w2) * 0.5;

	float depth_t = clamp(1.0 - dist, 0.0, 1.0);
	vec3 base_col = mix(shallow_color, deep_color, smoothstep(0.08, 0.68, depth_t));
	base_col = mix(base_col, base_col * vec3(0.48, 0.64, 1.05), night_factor);

	// 仅保留极纤细优雅的两道像素浅水涟漪环（绝不糊成大片纯白！）
	float d_wave = dist + ripple * 0.024;
	float inner_ring = smoothstep(0.76, 0.80, d_wave) * (1.0 - smoothstep(0.80, 0.84, d_wave));
	float shore_line = smoothstep(0.87, 0.91, d_wave) * (1.0 - smoothstep(0.93, 0.98, d_wave));
	float foam = clamp(shore_line * 0.62 + inner_ring * 0.24, 0.0, 0.72);

	// 细腻稀疏的阳光金鳞高光（更小巧精致）
	float cell_rand = hash21(floor(v_world_pos.xz * 28.0));
	float twinkle = sin(TIME * 2.9 + cell_rand * 31.0 + ripple * 2.2);
	float sparkle = step(0.965, twinkle) * step(0.45, ripple + 0.5) * smoothstep(0.86, 0.60, dist);

	// 微妙水波亮暗层次
	vec3 col = mix(base_col, base_col * 1.16, smoothstep(0.28, 0.70, ripple));
	col = mix(col, foam_color, foam * mix(0.68, 0.30, night_factor));

	// 最外沿平滑消融进湿地鹅卵石岸边，零硬边！
	float edge_fade = 1.0 - smoothstep(0.92, 1.02, dist);

	ALBEDO = col;
	EMISSION = sparkle_color * sparkle * mix(0.75, 0.18, night_factor);
	ROUGHNESS = mix(0.16, 0.36, foam);
	SPECULAR = 0.55;
	ALPHA = clamp(mix(water_alpha, 0.90, foam) * edge_fade, 0.0, 0.92);
}
