shader_type canvas_item;
// Full-screen post-process over the game world (HUD draws above it).
// Hurt flash, low-health pulse, plus the dread layer that deepens floor by
// floor: film grain, desaturation, chromatic aberration, a red cast, a
// heartbeat-driven vignette squeeze and blackouts.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float vignette : hint_range(0.0, 1.0) = 0.38;
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float low_health : hint_range(0.0, 1.0) = 0.0;
uniform float grain : hint_range(0.0, 0.5) = 0.0;
uniform float desaturate : hint_range(0.0, 1.0) = 0.0;
uniform float aberration : hint_range(0.0, 6.0) = 0.0;
uniform vec3 tint = vec3(1.0);
uniform float heartbeat : hint_range(0.0, 1.0) = 0.0;
uniform float blackout : hint_range(0.0, 1.0) = 0.0;
uniform float distort : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - 0.5;
	// Rare horizontal tear lines (deep floors).
	float band = step(0.995 - distort * 0.02, hash(vec2(floor(uv.y * 90.0), floor(TIME * 12.0))));
	uv.x += band * distort * 0.01 * sin(TIME * 70.0);
	vec2 px = SCREEN_PIXEL_SIZE * aberration * (0.4 + length(centered) * 1.6);
	vec3 col;
	col.r = texture(screen_tex, uv + px).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - px).b;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(luma), desaturate);
	col *= tint;
	// Film grain, animated.
	float n = hash(floor(FRAGCOORD.xy / 3.0) + fract(TIME * 7.13) * 100.0) - 0.5;
	col += n * grain * (0.3 + luma * 1.4);
	// Vignette tightens with every heartbeat.
	float edge = length(centered * vec2(1.5, 1.0));
	float squeeze = vignette + heartbeat * 0.35;
	float dark = smoothstep(0.42 - heartbeat * 0.12, 1.0, edge) * squeeze;
	col = mix(col, vec3(0.01, 0.01, 0.02), clamp(dark, 0.0, 0.95));
	// Hurt flash + low health pulse.
	float pulse = low_health * (0.55 + 0.45 * sin(TIME * 6.0));
	float red = clamp(damage + pulse * 0.6, 0.0, 1.0) * smoothstep(0.2, 0.9, edge) * 0.75;
	col = mix(col, vec3(0.7, 0.05, 0.12), red);
	// Blackout: the world goes almost fully dark.
	col *= 1.0 - blackout * 0.94;
	COLOR = vec4(col, 1.0);
}
