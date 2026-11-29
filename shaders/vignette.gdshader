// Soft deep-water vignette laid over the 3D view (under the HUD): the corners
// sink into the era's deep colour, which makes the middle feel brighter.
shader_type canvas_item;

uniform vec4 deep : source_color = vec4(0.1, 0.25, 0.35, 1.0);
uniform float strength = 0.42;

void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.25, 1.0);
	float v = smoothstep(0.42, 0.95, length(d));
	COLOR = vec4(deep.rgb, v * strength);
}
