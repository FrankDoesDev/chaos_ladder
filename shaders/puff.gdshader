// A soft sprite that always faces you: a mote of light (ragged 0) or a lump of smoke (ragged 1).
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "noise.gdshaderinc"
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float ragged = 0.0;
uniform float hot = 0.5;      // how white the middle is
uniform sampler2D behind : hint_depth_texture, filter_nearest;
varying flat float own;
varying flat float age;

void vertex() {
	own = hash2(vec2(float(INSTANCE_ID) * 0.37, 2.7)) * 40.0;
	age = INSTANCE_CUSTOM.y;
	float big = length(MODEL_MATRIX[0].xyz);
	float a = INSTANCE_CUSTOM.x;
	vec2 v = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * VERTEX.xy * big;
	VERTEX = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + vec3(v, 0.0);
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float soft = pow(clamp(1.0 - r, 0.0, 1.0), 1.6);
	float n = cloudy(p * 1.7 + own + vec2(0.0, TIME * 0.35));
	float smoke = smoothstep(0.3 + age * 0.3, 0.52 + age * 0.3, n * 0.75 + (1.0 - r) * 0.75 - 0.12) * smoothstep(1.0, 0.75, r);
	float a = mix(soft, smoke, ragged);
	float core = mix(pow(clamp(1.0 - r, 0.0, 1.0), 4.0), smoothstep(0.55, 0.62, n + (1.0 - r) * 0.25) * 0.5, ragged);
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(behind, SCREEN_UV).r, 1.0);
	float gap = -w.z / w.w + VERTEX.z;
	ALBEDO = mix(color.rgb * COLOR.rgb, vec3(1.0), core * hot) * energy;
	ALPHA = clamp(a * color.a * COLOR.a, 0.0, 1.0) * smoothstep(0.0, 0.45, gap) * smoothstep(0.35, 1.3, -VERTEX.z);
}
