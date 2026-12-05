shader_type canvas_item;
render_mode blend_add;

// 像素阶梯闪卡流光着色器（借鉴《小丑牌》与开源 ShaderV Shine，全 GPU 驱动、零 CPU 帧开销）
// 用法：叠在特殊卡牌（消耗牌/高阶牌）或选中高亮卡的顶层 ColorRect 上
uniform vec4 foil_color : source_color = vec4(1.0, 0.92, 0.66, 1.0);
uniform float pixel_steps : hint_range(8.0, 64.0) = 28.0;
uniform float speed : hint_range(0.1, 3.0) = 0.65;
uniform float pause_ratio : hint_range(1.0, 6.0) = 2.6;
uniform float band_width : hint_range(0.04, 0.35) = 0.14;
uniform float intensity : hint_range(0.0, 0.8) = 0.28;
uniform float phase_offset : hint_range(0.0, 10.0) = 0.0;

void fragment() {
	// 像素化 UV，使扫光边缘呈利落像素阶梯而非糊状线性渐变
	vec2 puv = floor(UV * pixel_steps) / pixel_steps;
	float cycle = fract((TIME * speed + phase_offset) / pause_ratio) * pause_ratio;
	if (cycle > 1.35) {
		COLOR = vec4(0.0);
	} else {
		float diag = puv.x * 0.78 + puv.y * 0.62;
		float sweep = mix(-band_width, 1.45 + band_width, clamp(cycle / 1.35, 0.0, 1.0));
		float dist = abs(diag - sweep);
		float main_band = step(dist, band_width) * (1.0 - dist / band_width);
		float thin_band = step(abs(diag - (sweep - band_width * 1.15)), band_width * 0.32) * 0.55;
		float glow = clamp(main_band + thin_band, 0.0, 1.0) * intensity;
		COLOR = vec4(foil_color.rgb, glow * foil_color.a);
	}
}
