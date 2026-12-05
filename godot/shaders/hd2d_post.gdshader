shader_type canvas_item;

// HD-2D 统一屏幕后期：移轴上下景深虚化 + 亮部柔光 Bloom + 暖冷分离调色 + 精致暗角
// 兼容 gl_compatibility 与 Forward+，中段聚焦带 100% 保持像素锐利
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;

uniform vec2 pixel_grid = vec2(960.0, 540.0);
uniform float pixel_snap : hint_range(0.0, 1.0) = 0.0;
uniform float edge_ink : hint_range(0.0, 0.5) = 0.0;
uniform float focus_center : hint_range(0.0, 1.0) = 0.54;
uniform float focus_band : hint_range(0.05, 0.45) = 0.24;
uniform float top_blur : hint_range(0.0, 8.0) = 1.15;
uniform float bottom_blur : hint_range(0.0, 8.0) = 1.85;
uniform float bloom_threshold : hint_range(0.4, 1.2) = 0.74;
uniform float bloom_strength : hint_range(0.0, 0.9) = 0.26;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.30;
uniform float warmth : hint_range(-0.2, 0.3) = 0.05;
uniform float shadow_blue : hint_range(0.0, 0.25) = 0.06;
uniform float color_contrast : hint_range(0.85, 1.35) = 1.06;

void fragment() {
	vec2 raw_uv = SCREEN_UV;
	// 统一像素网格锁格：让 3D 建模边缘与 Winlu 贴图、像素角色共享同一套硬朗像素格子
	vec2 snap_uv = (floor(raw_uv * pixel_grid) + vec2(0.5)) / pixel_grid;
	vec2 uv = mix(raw_uv, snap_uv, pixel_snap);
	vec2 px = mix(SCREEN_PIXEL_SIZE, 1.0 / pixel_grid, pixel_snap);
	vec3 sharp = texture(screen_texture, uv).rgb;

	// 细腻像素轮廓微压暗（在 3D 物体明暗/色差边界补一丝与 Winlu 一致的复古深棕描边，消除 3D 光滑塑料感）
	if (edge_ink > 0.001) {
		vec3 c_r = texture(screen_texture, uv + vec2(px.x, 0.0)).rgb;
		vec3 c_d = texture(screen_texture, uv + vec2(0.0, px.y)).rgb;
		float diff = max(length(sharp - c_r), length(sharp - c_d));
		float ink = smoothstep(0.14, 0.34, diff) * edge_ink;
		sharp = mix(sharp, sharp * vec3(0.42, 0.36, 0.34), ink);
	}

	// 计算上下移轴散焦权重：中段完全 0（保持角色像素绝对锐利），顶部远景与底部前景双环圆盘散景虚化
	float blur_r = 0.0;
	if (uv.y < focus_center - focus_band) {
		float t = clamp((focus_center - focus_band - uv.y) / max(focus_center - focus_band, 0.001), 0.0, 1.0);
		blur_r = smoothstep(0.0, 1.0, t) * top_blur;
	} else if (uv.y > focus_center + focus_band) {
		float t = clamp((uv.y - (focus_center + focus_band)) / max(1.0 - focus_center - focus_band, 0.001), 0.0, 1.0);
		blur_r = smoothstep(0.0, 1.0, t) * bottom_blur;
	}

	vec3 col = sharp;
	if (blur_r > 0.08) {
		// 12 点双环圆盘散景（Bokeh-style Tilt-Shift）：大半径下丝滑无重影网格，重现《八方旅人》微缩沙盘虚化
		vec3 acc = sharp * 0.16;
		vec2 r1 = px * blur_r * 0.65;
		vec2 r2 = px * blur_r * 1.45;
		// 内环 4 方向
		acc += texture(screen_texture, uv + vec2( r1.x,  0.0)).rgb * 0.09;
		acc += texture(screen_texture, uv + vec2(-r1.x,  0.0)).rgb * 0.09;
		acc += texture(screen_texture, uv + vec2( 0.0,  r1.y)).rgb * 0.09;
		acc += texture(screen_texture, uv + vec2( 0.0, -r1.y)).rgb * 0.09;
		// 外环 8 方向（圆周均匀分布）
		acc += texture(screen_texture, uv + vec2( r2.x,  0.0)).rgb * 0.06;
		acc += texture(screen_texture, uv + vec2(-r2.x,  0.0)).rgb * 0.06;
		acc += texture(screen_texture, uv + vec2( 0.0,  r2.y)).rgb * 0.06;
		acc += texture(screen_texture, uv + vec2( 0.0, -r2.y)).rgb * 0.06;
		vec2 r2d = r2 * 0.7071;
		acc += texture(screen_texture, uv + vec2( r2d.x,  r2d.y)).rgb * 0.06;
		acc += texture(screen_texture, uv + vec2(-r2d.x,  r2d.y)).rgb * 0.06;
		acc += texture(screen_texture, uv + vec2( r2d.x, -r2d.y)).rgb * 0.06;
		acc += texture(screen_texture, uv + vec2(-r2d.x, -r2d.y)).rgb * 0.06;
		col = acc;
	}

	// 轻量亮部暖光 Bloom（让窗光、灯火、炉灶火苗泛出空气晕光）
	if (bloom_strength > 0.001) {
		vec3 b = vec3(0.0);
		vec2 r1 = px * 3.8;
		vec2 r2 = px * 8.5;
		vec3 s0 = texture(screen_texture, uv + vec2( r1.x,  r1.y)).rgb;
		vec3 s1 = texture(screen_texture, uv + vec2(-r1.x,  r1.y)).rgb;
		vec3 s2 = texture(screen_texture, uv + vec2( r1.x, -r1.y)).rgb;
		vec3 s3 = texture(screen_texture, uv + vec2(-r1.x, -r1.y)).rgb;
		vec3 s4 = texture(screen_texture, uv + vec2( r2.x,  0.0 )).rgb;
		vec3 s5 = texture(screen_texture, uv + vec2(-r2.x,  0.0 )).rgb;
		vec3 s6 = texture(screen_texture, uv + vec2( 0.0,   r2.y)).rgb;
		vec3 s7 = texture(screen_texture, uv + vec2( 0.0,  -r2.y)).rgb;
		b += max(s0 - vec3(bloom_threshold), vec3(0.0)) * 0.16;
		b += max(s1 - vec3(bloom_threshold), vec3(0.0)) * 0.16;
		b += max(s2 - vec3(bloom_threshold), vec3(0.0)) * 0.16;
		b += max(s3 - vec3(bloom_threshold), vec3(0.0)) * 0.16;
		b += max(s4 - vec3(bloom_threshold), vec3(0.0)) * 0.09;
		b += max(s5 - vec3(bloom_threshold), vec3(0.0)) * 0.09;
		b += max(s6 - vec3(bloom_threshold), vec3(0.0)) * 0.09;
		b += max(s7 - vec3(bloom_threshold), vec3(0.0)) * 0.09;
		col += b * bloom_strength * vec3(1.10, 0.95, 0.78);
	}

	// 精致 HD-2D 暗部冷青蓝 + 亮部琥珀暖金分离调色（把不同零件焊成一个复古世界）
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	vec3 shadow_tint = vec3(1.0 - shadow_blue, 1.0 - shadow_blue * 0.65, 1.0 + shadow_blue);
	vec3 high_tint = vec3(1.0 + warmth, 1.0 + warmth * 0.35, 1.0 - warmth * 0.85);
	col *= mix(shadow_tint, high_tint, smoothstep(0.10, 0.76, luma));
	// 柔和电影对比度曲线
	col = clamp((col - 0.5) * color_contrast + 0.5, 0.0, 1.0);

	// 四周柔暖暗角
	vec2 d = (uv - vec2(0.5)) * vec2(1.18, 1.05);
	float vig = 1.0 - smoothstep(0.32, 0.88, length(d)) * vignette_strength;
	col *= vig;

	COLOR = vec4(col, 1.0);
}
