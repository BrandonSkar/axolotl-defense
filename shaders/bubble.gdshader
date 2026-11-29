// See-through soap-bubble look: clear in the middle, bright at the edges.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform vec4 tint : source_color = vec4(0.62, 0.93, 1.0, 1.0);
uniform vec4 edge : source_color = vec4(0.96, 0.86, 1.0, 1.0);
uniform float base_alpha : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(tint.rgb, edge.rgb, f);
	ALPHA = clamp(base_alpha + f * 0.75, 0.0, 1.0);
}
