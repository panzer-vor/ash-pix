shader_type canvas_item;
render_mode blend_add;

// 源自 Godot Shaders 开源「Shine sweep for items and UI」，适配纯叠层微光扫过
// 通过 progress（-0.3 到 1.3）控制一次从左下到右上的轻盈流光
uniform vec4 shine_color : source_color = vec4(1.0, 0.94, 0.78, 1.0);
uniform float progress : hint_range(-0.5, 1.5) = -0.5;
uniform float width : hint_range(0.02, 0.5) = 0.22;
uniform float angle : hint_range(-1.57, 1.57) = 0.55;
uniform float intensity : hint_range(0.0, 1.0) = 0.32;

void fragment() {
	float ca = cos(angle);
	float sa = sin(angle);
	float d = UV.x * ca + UV.y * sa;
	float dmin = min(0.0, ca) + min(0.0, sa);
	float dmax = max(0.0, ca) + max(0.0, sa);
	float center = mix(dmin - width, dmax + width, progress);
	float dist = abs(d - center);
	// 柔和边缘 + 中心高亮核心，偏 HD-2D 细腻微光
	float soft = 1.0 - smoothstep(0.0, width, dist);
	float core = 1.0 - smoothstep(0.0, width * 0.28, dist);
	float glow = (soft * 0.55 + core * 0.45) * intensity;
	COLOR = vec4(shine_color.rgb, glow * shine_color.a);
}
