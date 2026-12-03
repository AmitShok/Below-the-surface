shader_type canvas_item;
// Monsters and bosses: hit flash plus the floor's corruption.
// corrupt 0..1 (FloorThemes "corrupt"): the body darkens towards a bruised
// red-violet, the brightest pixels (eyes, teeth, highlights) burn crimson,
// and dark veins pulse through the flesh. flash 1 -> 0 on hit.

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float corrupt : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 c = COLOR;
	if (corrupt > 0.0 && c.a > 0.0) {
		float luma = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		vec3 bruised = vec3(luma * 0.5, luma * 0.2, luma * 0.27);
		vec3 col = mix(c.rgb, bruised, corrupt * 0.9);
		// Eyes and teeth (near-white pixels) burn crimson.
		float bright = smoothstep(0.72, 0.9, min(c.r, min(c.g, c.b)));
		col = mix(col, vec3(1.5, 0.12, 0.14), bright * corrupt);
		// Veins: a sparse set of texels throb dark red.
		vec2 texel = floor(UV / TEXTURE_PIXEL_SIZE);
		float vein = step(0.86, hash(texel)) * step(0.15, luma) * (1.0 - bright);
		float pulse = 0.5 + 0.5 * sin(TIME * 3.0 + hash(texel) * 6.28);
		col = mix(col, vec3(0.42, 0.02, 0.06), vein * pulse * corrupt);
		c.rgb = col;
	}
	c.rgb = mix(c.rgb, flash_color.rgb, flash);
	COLOR = c;
}
