// A circle of light on the floor: a bright edge, and something moving inside.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "noise.gdshaderinc"
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float edge = 1.0;     // how bright the rim is
uniform float fill = 0.35;    // how full the inside is
uniform float spiral = 0.0;   // arms that turn into the middle
uniform float fade = 1.0;
varying vec2 flat_at;

void vertex() { flat_at = VERTEX.xz; }

void fragment() {
	float r = length(flat_at);
	float a = atan(flat_at.y, flat_at.x);
	float n = cloudy(flat_at * 3.0 + vec2(TIME * 0.5, -TIME * 0.3));
	float arms = 0.5 + 0.5 * sin(a * 3.0 + log(max(r, 0.05)) * 7.0 + TIME * 6.0);
	float inside = mix(mix(0.45, 1.0, r) * (0.55 + 0.75 * n), arms * (0.4 + n) * smoothstep(0.12, 0.4, r) * (1.0 - r), spiral);
	float rim = smoothstep(0.86, 0.95, r) * smoothstep(1.0, 0.97, r);
	ALBEDO = mix(color.rgb, vec3(1.0), rim * 0.25) * energy;
	ALPHA = clamp((inside * fill + rim * edge) * color.a * fade, 0.0, 1.0) * step(r, 1.0);
}
