shader_type canvas_item;

// The plate's alpha channel stores the inner water mask.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 plate = texture(TEXTURE, UV);
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
	if (plate.a < 0.9) {
		float t = floor(TIME * 8.0) / 8.0;
		float wave = sin(p.x * 0.09 + sin(p.y * 0.35 + t) + t * 1.4);
		float ripples = sin(p.y * 0.68 + wave * 0.92 - t * 1.65);
		float light = smoothstep(0.91, 1.0, ripples) * smoothstep(0.49, 1.0, wave);
		plate.rgb += vec3(0.16, 0.25, 0.22) * light + 0.026 * ripples;
	}
	COLOR = vec4(plate.rgb, 1.0) * tint;
}
