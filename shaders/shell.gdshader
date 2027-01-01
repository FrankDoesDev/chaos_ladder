// A blast or a dome: a torn bright rim and a clear middle, so that it never blinds you.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
#include "noise.gdshaderinc"
uniform vec4 color : source_color = vec4(1.0);
uniform float strength = 1.0;
uniform float torn = 1.0;
varying vec3 from_middle;

void vertex() { from_middle = normalize(VERTEX); }

void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float n = cloudy(vec2(atan(from_middle.z, from_middle.x) * 3.0, from_middle.y * 4.0 - TIME * 1.5));
	float lace = smoothstep(0.75 - strength * 0.6, 0.95 - strength * 0.45, n + rim * 0.25);
	ALBEDO = color.rgb * (0.9 + 1.3 * rim * rim);
	ALPHA = clamp((0.03 + rim * 0.8) * strength * mix(1.0, 0.25 + lace, torn), 0.0, 1.0);
}
