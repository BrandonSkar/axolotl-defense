// Tiny billboard sprites for effects, drawn as shapes with a navy outline:
//   shape 0 = water droplet, 1 = heart, 2 = sparkle, 3 = music note, 4 = star, 5 = soft dot.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(0.137, 0.149, 0.31, 1.0);
instance uniform vec4 tint : source_color = vec4(0.6, 0.9, 1.0, 1.0);
instance uniform float shape = 0.0;
instance uniform float opacity = 1.0;
instance uniform float spin = 0.0;

void vertex() {
	vec3 sx = INV_VIEW_MATRIX[0].xyz * length(MODEL_MATRIX[0].xyz);
	vec3 sy = INV_VIEW_MATRIX[1].xyz * length(MODEL_MATRIX[1].xyz);
	vec3 sz = INV_VIEW_MATRIX[2].xyz * length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(sx, 0.0), vec4(sy, 0.0), vec4(sz, 0.0), MODEL_MATRIX[3]);
}

float dot2(vec2 v) { return dot(v, v); }

float sd_heart(vec2 p) {
	p.x = abs(p.x);
	if (p.y + p.x > 1.0) {
		return sqrt(dot2(p - vec2(0.25, 0.75))) - sqrt(2.0) / 4.0;
	}
	return sqrt(min(dot2(p - vec2(0.0, 1.0)), dot2(p - 0.5 * max(p.x + p.y, 0.0)))) * sign(p.x - p.y);
}

float sd_star(vec2 p, float r, float sharp) {
	// Rounded 4-point sparkle.
	vec2 q = abs(p);
	return pow(pow(q.x, sharp) + pow(q.y, sharp), 1.0 / sharp) - r;
}

float sd_star5(vec2 p, float r, float rf) {
	const vec2 k1 = vec2(0.809016994375, -0.587785252292);
	const vec2 k2 = vec2(-k1.x, k1.y);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);   // -1..1, y up
	float c = cos(spin);
	float s = sin(spin);
	p = mat2(vec2(c, s), vec2(-s, c)) * p;
	float d;
	int k = int(shape + 0.5);
	if (k == 0) {
		// Teardrop: a circle that narrows to a point at the top.
		vec2 q = p - vec2(0.0, -0.2);
		float r = 0.55 * (1.0 - smoothstep(-0.3, 1.05, q.y) * 0.95);
		d = length(vec2(q.x, max(q.y, 0.0) * 0.6 + min(q.y, 0.0))) - r;
	} else if (k == 1) {
		d = sd_heart(p * 1.25 + vec2(0.0, 0.6)) / 1.25;
	} else if (k == 2) {
		d = sd_star(p, 0.55, 0.5) * 0.6;
	} else if (k == 3) {
		// Eighth note: head + stem + flag.
		float head = length((p - vec2(-0.2, -0.45)) * vec2(1.0, 1.35)) - 0.3;
		vec2 sp = p - vec2(0.06, 0.12);
		float stem = max(abs(sp.x) - 0.07, abs(sp.y) - 0.6);
		vec2 fp = p - vec2(0.3, 0.55);
		float flag = length(fp * vec2(1.0, 1.8)) - 0.25;
		d = min(min(head, stem), flag);
	} else if (k == 4) {
		d = sd_star5(p, 0.85, 0.45);
	} else {
		d = length(p) - 0.7;
	}
	float aa = max(fwidth(d), 0.002);
	float outer = 1.0 - smoothstep(-aa, aa, d - 0.12);
	float inner = 1.0 - smoothstep(-aa, aa, d);
	vec3 col = tint.rgb;
	// Little shine in the top-left.
	float shine = 1.0 - smoothstep(0.0, 0.18, length(p - vec2(-0.2, 0.15)));
	col = mix(col, vec3(1.0), shine * 0.65 * inner);
	if (k == 5) {
		// Soft dot: no outline, fades at the edge.
		ALBEDO = tint.rgb;
		ALPHA = (1.0 - smoothstep(0.0, 0.7, length(p))) * opacity * tint.a;
	} else {
		ALBEDO = mix(outline_color.rgb, col, inner);
		ALPHA = outer * opacity * tint.a;
	}
}
