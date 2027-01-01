// A drawn flame on one sheet that turns with you. Two tones, and it licks upward.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "noise.gdshaderinc"
uniform vec4 color : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform float energy = 1.4;
varying flat float own;

void vertex() {
	own = hash2(MODEL_MATRIX[3].xz) * 20.0;
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z)) * length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz + side * VERTEX.x + vec3(0.0, VERTEX.y * tall, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = (UV.x * 2.0 - 1.0) + (cloud1(vec2(up * 2.5 - TIME * 2.0, own)) - 0.5) * up * 0.9;
	float wide = 0.72 * sqrt(clamp(up * 5.0, 0.0, 1.0)) * (1.0 - up * 0.85);
	float n = cloudy(vec2(x * 2.2 + own, up * 2.4 - TIME * 2.6));
	float body = wide - abs(x) + (n - 0.5) * 0.55 * smoothstep(0.1, 0.7, up);
	float inner = wide * 0.55 - abs(x) - up * 0.18 + (n - 0.5) * 0.3;
	ALBEDO = mix(color.rgb, mix(color.rgb, vec3(1.0, 1.0, 0.9), 0.72), smoothstep(0.0, 0.06, inner)) * energy;
	ALPHA = smoothstep(0.0, 0.1, body) * (1.0 - smoothstep(0.75, 1.0, up)) * color.a;
}
