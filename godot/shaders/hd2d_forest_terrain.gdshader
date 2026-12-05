shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// HD-2D 野外森林 3D 地形着色器：
// 世界空间严格 Nearest 像素采样 + 像素阶梯边缘混合（草地/泥路/林下松针/溪床鹅卵石）+ 悬崖坡度自动显岩
uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D litter_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D pebble_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D splat_tex : filter_linear, repeat_disable;

uniform vec2 world_min = vec2(-22.0, -17.0);
uniform vec2 world_size = vec2(44.0, 34.0);
uniform float tile_meters = 1.65;
uniform float pixel_step_edge = 1.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 tile_uv = v_world_pos.xz / tile_meters;
	// 对齐 64px 贴图格子计算像素级抖动阈值，让路缘过渡呈现手工点绘像素边缘而非糊渐变
	vec2 px_cell = floor(v_world_pos.xz * 26.0);
	float dither = hash21(px_cell);

	vec2 splat_uv = clamp((v_world_pos.xz - world_min) / world_size, vec2(0.0), vec2(1.0));
	vec4 w = texture(splat_tex, splat_uv);

	vec3 c_grass = texture(grass_tex, tile_uv).rgb;
	vec3 c_dirt = texture(dirt_tex, tile_uv).rgb;
	vec3 c_litter = texture(litter_tex, tile_uv).rgb;
	vec3 c_pebble = texture(pebble_tex, tile_uv).rgb;

	// 低频大尺度草地色差变化（避免大面积重复单调）
	float macro = sin(v_world_pos.x * 0.24) * cos(v_world_pos.z * 0.21) * 0.08
	            + sin((v_world_pos.x + v_world_pos.z) * 0.13) * 0.05;
	c_grass *= vec3(1.0 + macro * 0.7, 1.0 + macro, 1.0 - macro * 0.5);

	// R: 泥土小径（带像素阶梯柔边 + 路肩微压暗描边）
	float path_w = w.r;
	float path_mask = mix(
		smoothstep(0.28, 0.72, path_w),
		step(0.42, path_w + (dither - 0.5) * 0.34),
		pixel_step_edge * 0.75
	);
	// 路肩浅草过渡压暗，让泥土路像嵌入林地一样扎实
	float shoulder = smoothstep(0.16, 0.44, path_w) * (1.0 - smoothstep(0.46, 0.74, path_w));

	// G: 树荫松针枯叶层
	float litter_mask = mix(
		smoothstep(0.25, 0.75, w.g),
		step(0.45, w.g + (dither - 0.5) * 0.38),
		pixel_step_edge * 0.65
	);

	// B: 溪岸湿泥鹅卵石
	float pebble_mask = smoothstep(0.22, 0.78, w.b);

	vec3 col = mix(c_grass, c_litter, litter_mask * 0.88);
	col = mix(col, c_dirt, path_mask);
	col *= (1.0 - shoulder * 0.14);
	col = mix(col, c_pebble, pebble_mask);

	// 坡度较陡处自动泛出泥岩质感
	float slope = 1.0 - clamp(v_world_norm.y, 0.0, 1.0);
	float rock_m = smoothstep(0.18, 0.48, slope);
	col = mix(col, vec3(0.32, 0.26, 0.20), rock_m * 0.85);

	// A: 预烘焙柔和树冠大环境 AO（让密林深处自然沉稳、林间空地明朗通透）
	col *= mix(0.68, 1.05, w.a);

	// 水下浸湿变暗与低粗糙度
	float wet = smoothstep(0.05, -0.25, v_world_pos.y);
	col *= mix(1.0, 0.62, wet);

	ALBEDO = col;
	ROUGHNESS = mix(0.93, 0.42, wet);
	SPECULAR = mix(0.08, 0.30, wet);
}
