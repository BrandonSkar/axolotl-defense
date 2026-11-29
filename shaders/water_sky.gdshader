// Open water all around: deep blue below the horizon, brightening toward the
// sunlit surface far overhead, with light rippling across it.
shader_type sky;

uniform vec4 deep : source_color = vec4(0.12, 0.2, 0.45, 1.0);
uniform vec4 water : source_color = vec4(0.3, 0.55, 0.8, 1.0);
uniform vec4 surface : source_color = vec4(0.75, 0.95, 1.0, 1.0);

void sky() {
	float y = EYEDIR.y;
	vec3 col = mix(water.rgb, deep.rgb, smoothstep(0.0, -0.6, y));
	col = mix(col, surface.rgb, smoothstep(0.1, 1.0, y) * 0.85);
	// Ripples of light on the underside of the surface.
	vec2 p = EYEDIR.xz / max(y, 0.15) * 6.0;
	float rip = sin(p.x * 1.7 + TIME * 0.6) * sin(p.y * 1.3 - TIME * 0.45) + 0.5 * sin((p.x + p.y) * 2.3 + TIME * 0.8);
	col += surface.rgb * smoothstep(0.35, 1.0, y) * smoothstep(0.6, 1.4, rip) * 0.18;
	COLOR = col;
}
