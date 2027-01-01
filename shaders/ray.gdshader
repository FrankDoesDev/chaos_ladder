// Light with soft sides, for strips (by UV) and for tubes (by how they face you).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "noise.gdshaderinc"
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float round_one = 0.0;
uniform float hot = 0.7;
uniform float flow = 3.0;     // how fast it streams along
uniform float foot = 0.0;     // fades out toward the lower end
uniform float head = 0.0;     // and toward the upper end
uniform float wall = 0.0;     // a wall of flames around a ring
uniform float fade = 1.0;

void fragment() {
	float side = mix(1.0 - abs(UV.x * 2.0 - 1.0), abs(dot(normalize(NORMAL), VIEW)), round_one);
	float n = cloudy(vec2(UV.x * 3.0, UV.y * 9.0 - TIME * flow));
	float a = pow(side, 1.7) * (0.65 + 0.6 * n);
	if (wall > 0.5) { side = 0.6; a = smoothstep(0.1, 0.35, cloudy(vec2(UV.x * 90.0, UV.y * 1.6 + TIME * 2.5)) - (1.0 - UV.y) * 0.55 + 0.12); }
	a *= mix(1.0, smoothstep(1.0, 0.45, UV.y), foot) * mix(1.0, smoothstep(0.0, 0.5, UV.y), head);
	ALBEDO = mix(color.rgb, vec3(1.0), pow(side, 5.0) * hot) * energy;
	ALPHA = clamp(a * color.a * fade, 0.0, 1.0);
}
