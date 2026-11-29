// Floating pill-shaped health bar (billboard). Everything per-unit comes in as
// instance uniforms, so every bar in the battle shares one material.
//   fill: 0..1 health, lag: trailing "damage" chunk, shield: bubble-shield overlay,
//   shimmer: 0..1 mint regeneration glow with a moving sparkle band.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(0.137, 0.149, 0.31, 1.0);
uniform vec4 back_color : source_color = vec4(0.2, 0.21, 0.4, 0.75);
uniform vec4 lag_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform vec4 mint_color : source_color = vec4(0.58, 1.0, 0.8, 1.0);
uniform vec4 shield_color : source_color = vec4(0.62, 0.93, 1.0, 1.0);
uniform float border = 0.2;

instance uniform float fill = 1.0;
instance uniform float lag = 1.0;
instance uniform float shield = 0.0;
instance uniform float shimmer = 0.0;
instance uniform float opacity = 1.0;
instance uniform float aspect = 5.0;
instance uniform vec4 fill_color : source_color = vec4(0.47, 0.93, 0.7, 1.0);

void vertex() {
	// Face the camera but keep the node's own scale.
	vec3 sx = INV_VIEW_MATRIX[0].xyz * length(MODEL_MATRIX[0].xyz);
	vec3 sy = INV_VIEW_MATRIX[1].xyz * length(MODEL_MATRIX[1].xyz);
	vec3 sz = INV_VIEW_MATRIX[2].xyz * length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(sx, 0.0), vec4(sy, 0.0), vec4(sz, 0.0), MODEL_MATRIX[3]);
}

float pill(vec2 p, vec2 half_size) {
	float r = half_size.y;
	vec2 q = abs(p) - vec2(half_size.x - r, 0.0);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	vec2 half_size = vec2(aspect * 0.5, 0.5);
	float d = pill(p, half_size);
	float aa = max(fwidth(d), 0.001);
	float outer = 1.0 - smoothstep(-aa, aa, d);
	float inner = 1.0 - smoothstep(-aa, aa, d + border);

	float inner_half = half_size.x - border;
	float x = clamp((p.x + inner_half) / (2.0 * inner_half), 0.0, 1.0);

	vec3 col = back_color.rgb;
	float a = back_color.a;
	if (x < lag) {
		col = lag_color.rgb;
		a = 1.0;
	}
	if (x < fill) {
		vec3 fc = fill_color.rgb;
		if (shimmer > 0.0) {
			fc = mix(fc, mint_color.rgb, shimmer * 0.75);
			float band = fract(x * 0.9 - TIME * 1.4 + UV.y * 0.35);
			float glint = smoothstep(0.82, 0.92, band) * (1.0 - smoothstep(0.92, 1.0, band));
			fc += vec3(glint * 0.8 * shimmer);
			fc *= 1.0 + 0.12 * sin(TIME * 9.0) * shimmer;
		}
		col = fc;
		a = 1.0;
	}
	// Glossy top half.
	col = mix(col, vec3(1.0), smoothstep(0.0, -0.3, p.y) * 0.28);
	if (shield > 0.0 && x < shield) {
		col = mix(col, shield_color.rgb, 0.55);
	}
	vec3 final_col = mix(outline_color.rgb, col, inner);
	ALBEDO = final_col;
	ALPHA = outer * mix(outline_color.a, a, inner) * opacity;
}
