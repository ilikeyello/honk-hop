shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The glow around a mystery box: soft light, slowly turning rays and a few
// twinkling stars. Always faces the camera.

uniform vec4 inner : source_color = vec4(1.0, 0.96, 0.62, 1.0);
uniform vec4 outer : source_color = vec4(0.45, 0.98, 1.0, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float twinkle(vec2 p, float size) { // A star with four points.
	p = abs(p) / size;
	return clamp(1.0 - pow(p.x, 0.5) - pow(p.y, 0.5), 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float far = length(p);
	float angle = atan(p.y, p.x);
	float beat = 0.88 + 0.12 * sin(TIME * 4.0);
	float light = pow(clamp(1.0 - far / beat, 0.0, 1.0), 1.4);
	float rays = smoothstep(0.15, 0.9, sin(angle * 8.0 + TIME * 1.4)) * smoothstep(1.0, 0.35, far / beat) * 0.55;
	float stars = 0.0;
	for (int i = 0; i < 5; i++) {
		float k = float(i);
		float turn = k * 1.2566 + TIME * 0.7;
		float shine = 0.5 + 0.5 * sin(TIME * 5.0 + k * 2.4);
		stars += twinkle(p - vec2(cos(turn), sin(turn)) * (0.66 + 0.1 * sin(k * 5.0 + TIME)), 0.05 + 0.2 * shine);
	}
	ALBEDO = mix(outer.rgb, inner.rgb, clamp(light * 0.9 + stars * 3.0, 0.0, 1.0));
	ALPHA = clamp(light * 0.95 + rays + stars * 3.0, 0.0, 0.95) * smoothstep(1.0, 0.92, far);
}
