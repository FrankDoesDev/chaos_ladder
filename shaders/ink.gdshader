shader_type spatial;
// Ink outlines over the whole picture, found from depth and surface direction.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec4 ink : source_color = vec4(0.1, 0.05, 0.15, 1.0);
uniform float width = 1.3;
uniform float reach = 70.0;

void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }

vec3 dir_at(vec2 uv) { return normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0); }

void fragment() {
	// Whole pixels: a fraction would make lines jump between one and two pixels, like dots.
	vec2 px = max(1.0, round(width * VIEWPORT_SIZE.y / 1080.0)) / VIEWPORT_SIZE;
	float c = texture(depth_tex, SCREEN_UV).x;
	float l = texture(depth_tex, SCREEN_UV - vec2(px.x, 0.0)).x;
	float r = texture(depth_tex, SCREEN_UV + vec2(px.x, 0.0)).x;
	float u = texture(depth_tex, SCREEN_UV - vec2(0.0, px.y)).x;
	float d = texture(depth_tex, SCREEN_UV + vec2(0.0, px.y)).x;
	float nearest = max(c, max(max(l, r), max(u, d)));
	// Raw depth changes evenly across a flat surface, so only real edges bend it.
	float bend = (abs(l + r - 2.0 * c) + abs(u + d - 2.0 * c)) / max(nearest, 0.000001);
	float edge = smoothstep(0.012, 0.035, bend);
	if (c > 0.0) {
		vec3 n = dir_at(SCREEN_UV);
		float turn = 1.0 - min(dot(n, dir_at(SCREEN_UV + vec2(px.x, 0.0))), dot(n, dir_at(SCREEN_UV + vec2(0.0, px.y))));
		edge = max(edge, smoothstep(0.25, 0.5, turn) * 0.85);
	}
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, nearest, 1.0);
	float far = nearest > 0.0 ? -at.z / at.w : 1000.0;
	ALBEDO = ink.rgb;
	ALPHA = edge * (1.0 - smoothstep(reach * 0.35, reach, far));
}
