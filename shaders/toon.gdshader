// Soft toon shading for every cute thing in the game:
// two-tone light ramp with a tinted (not grey) shadow, a velvety rim glow,
// a small glossy "vinyl toy" highlight and dancing underwater caustics on
// every sunlit, upward-facing surface. `sand_detail` adds soft patches and
// ripples (for the sea floor).
shader_type spatial;
render_mode cull_back;

#include "res://shaders/caustics.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
// Multiply albedo by the mesh's vertex colours (used for blush, gill tips, toy props).
uniform bool use_vertex_color = false;
// Multiplier applied on the shadowed side. Warm purple keeps pinks looking juicy.
uniform vec4 shade_color : source_color = vec4(0.78, 0.6, 0.76, 1.0);
uniform float shade_threshold : hint_range(-1.0, 1.0) = 0.0;
uniform float shade_softness : hint_range(0.001, 1.0) = 0.22;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.98, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float gloss : hint_range(0.0, 1.0) = 0.3;
uniform float gloss_size : hint_range(0.0, 1.0) = 0.35;
// Underwater caustics: brightness and colour of the light web.
uniform float caustic_strength : hint_range(0.0, 2.0) = 0.42;
uniform vec4 caustic_color : source_color = vec4(0.9, 1.0, 1.0, 1.0);
// 0 = plain material, 1 = sea-floor sand (noise patches + ripples).
uniform float sand_detail : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world;
varying vec3 v_wnormal;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = albedo.rgb;
	if (use_vertex_color) {
		base *= srgb_to_linear(COLOR.rgb);
	}
	if (sand_detail > 0.0) {
		vec2 w = v_world.xz;
		float patches = value_noise(w * 0.35) * 0.65 + value_noise(w * 1.3) * 0.35;
		float ripple = sin(dot(w, vec2(0.95, 0.35)) * 3.1 + patches * 5.0);
		ripple = smoothstep(0.55, 1.0, ripple);
		base *= mix(1.0, mix(0.8, 1.04, patches) * (1.0 + ripple * 0.06), sand_detail);
	}
	ALBEDO = base;
	ROUGHNESS = 0.8;
	SPECULAR = 0.0;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = rim_color.rgb * rim * rim_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, ndl);
	lit *= ATTENUATION;
	vec3 ramp = mix(shade_color.rgb, vec3(1.0), lit);
	DIFFUSE_LIGHT += ramp * LIGHT_COLOR / PI;

	// Caustics only where sunlight actually lands (not in shadows), mostly on tops.
	float up = smoothstep(-0.1, 0.8, v_wnormal.y);
	if (caustic_strength > 0.0 && up * lit > 0.001) {
		float c = caustics(v_world, TIME);
		DIFFUSE_LIGHT += caustic_color.rgb * c * caustic_strength * up * lit * LIGHT_COLOR / PI;
	}

	vec3 h = normalize(LIGHT + VIEW);
	float spec = pow(clamp(dot(NORMAL, h), 0.0, 1.0), mix(400.0, 30.0, gloss_size));
	spec = smoothstep(0.45, 0.55, spec) * gloss * ATTENUATION;
	SPECULAR_LIGHT += spec * LIGHT_COLOR / PI;
}
