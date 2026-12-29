shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float strength = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = color.rgb * (1.0 + 2.0 * rim);
	ALPHA = clamp((0.05 + rim * 0.85) * strength, 0.0, 1.0);
}
