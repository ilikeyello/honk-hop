shader_type spatial;
// A car you can look through: only some of its dots are drawn. This works in
// every renderer, and never shows the inside of the car.

uniform float keep = 1.0; // 1 = solid, 0 = gone.

const float ORDER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

void fragment() {
	ivec2 dot_at = ivec2(FRAGCOORD.xy * 0.5) % 4;
	if ((ORDER[dot_at.y * 4 + dot_at.x] + 0.5) / 16.0 > keep) {
		discard;
	}
	vec3 c = COLOR.rgb; // The painted colours are sRGB.
	ALBEDO = OUTPUT_IS_SRGB ? c : mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
	ROUGHNESS = 0.85;
	SPECULAR = 0.1;
}
