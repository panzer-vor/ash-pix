shader_type canvas_item;

// 像素风 8 邻域呼吸描边着色器（借鉴开源 ShaderV Outline，严格按 TEXTURE_PIXEL_SIZE 对齐像素不糊边）
// 用法：瞄准锁定敌人（暖金）、中毒异常（毒绿）、精英单位（暗红）
uniform vec4 outline_color : source_color = vec4(1.0, 0.88, 0.44, 0.96);
uniform float outline_px : hint_range(0.0, 3.0) = 1.0;
uniform float pulse_speed : hint_range(0.0, 12.0) = 5.5;
uniform float pulse_min : hint_range(0.0, 1.0) = 0.52;
uniform float inner_tint : hint_range(0.0, 0.4) = 0.08;

void fragment() {
	vec4 src = texture(TEXTURE, UV) * COLOR;
	float pulse = mix(pulse_min, 1.0, 0.5 + 0.5 * sin(TIME * pulse_speed));

	if (src.a > 0.15) {
		// 本体叠加轻微呼吸受光，强化锁定存在感
		COLOR = vec4(mix(src.rgb, outline_color.rgb, inner_tint * pulse), src.a);
	} else if (outline_px > 0.01) {
		vec2 step_uv = TEXTURE_PIXEL_SIZE * outline_px;
		float max_a = 0.0;
		max_a = max(max_a, texture(TEXTURE, UV + vec2( step_uv.x,  0.0)).a);
		max_a = max(max_a, texture(TEXTURE, UV + vec2(-step_uv.x,  0.0)).a);
		max_a = max(max_a, texture(TEXTURE, UV + vec2( 0.0,  step_uv.y)).a);
		max_a = max(max_a, texture(TEXTURE, UV + vec2( 0.0, -step_uv.y)).a);
		max_a = max(max_a, texture(TEXTURE, UV + vec2( step_uv.x,  step_uv.y)).a);
		max_a = max(max_a, texture(TEXTURE, UV + vec2(-step_uv.x,  step_uv.y)).a);
		max_a = max(max_a, texture(TEXTURE, UV + vec2( step_uv.x, -step_uv.y)).a);
		max_a = max(max_a, texture(TEXTURE, UV + vec2(-step_uv.x, -step_uv.y)).a);
		if (max_a > 0.25) {
			COLOR = vec4(outline_color.rgb, outline_color.a * pulse);
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		COLOR = src;
	}
}
