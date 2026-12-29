shader_type sky;
// A painted sky: flat bands of cloud, a huge moon or sun, stars.
uniform vec3 top : source_color = vec3(0.2, 0.5, 0.9);
uniform vec3 horizon : source_color = vec3(1.0, 0.8, 0.8);
uniform vec3 accent : source_color = vec3(1.0);
uniform float stars = 0.0;
uniform float dim = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453); }
float noise(vec2 p, float around) {
	// Repeats after "around" steps, so that the sky closes without a seam.
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = mod(i.x, around); float b = mod(i.x + 1.0, around);
	return mix(mix(hash(vec2(a, i.y)), hash(vec2(b, i.y)), f.x), mix(hash(vec2(a, i.y + 1.0)), hash(vec2(b, i.y + 1.0)), f.x), f.y);
}

void sky() {
	vec3 e = EYEDIR;
	float h = clamp(e.y, -1.0, 1.0);
	vec3 c = mix(horizon, top, smoothstep(-0.05, 0.65, h));
	c = mix(c, horizon * 0.75, smoothstep(0.0, -0.5, h));
	if (h > 0.02) {
		vec2 p = e.xz / (h + 0.18);
		vec2 q = vec2(atan(e.x, e.z) / TAU * 38.0, h * 14.0);
		float n = noise(q + vec2(TIME * 0.02, 0.0), 38.0) * 0.6 + noise(q * 2.0 + 7.0, 76.0) * 0.4;
		float cloud = smoothstep(0.56, 0.575, n) * smoothstep(0.75, 0.1, h);
		float shade = smoothstep(0.64, 0.655, n);
		c = mix(c, mix(mix(horizon, vec3(1.0), 0.45), mix(horizon, vec3(1.0), 0.85), shade), cloud * 0.85 * (1.0 - stars * 0.55));
		vec2 s = floor(p * 60.0);
		c += step(0.9965, hash(s)) * stars * (0.5 + 0.5 * sin(TIME * 2.0 + hash(s + 3.0) * 20.0));
	}
	float m = dot(e, normalize(vec3(0.35, 0.62, -0.7)));
	c = mix(c, mix(accent, vec3(1.0), 0.75), smoothstep(0.985, 0.9856, m));
	c += accent * 0.25 * smoothstep(0.93, 0.985, m);
	COLOR = c * dim;
}
