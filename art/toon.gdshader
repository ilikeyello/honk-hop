shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// The look of nearly everything: painted colours, warm sun, blue-violet shade,
// and shine on paint, metal and glass.
//
// The colour's alpha says how shiny it is (see Palette.SHINE): 1 = matt.
// The sun and shade colours live here and not in the light nodes, because the
// browser adds up light in another way. Like this both look exactly the same.

const vec3 SUN = vec3(0.96, 0.78, 0.44);       // On top of the shade.
const vec3 FROM_ABOVE = vec3(0.44, 0.50, 0.82); // Shade that looks at the sky...
const vec3 FROM_SIDE = vec3(0.54, 0.49, 0.74);
const vec3 FROM_BELOW = vec3(0.50, 0.38, 0.48); // ...or at the street.
const vec3 SKY_HIGH = vec3(0.10, 0.36, 0.95);   // What shiny things mirror.
const vec3 SKY_LOW = vec3(0.80, 0.95, 1.0);

varying vec3 at;    // Where in the world.
varying vec3 shade; // How much light there is without the sun.
varying float srgb; // The browser calculates with sRGB numbers.
varying float shine;

vec3 screen(vec3 light) { // Light -> what to multiply the colour with.
	return srgb > 0.5 ? pow(light, vec3(0.4545)) : light;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	srgb = OUTPUT_IS_SRGB ? 1.0 : 0.0;
	vec3 c = COLOR.rgb; // The painted colours are sRGB.
	ALBEDO = OUTPUT_IS_SRGB ? c : mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
	shine = 1.0 - COLOR.a;
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	shade = mix(FROM_SIDE, up.y > 0.0 ? FROM_ABOVE : FROM_BELOW, abs(up.y));

	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float edge = pow(1.0 - clamp(dot(up, look), 0.0, 1.0), 4.0);
	vec3 glow = ALBEDO * screen(shade);
	if (shine > 0.02) {
		vec3 bounce = reflect(-look, up);
		vec3 sky = mix(SKY_LOW, SKY_HIGH, smoothstep(0.0, 0.8, bounce.y));
		float mirror = shine * mix(0.22, 0.9, edge) * smoothstep(-0.25, 0.1, bounce.y);
		if (shine > 0.7) { // Glass: two slanted streaks of light.
			float s = fract((at.y * 1.1 + at.x * 0.8 + at.z * 0.8) * 0.3);
			mirror += 0.42 * (step(0.10, s) * step(s, 0.30) + step(0.36, s) * step(s, 0.42));
		}
		glow = mix(glow, screen(sky), clamp(mirror, 0.0, 0.85));
	}
	EMISSION = glow + ALBEDO * edge * 0.12;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.05, 0.85, d) * ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 more = screen(shade + SUN * lit) - screen(shade);
		DIFFUSE_LIGHT += srgb > 0.5 ? pow(more, vec3(2.2)) : more; // (The browser turns light into sRGB once more.)
		if (shine > 0.02) { // A bright spot where the sun is mirrored.
			float spot = pow(max(dot(reflect(-LIGHT, NORMAL), VIEW), 0.0), 40.0);
			SPECULAR_LIGHT += vec3(1.0, 0.95, 0.8) * spot * shine * ATTENUATION * 0.8;
		}
	} else {
		DIFFUSE_LIGHT += max(d, 0.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
