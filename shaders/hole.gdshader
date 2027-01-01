// The middle of a black star: nothing at all, with its edge coming apart.
shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
#include "noise.gdshaderinc"
uniform vec4 color : source_color = vec4(0.6, 0.2, 1.0, 1.0);

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float n = cloudy(vec2(atan(NORMAL.y, NORMAL.x) * 2.0 + TIME * 1.5, face * 4.0 + TIME));
	float rim = pow(1.0 - face, 1.6);
	ALBEDO = mix(color.rgb * 0.03, mix(color.rgb, vec3(1.0), 0.3) * 1.7, smoothstep(0.35, 0.8, rim * (0.6 + 0.8 * n)));
	ALPHA = smoothstep(0.02, 0.5, face + n * 0.3 - 0.12);
}
