shader_type canvas_item;

uniform vec2 tread_phase = vec2(0.0);
uniform float tread_blend = 0.0;
// The first pair of each vector marks the top ink edges and the second pair the bottom edges.
uniform vec4 left_edges = vec4(0.035, 0.170, 0.052, 0.216);
uniform vec4 right_edges = vec4(0.716, 0.852, 0.799, 0.955);
uniform vec4 track_y = vec4(0.115, 0.970, 0.045, 0.875);
uniform vec4 left_inner_edges = vec4(0.0);
uniform vec4 right_inner_edges = vec4(0.0);
uniform vec4 inner_y = vec4(0.0);
uniform float tread_spacing = 0.103;
uniform float ink_finish = 0.0;
varying vec4 sprite_modulate;

void vertex() {
	sprite_modulate = COLOR;
}

float tread_mask(vec2 uv, vec2 y_bounds, vec4 edges) {
	if (y_bounds.y <= y_bounds.x) {
		return 0.0;
	}
	float along = clamp((uv.y - y_bounds.x) / (y_bounds.y - y_bounds.x), 0.0, 1.0);
	vec2 bounds = mix(edges.xy, edges.zw, along);
	float across = smoothstep(bounds.x, bounds.x + 0.022, uv.x);
	across *= 1.0 - smoothstep(bounds.y - 0.022, bounds.y, uv.x);
	float at_ends = smoothstep(y_bounds.x, y_bounds.x + 0.08, uv.y);
	at_ends *= 1.0 - smoothstep(y_bounds.y - 0.08, y_bounds.y, uv.y);
	return across * at_ends;
}

vec3 finish_ink(vec3 ink) {
	float high = max(max(ink.r, ink.g), ink.b);
	float low = min(min(ink.r, ink.g), ink.b);
	float paper = smoothstep(0.53, 0.92, low) * (1.0 - smoothstep(0.10, 0.25, high - low));
	float blue_ink = smoothstep(-0.01, 0.14, ink.b - ink.g)
		* smoothstep(0.0, 0.17, ink.b - ink.r * 0.78) * (1.0 - paper);
	vec3 blue = ink * vec3(0.73, 0.82, 0.94);
	return mix(ink, mix(blue, vec3(0.99, 0.98, 0.95), paper * 0.51), ink_finish * max(paper, blue_ink));
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	if (tread_blend > 0.0) {
		float left = max(tread_mask(UV, track_y.xy, left_edges),
			tread_mask(UV, inner_y.xy, left_inner_edges));
		float right = max(tread_mask(UV, track_y.zw, right_edges),
			tread_mask(UV, inner_y.zw, right_inner_edges));
		float mask = max(left, right);
		// Keep the painted hull intact where the Scout's triangular nose crosses the treads.
		mask *= 1.0 - smoothstep(0.10, 0.22, ink.r - ink.b);
		float phase = left > right ? tread_phase.x : tread_phase.y;
		vec2 stride = vec2(0.0, tread_spacing) * mask;
		vec3 next = texture(TEXTURE, UV - phase * stride).rgb;
		vec3 previous = texture(TEXTURE, UV + (1.0 - phase) * stride).rgb;
		ink.rgb = mix(ink.rgb, mix(next, previous, smoothstep(0.0, 1.0, phase)), tread_blend * mask);
	}
	if (ink_finish > 0.0) {
		ink.rgb = finish_ink(ink.rgb);
	}
	COLOR = ink * sprite_modulate;
}
