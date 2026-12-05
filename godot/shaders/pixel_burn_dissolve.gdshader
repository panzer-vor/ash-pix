shader_type canvas_item;

// 像素风消耗牌灼烧溶解着色器（借鉴开源 ShaderV Burn/Dissolve 思路，适配 640×360 像素 HD-2D）
// 用法：挂在消耗牌根节点（子节点设 use_parent_material = true），驱动 dissolve 从 0.0 -> 1.0
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float pixel_grid : hint_range(8.0, 64.0) = 26.0;
uniform float edge_width : hint_range(0.02, 0.25) = 0.13;
uniform vec4 burn_outer_color : source_color = vec4(0.95, 0.34, 0.12, 1.0);
uniform vec4 burn_inner_color : source_color = vec4(1.0, 0.88, 0.42, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec4 base_col = texture(TEXTURE, UV) * COLOR;
	if (dissolve <= 0.001) {
		COLOR = base_col;
	} else {
		// 将噪声坐标像素化，并叠加自底向上的燃烧倾向
		vec2 cell = floor(UV * pixel_grid);
		float n = value_noise(cell * 0.45) * 0.72 + hash21(cell) * 0.28;
		float upward_bias = (1.0 - UV.y) * 0.28;
		float mask = clamp(n * 0.82 + upward_bias, 0.0, 1.0);
		float threshold = dissolve * (1.0 + edge_width);

		if (mask < threshold - edge_width) {
			discard;
		} else if (mask < threshold) {
			// 双层像素焰边：外圈炽橙红、内圈亮金白
			float edge_t = (mask - (threshold - edge_width)) / max(edge_width, 0.001);
			vec3 flame = mix(burn_outer_color.rgb, burn_inner_color.rgb, step(0.48, edge_t));
			COLOR = vec4(flame, base_col.a);
		} else {
			// 临近焰边微微烤焦变暗
			float scorch = smoothstep(threshold, threshold + edge_width * 0.7, mask);
			COLOR = vec4(mix(base_col.rgb * 0.45, base_col.rgb, scorch), base_col.a);
		}
	}
}
