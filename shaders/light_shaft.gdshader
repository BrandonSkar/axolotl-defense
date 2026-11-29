// A soft slanted sunbeam from the water surface: an additive quad that's
// brightest at the top, fades out toward the sea floor and gently pulses.
// It turns around its own long axis to face the camera, so it reads as a
// beam of light from any angle.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.85, 1.0, 1.0, 1.0);
uniform float intensity = 0.16;
instance uniform float phase = 0.0;

void vertex() {
	vec3 axis = normalize(MODEL_MATRIX[1].xyz);
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 side = cross(axis, CAMERA_POSITION_WORLD - c);
	side = length(side) > 0.0001 ? normalize(side) : normalize(MODEL_MATRIX[0].xyz);
	vec3 n = cross(side, axis);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(axis, 0.0), vec4(n, 0.0), vec4(c, 1.0));
}

void fragment() {
	float across = UV.x;
	// Wavy soft edges so it doesn't look like a cut-out card.
	float wobble = sin(UV.y * 9.0 + TIME * 0.6 + phase) * 0.06;
	float edge = smoothstep(0.0, 0.42 + wobble, across) * smoothstep(1.0, 0.58 + wobble, across);
	float fade = pow(1.0 - UV.y, 1.35) * smoothstep(0.0, 0.12, UV.y);
	float pulse = 0.6 + 0.4 * sin(TIME * 0.5 + phase) * sin(TIME * 0.31 + phase * 1.7);
	ALBEDO = color.rgb * intensity * edge * edge * fade * pulse;
}
