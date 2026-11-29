// Swaying sea-grass blades (drawn with a MultiMesh). UV.y runs 0 at the root to
// 1 at the tip; the tip sways the most. Each instance's colour tints its blade.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

#include "res://shaders/caustics.gdshaderinc"

uniform vec4 root_color : source_color = vec4(0.25, 0.45, 0.3, 1.0);
uniform vec4 tip_color : source_color = vec4(0.6, 0.85, 0.5, 1.0);
uniform float sway = 0.18;

varying vec3 v_world;
varying float v_h;

void vertex() {
	v_h = UV.y;
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = TIME * 1.3 + root.x * 0.45 + root.z * 0.3;
	float bend = v_h * v_h;
	VERTEX.x += (sin(t) * 0.7 + sin(t * 2.3 + 1.1) * 0.3) * sway * bend;
	VERTEX.z += cos(t * 0.8 + 0.5) * sway * 0.5 * bend;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = mix(root_color.rgb, tip_color.rgb, smoothstep(0.0, 1.0, v_h)) * COLOR.rgb;
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.0;
	// A touch of self-light so the blades never go muddy, plus caustic glints on the tips.
	EMISSION = col * 0.18 + vec3(0.8, 1.0, 1.0) * caustics(v_world, TIME) * 0.12 * v_h;
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += mix(0.55, 1.0, wrap) * ATTENUATION * LIGHT_COLOR / PI;
}
