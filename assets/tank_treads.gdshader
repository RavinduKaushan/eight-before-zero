shader_type canvas_item;

uniform vec2 tread_phase = vec2(0.0);
uniform float tread_blend = 0.0;
varying vec4 sprite_modulate;

void vertex() {
	sprite_modulate = COLOR;
}

float tread_mask(vec2 uv, vec2 y_bounds, vec2 top_edges, vec2 bottom_edges) {
	float along = clamp((uv.y - y_bounds.x) / (y_bounds.y - y_bounds.x), 0.0, 1.0);
	vec2 edges = mix(top_edges, bottom_edges, along);
	float across = smoothstep(edges.x, edges.x + 0.03, uv.x);
	across *= 1.0 - smoothstep(edges.y - 0.03, edges.y, uv.x);
	float at_ends = smoothstep(y_bounds.x, y_bounds.x + 0.10, uv.y);
	at_ends *= 1.0 - smoothstep(y_bounds.y - 0.10, y_bounds.y, uv.y);
	return across * at_ends;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	// Follow the two slanted tread interiors, leaving their drawn outlines fixed.
	float left = tread_mask(UV, vec2(0.115, 0.970), vec2(0.035, 0.170), vec2(0.052, 0.216));
	float right = tread_mask(UV, vec2(0.045, 0.875), vec2(0.716, 0.852), vec2(0.799, 0.955));
	float mask = max(left, right);
	float phase = left > right ? tread_phase.x : tread_phase.y;
	if (mask > 0.0 && tread_blend > 0.0) {
		// Crossfade neighboring samples one tread apart as the pattern wraps.
		vec2 stride = vec2(0.0, 0.103) * mask;
		vec3 next = texture(TEXTURE, UV - phase * stride).rgb;
		vec3 previous = texture(TEXTURE, UV + (1.0 - phase) * stride).rgb;
		ink.rgb = mix(ink.rgb, mix(next, previous, smoothstep(0.0, 1.0, phase)), tread_blend * mask);
	}
	COLOR = ink * sprite_modulate;
}
