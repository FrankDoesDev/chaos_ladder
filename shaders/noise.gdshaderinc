// Cloudy noise, and how close the thing behind is. Shared by everything made of light and smoke.
float hash2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float cloud1(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
float cloudy(vec2 p) { return cloud1(p) * 0.6 + cloud1(p * 2.1 + 7.3) * 0.28 + cloud1(p * 4.3 + 3.1) * 0.12; }
