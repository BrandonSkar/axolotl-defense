// Shared underwater helpers: an animated caustic light web (tiles seamlessly
// in world space) and soft value noise for sand detail.

// Bright, wobbly web of focused sunlight. p is in world units; returns 0..~1.2.
float caustic_web(vec2 p, float t) {
	p = mod(p * 0.85, 6.28318) - 250.0;
	vec2 i = p;
	float c = 1.0;
	float inten = 0.005;
	for (int n = 0; n < 4; n++) {
		float tt = t * (1.0 - (3.5 / float(n + 1)));
		i = p + vec2(cos(tt - i.x) + sin(tt + i.y), sin(tt - i.y) + cos(tt + i.x));
		c += 1.0 / length(vec2(p.x / (sin(i.x + tt) / inten), p.y / (cos(i.y + tt) / inten)));
	}
	c /= 4.0;
	c = 1.17 - pow(c, 1.4);
	return clamp(pow(abs(c), 8.0), 0.0, 1.2);
}

// Two drifting layers multiplied together give a crisper, less repetitive web.
float caustics(vec3 world, float t) {
	float a = caustic_web(world.xz + vec2(t * 0.11, t * 0.05), t * 0.55 + 23.0);
	float b = caustic_web(world.xz * 0.73 + vec2(-t * 0.07, t * 0.09) + 13.7, t * 0.43 + 7.0);
	float web = sqrt(a * b) * 1.6;
	return smoothstep(0.2, 0.75, web) * 1.3;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}
