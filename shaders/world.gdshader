shader_type spatial;
// Floors and walls: a drawn pattern in world space, lit in two flat tones.
render_mode specular_disabled;
uniform vec3 base : source_color = vec3(0.8);
uniform vec3 alt : source_color = vec3(0.7);
uniform vec3 line : source_color = vec3(0.4);
uniform int pattern = 0;
uniform float scale = 1.0;
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float chance(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float gap(vec2 f, vec2 size, float w, float px) {  // 1 near the border of a cell. px: size of a pixel
	vec2 e = min(f, 1.0 - f) * size;
	return (1.0 - smoothstep(w - px * 0.5, w + 0.02 + px, min(e.x, e.y))) * min(1.0, 3.0 * w / max(px, 0.001));
}

void fragment() {
	vec2 uv = abs(wn.y) > 0.6 ? wp.xz : (abs(wn.x) > 0.6 ? vec2(wp.z, wp.y) : wp.xy);
	uv *= scale;
	float px = length(max(abs(dFdx(wp)), abs(dFdy(wp)))) * scale;  // far lines fade instead of sparkling
	float calm = min(1.0, 0.12 / max(px, 0.001));
	float mark = 0.0;
	vec2 cell = vec2(0.0);
	if (pattern == 0) {  // paving slabs
		vec2 p = uv / 2.0; cell = floor(p); mark = gap(fract(p), vec2(2.0), 0.035, px);
	} else if (pattern == 1) {  // bricks
		vec2 p = uv / vec2(1.6, 0.8); p.x += 0.5 * mod(floor(p.y), 2.0); cell = floor(p); mark = gap(fract(p), vec2(1.6, 0.8), 0.035, px);
	} else if (pattern == 2) {  // hexagons
		vec2 s = vec2(1.0, 1.7320508); vec2 p = uv / 1.3;
		vec4 h = floor(vec4(p, p - vec2(0.5, 0.866)) / s.xyxy) + 0.5;
		vec4 q = vec4(p - h.xy * s, p - (h.zw + 0.5) * s);
		vec2 k = dot(q.xy, q.xy) < dot(q.zw, q.zw) ? q.xy : q.zw;
		cell = dot(q.xy, q.xy) < dot(q.zw, q.zw) ? h.xy : h.zw + 0.5;
		k = abs(k); mark = smoothstep(0.46 - px * 0.5, 0.475 + px * 0.5, max(dot(k, s * 0.5), k.x)) * calm;
	} else if (pattern == 3) {  // long inlaid panels
		vec2 p = uv / vec2(4.0, 1.0); p.x += 0.37 * floor(p.y); cell = floor(p); mark = gap(fract(p), vec2(4.0, 1.0), 0.03, px);
	} else if (pattern == 4) {  // wave scales
		vec2 p = uv / vec2(1.6, 0.8); float row = floor(p.y); p.x += 0.5 * mod(row, 2.0);
		vec2 f = fract(p); cell = vec2(floor(p.x), row);
		float d = length(vec2(f.x - 0.5, f.y * 0.5)) * 2.0;
		mark = ((1.0 - smoothstep(0.03, 0.06 + px * 2.0, abs(d - 0.95))) + (1.0 - smoothstep(0.02, 0.05 + px * 2.0, abs(d - 0.6))) * 0.5) * calm;
	} else {  // checkers
		vec2 p = uv / 2.0; cell = vec2(mod(floor(p.x) + floor(p.y), 2.0) * 7.0, 0.0); mark = gap(fract(p), vec2(2.0), 0.02, px);
	}
	vec3 c = mix(base, alt, step(0.62, chance(cell)));
	ALBEDO = mix(c, line, clamp(mark, 0.0, 1.0) * 0.8);
	ROUGHNESS = 1.0;
}

void light() {
	float tone = smoothstep(0.02, 0.1, dot(NORMAL, LIGHT) * min(1.0, ATTENUATION * 4.0));
	DIFFUSE_LIGHT += tone * min(1.0, ATTENUATION) * LIGHT_COLOR / PI;
}
