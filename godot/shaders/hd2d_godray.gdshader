shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// 窗户斜射入室内的体积阳光光束（丁达尔斜光柱 + 柔边缘衰减 + 微气流波纹）
uniform vec4 ray_color : source_color = vec4(1.0, 0.85, 0.52, 0.34);
uniform float time_speed = 0.28;

void fragment() {
	// UV.y = 0 为窗户顶端，UV.y = 1 为地面落点
	float vertical_fade = smoothstep(0.0, 0.10, UV.y) * (1.0 - smoothstep(0.28, 1.0, UV.y));
	float side_fade = smoothstep(0.0, 0.24, UV.x) * (1.0 - smoothstep(0.76, 1.0, UV.x));
	// 柔和光柱条纹，营造空气中清晰的丁达尔光束层次
	float streak = 0.72 + 0.28 * sin(UV.x * 20.0 + TIME * time_speed) * cos(UV.x * 8.0 - UV.y * 2.2);
	float core = 0.65 + 0.35 * (1.0 - abs(UV.x - 0.5) * 2.0);
	float alpha = vertical_fade * side_fade * streak * core * ray_color.a;
	ALBEDO = ray_color.rgb * alpha * 1.25;
	ALPHA = alpha;
}
